import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quba/app_state.dart';
import 'package:quba/notifications.dart';
import 'package:quba/prayer_native.dart';
import 'package:quba/prayer_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Next-prayer countdown', () {
    test('counts down to the five prayers still ahead, never Sunrise', () {
      final s = AppState();
      final now = DateTime(2026, 12, 8, 13, 0);
      final days = [
        PrayerService.dayList(now, s),
        PrayerService.dayList(now.add(const Duration(days: 1)), s),
      ];
      final entries = NotificationService.countdownEntries(days, now);
      expect(entries.any((e) => e.name == 'Sunrise'), isFalse);
      expect(entries.every((e) => e.time.isAfter(now)), isTrue);
      for (var i = 1; i < entries.length; i++) {
        expect(entries[i].time.isAfter(entries[i - 1].time), isTrue);
      }
      // Tomorrow has all five prayers.
      expect(
        entries.where((e) => e.time.day == 9).map((e) => e.name).toList(),
        ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'],
      );
    });

    test('setting is off by default and persists', () async {
      final t = AppState();
      await t.load();
      expect(t.prayerCountdownNotif, isFalse);
      t.update(() => t.prayerCountdownNotif = true);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final u = AppState();
      await u.load();
      expect(u.prayerCountdownNotif, isTrue);
    });

    test('countdown item and Adhan item maps carry what native reads', () {
      final at = DateTime(2026, 12, 8, 15, 42);
      expect(CountdownItem(at, 'Next: Asr 3:42 PM', 'b').toMap(), {
        'at': at.millisecondsSinceEpoch,
        'title': 'Next: Asr 3:42 PM',
        'body': 'b',
      });
      final m = AdhanAlarmItem(
        at,
        'athan_adhan',
        't',
        'b',
        prayer: 'Asr',
        time: '3:42 PM',
      ).toMap();
      expect(m['prayer'], 'Asr');
      expect(m['time'], '3:42 PM');
      expect(AdhanAlarmItem(at, 'r', 't', 'b').toMap()['prayer'], '');
    });
  });
}
