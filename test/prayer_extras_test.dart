import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quba/app_state.dart';
import 'package:quba/i18n.dart';
import 'package:quba/prayer_extras.dart';
import 'package:quba/prayer_native.dart';
import 'package:quba/prayer_service.dart';
import 'package:quba/sync/backup_payload.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Adhan voices', () {
    test('every voice has a distinct channel and raw sound', () {
      final channels = AdhanSound.all.values.map((s) => s.channelId).toSet();
      final raws = AdhanSound.all.values.map((s) => s.raw).toSet();
      expect(channels.length, AdhanSound.all.length);
      expect(raws.length, AdhanSound.all.length);
      // The default voice keeps the existing channel (no change for
      // current installs).
      expect(AdhanSound.byId('default').channelId, 'prayer_athan_v4');
      expect(AdhanSound.byId('default').raw, 'athan_adhan');
    });

    test('Fajr follows its own choice unless "same"', () {
      expect(AdhanSound.forPrayer('Fajr', 'makkah', 'same').id, 'makkah');
      expect(AdhanSound.forPrayer('Fajr', 'makkah', 'fajr').id, 'fajr');
      expect(AdhanSound.forPrayer('Dhuhr', 'makkah', 'fajr').id, 'makkah');
      expect(AdhanSound.forPrayer('Isha', 'chime', 'madinah').id, 'chime');
      expect(AdhanSound.forPrayer('Asr', 'nonsense', 'same').id, 'default');
    });

    test('every voice setting has a label in all five languages', () {
      for (final id in {...AppState.adhanVoices, ...AppState.fajrAdhanVoices}) {
        expect(
          QubaStrings.all.containsKey('adhan_voice_$id'),
          isTrue,
          reason: id,
        );
      }
    });

    test('every raw sound exists, is small and is kept from shrinking', () {
      final keep = File('android/app/src/main/res/raw/keep.xml')
          .readAsStringSync();
      for (final s in AdhanSound.all.values) {
        final matches = Directory('android/app/src/main/res/raw')
            .listSync()
            .whereType<File>()
            .where((f) => f.uri.pathSegments.last.split('.').first == s.raw)
            .toList();
        expect(matches, hasLength(1), reason: '${s.raw} file');
        expect(keep.contains('@raw/${s.raw}'), isTrue, reason: s.raw);
      }
      for (final name in ['athan_makkah', 'athan_madinah', 'athan_fajr']) {
        final f = File('android/app/src/main/res/raw/$name.mp3');
        expect(f.lengthSync(), lessThan(1500 * 1024), reason: name);
      }
    });
  });

  group('notification ids', () {
    test('pre-reminder and Friday ids stay inside their ranges', () {
      final pre = {
        for (var d = 0; d < 7; d++)
          for (var i = 0; i < 6; i++) PrayerExtras.preReminderId(d, i),
      };
      expect(pre.length, 42);
      expect(pre.every((id) => id >= 5000 && id <= 5065), isTrue);
      for (var w = 0; w < 2; w++) {
        for (final id in [PrayerExtras.jumuahId(w), PrayerExtras.kahfId(w)]) {
          expect(id, inInclusiveRange(5100, 5110));
        }
      }
      // Clear of every other feature's range.
      bool clash(int id) =>
          id == 7 ||
          (id >= 1000 && id <= 1065) ||
          (id >= 2000 && id <= 2013) ||
          (id >= 3000 && id <= 3006) ||
          (id >= 3100 && id <= 3106) ||
          (id >= 4000 && id <= 4013);
      expect(pre.any(clash), isFalse);
    });
  });

  group('timing', () {
    final dhuhr = DateTime(2026, 12, 11, 12, 10);
    test('pre-reminder fires N minutes early', () {
      expect(
        PrayerExtras.preReminderTime(dhuhr, 15),
        DateTime(2026, 12, 11, 11, 55),
      );
    });

    test('Jumuah an hour before Dhuhr, Kahf an hour after sunrise', () {
      expect(PrayerExtras.jumuahTime(dhuhr), DateTime(2026, 12, 11, 11, 10));
      expect(
        PrayerExtras.kahfTime(DateTime(2026, 12, 11, 7, 0)),
        DateTime(2026, 12, 11, 8, 0),
      );
    });

    test('silent window starts after the Adhan and skips Sunrise', () {
      final day = [
        PrayerEntry('Fajr', DateTime(2026, 12, 11, 5, 30)),
        PrayerEntry('Sunrise', DateTime(2026, 12, 11, 7, 0)),
        PrayerEntry('Dhuhr', dhuhr),
        PrayerEntry('Asr', DateTime(2026, 12, 11, 15, 0)),
        PrayerEntry('Maghrib', DateTime(2026, 12, 11, 16, 45)),
        PrayerEntry('Isha', DateTime(2026, 12, 11, 18, 10)),
      ];
      final now = DateTime(2026, 12, 11, 12, 20);
      final w = PrayerExtras.silentWindows([day], now, 20);
      // Fajr ended long ago; Dhuhr's window (12:15-12:35) is still on.
      expect(w.length, 4);
      expect(w.first.$1, DateTime(2026, 12, 11, 12, 15));
      expect(w.first.$2, DateTime(2026, 12, 11, 12, 35));
    });
  });

  group('Qaza tracker', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('add, make up and never go below zero', () {
      final s = AppState();
      s.qazaAdjust('Fajr', 2);
      s.qazaAdjust('Fajr', -5);
      expect(s.qazaFor('Fajr'), 0);
      s.qazaAdjust('Asr', 3);
      s.qazaMakeUp('Asr');
      s.qazaMakeUp('Dhuhr'); // nothing owed: no-op
      expect(s.qazaFor('Asr'), 2);
      expect(s.qazaPrayersMadeUp, 1);
      s.qazaAdjust('Unknown', 4);
      expect(s.qazaTotal, 2);
    });

    test('add missed days adds each prayer, Witr optional', () {
      final s = AppState();
      s.qazaAddDays(10, includeWitr: false);
      expect(s.qazaTotal, 50);
      expect(s.qazaFor('Witr'), 0);
      s.qazaAddDays(1, includeWitr: true);
      expect(s.qazaFor('Witr'), 1);
      expect(s.qazaFor('Isha'), 11);
      s.qazaReset();
      expect(s.qazaTotal, 0);
    });

    test('survives a backup round trip; old backups leave it alone', () {
      final s = AppState();
      s.qazaAdjust('Maghrib', 7);
      s.qazaAdjust('Witr', 2);
      s.qazaMakeUp('Witr');
      final json = BackupPayload.toJson(s);
      final t = AppState();
      expect(BackupPayload.apply(t, json), isTrue);
      expect(t.qaza, {'Maghrib': 7, 'Witr': 1});
      expect(t.qazaPrayersMadeUp, 1);

      final u = AppState()..qaza = {'Fajr': 3};
      BackupPayload.apply(u, {
        'bookmarks': ['1:1'],
      });
      expect(u.qaza, {'Fajr': 3});
    });

    test('malformed qaza entries are dropped', () {
      final t = AppState();
      BackupPayload.apply(t, {
        'qaza': {
          'counts': {'Fajr': 2, 'Bogus': 5, 'Asr': -1, 'Isha': 'x'},
          'made_up': -4,
        },
      });
      expect(t.qaza, {'Fajr': 2});
      expect(t.qazaPrayersMadeUp, 0);
    });

    test('settings persist through save and load', () async {
      final s = AppState();
      s.update(() {
        s.adhanVoice = 'madinah';
        s.fajrAdhanVoice = 'fajr';
        s.preReminderMinutes = 15;
        s.autoSilent = true;
        s.autoSilentMinutes = 30;
        s.autoSilentMode = 'silent';
        s.jumuahReminder = true;
        s.kahfReminder = true;
        s.qaza = {'Fajr': 4};
        s.qazaPrayersMadeUp = 9;
      });
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final t = AppState();
      await t.load();
      expect(t.adhanVoice, 'madinah');
      expect(t.fajrAdhanVoice, 'fajr');
      expect(t.preReminderMinutes, 15);
      expect(t.autoSilent, isTrue);
      expect(t.autoSilentMinutes, 30);
      expect(t.autoSilentMode, 'silent');
      expect(t.jumuahReminder, isTrue);
      expect(t.kahfReminder, isTrue);
      expect(t.qaza, {'Fajr': 4});
      expect(t.qazaPrayersMadeUp, 9);
    });

    test('defaults: everything new is off', () async {
      final t = AppState();
      await t.load();
      expect(t.adhanVoice, 'default');
      expect(t.fajrAdhanVoice, 'same');
      expect(t.preReminderMinutes, 0);
      expect(t.autoSilent, isFalse);
      expect(t.jumuahReminder, isFalse);
      expect(t.kahfReminder, isFalse);
    });
  });
}
