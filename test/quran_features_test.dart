import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quba/app_state.dart';
import 'package:quba/notifications.dart';
import 'package:quba/prayer_calc.dart';
import 'package:quba/reading_tracker.dart';
import 'package:quba/sync/backup_payload.dart';
import 'package:quba/testmode/test_mode.dart';
import 'package:quba/verse_of_day.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Verse of the day, daily reading goal + streak, Hifz marks, the
/// dwell tracker, backup of the new fields, notification id ranges and
/// the Hijri offset.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HijriDate.dayOffset = 0;
  });

  String key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  group('verse of the day', () {
    final bundle = jsonDecode(
      File('assets/quran/quran_bundle.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final surahs = bundle['surahs'] as List<dynamic>;

    test('every curated reference exists in the bundle and is short', () {
      expect(VerseOfDay.verses.toSet().length, VerseOfDay.verses.length);
      for (final (s, a) in VerseOfDay.verses) {
        expect(s, inInclusiveRange(1, 114));
        final ayahs = (surahs[s - 1] as Map<String, dynamic>)['ayahs'] as List;
        expect(a, inInclusiveRange(1, ayahs.length), reason: '$s:$a');
        final ar = (ayahs[a - 1] as Map<String, dynamic>)['ar'] as String;
        expect(ar.length, lessThanOrEqualTo(210), reason: '$s:$a');
      }
    });

    test('same verse all day, a different one the next day', () {
      final morning = DateTime(2026, 12, 7, 0, 1);
      final night = DateTime(2026, 12, 7, 23, 59);
      expect(VerseOfDay.forDate(morning), VerseOfDay.forDate(night));
      expect(
        VerseOfDay.forDate(morning),
        isNot(VerseOfDay.forDate(DateTime(2026, 12, 8))),
      );
    });

    test('one full cycle shows every verse exactly once', () {
      final seen = <(int, int)>{};
      final start = DateTime(2027, 1, 1);
      for (var i = 0; i < VerseOfDay.verses.length; i++) {
        seen.add(
          VerseOfDay.forDate(DateTime(start.year, start.month, start.day + i)),
        );
      }
      expect(seen.length, VerseOfDay.verses.length);
    });
  });

  group('notification ids', () {
    test('verse-of-day and goal ids stay in their own ranges', () {
      final ids = <int>{};
      for (var i = 0; i < 7; i++) {
        final d = DateTime(2026, 12, 7 + i, 8);
        final v = NotificationService.votdId(d);
        final g = NotificationService.goalId(d);
        expect(v, inInclusiveRange(3000, 3006));
        expect(g, inInclusiveRange(3100, 3106));
        ids
          ..add(v)
          ..add(g);
      }
      // 7 consecutive days use 7 distinct slots in each range.
      expect(ids.length, 14);
    });
  });

  group('daily reading goal', () {
    test('a verse counts once per day; goal met when reached', () {
      final s = AppState()..dailyGoalAyahs = 3;
      expect(s.noteAyahsRead([(1, 1), (1, 2)]), isFalse);
      expect(s.noteAyahsRead([(1, 1)]), isFalse);
      expect(s.ayahsReadTodayCount, 2);
      expect(s.goalMetToday, isFalse);
      expect(s.noteAyahsRead([(1, 3)]), isTrue); // just met
      expect(s.goalMetToday, isTrue);
      expect(s.noteAyahsRead([(1, 4)]), isFalse); // already met
      expect(s.dailyAyahCounts[key(DateTime.now())], 4);
      expect(s.goalProgressToday, 1.0);
      expect(s.readToday, isTrue);
    });

    test('current and best goal streak', () {
      final s = AppState();
      final now = DateTime.now();
      DateTime ago(int n) => DateTime(now.year, now.month, now.day - n);
      s.goalMetDays = {
        key(ago(1)),
        key(ago(2)),
        // gap at 3
        key(ago(4)),
        key(ago(5)),
        key(ago(6)),
        key(ago(7)),
      };
      // Today not met yet: the streak still counts through yesterday.
      expect(s.goalStreak, 2);
      expect(s.bestGoalStreak, 4);
      s.goalMetDays.add(key(now));
      expect(s.goalStreak, 3);
    });

    test('changing the goal only re-evaluates today', () {
      final s = AppState()..dailyGoalAyahs = 10;
      s.noteAyahsRead([(2, 1), (2, 2), (2, 3)]);
      final yesterday = key(
        DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day - 1,
        ),
      );
      s.goalMetDays.add(yesterday);
      s.setDailyGoal(3);
      expect(s.goalMetToday, isTrue);
      s.setDailyGoal(20);
      expect(s.goalMetToday, isFalse);
      expect(s.goalMetDays.contains(yesterday), isTrue);
    });

    test('settings and today\'s verses persist across load', () async {
      final s = AppState();
      await s.load();
      s.update(() {
        s.translationFontSize = 19;
        s.votdNotify = false;
        s.votdMinutes = 7 * 60 + 30;
        s.goalReminderOn = true;
        s.goalReminderMinutes = 20 * 60;
      });
      s.setDailyGoal(5);
      s.noteAyahsRead([(3, 1), (3, 2)]);
      s.setHifzMark(1, 1, true);
      s.setHifzMark(1, 2, false);
      await Future<void>.delayed(const Duration(milliseconds: 800));
      final t = AppState();
      await t.load();
      expect(t.translationFontSize, 19);
      expect(t.votdNotify, isFalse);
      expect(t.votdMinutes, 450);
      expect(t.goalReminderOn, isTrue);
      expect(t.goalReminderMinutes, 1200);
      expect(t.dailyGoalAyahs, 5);
      expect(t.ayahsReadTodayCount, 2);
      expect(t.hifzMark(1, 1), isTrue);
      expect(t.hifzMark(1, 2), isFalse);
    });

    test('defaults: verse of the day on at 08:00, goal reminder off', () async {
      final s = AppState();
      await s.load();
      expect(s.votdNotify, isTrue);
      expect(s.votdMinutes, 480);
      expect(s.goalReminderOn, isFalse);
      expect(s.dailyGoalAyahs, 10);
      expect(s.translationFontSize, 15);
    });
  });

  group('hifz', () {
    test('per-surah counts and reset', () {
      final s = AppState();
      s.setHifzMark(1, 1, true);
      s.setHifzMark(1, 2, true);
      s.setHifzMark(1, 3, false);
      s.setHifzMark(11, 1, true); // must not leak into surah 1
      expect(s.hifzKnownCount(1), 2);
      expect(s.hifzReviewCount(1), 1);
      expect(s.hifzKnownCount(11), 1);
      expect(s.hifzSurahs, [1, 11]);
      s.setHifzMark(1, 3, true); // re-assessed
      expect(s.hifzReviewCount(1), 0);
      s.clearHifzSurah(1);
      expect(s.hifzKnownCount(1), 0);
      expect(s.hifzSurahs, [11]);
    });

    test('session reveals word by word and scores known / marked', () {
      final session = TestSession(
        surah: 1,
        startAyah: 1,
        endAyah: 3,
        mode: TestMode.hifz,
      );
      expect(session.revealedWords(1), 0);
      expect(session.revealNextWord(1, 3), isTrue);
      expect(session.revealNextWord(1, 3), isTrue);
      expect(session.revealedWords(1), 2);
      session.revealAll(1, 3);
      expect(session.revealNextWord(1, 3), isFalse);
      session.hideAll(1);
      expect(session.revealedWords(1), 0);
      session.markHifz(1, false);
      session.markHifz(1, true); // latest wins
      session.next();
      session.markHifz(2, false);
      expect(session.correctCount, 1);
      expect(session.wrongCount, 1);
      expect(session.answeredCount, 2);
      expect(session.score, 0.5);
      session.reset();
      expect(session.answeredCount, 0);
    });
  });

  group('dwell tracker', () {
    test('only verses that stay long enough are reported, once', () {
      var now = DateTime(2026, 12, 7, 10);
      final t = DwellTracker(const Duration(seconds: 3), clock: () => now);
      t.update([(1, 1), (1, 2)]);
      now = now.add(const Duration(seconds: 1));
      t.update([(1, 2), (1, 3)]); // 1:1 flung past
      expect(t.tick(), isEmpty);
      now = now.add(const Duration(seconds: 2));
      expect(t.tick(), [(1, 2)]);
      now = now.add(const Duration(seconds: 1));
      expect(t.tick(), [(1, 3)]);
      now = now.add(const Duration(seconds: 10));
      expect(t.tick(), isEmpty); // not reported twice
    });
  });

  group('backup', () {
    test('goal days, counts and hifz marks round-trip', () {
      final a = AppState()
        ..dailyAyahCounts = {'2026-12-06': 12}
        ..goalMetDays = {'2026-12-06'}
        ..hifzMarks = {'1:1': true, '2:255': false};
      final json = jsonDecode(
        jsonEncode(BackupPayload.toJson(a)),
      ) as Map<String, dynamic>;
      final b = AppState();
      expect(BackupPayload.apply(b, json), isTrue);
      expect(b.dailyAyahCounts, {'2026-12-06': 12});
      expect(b.goalMetDays, {'2026-12-06'});
      expect(b.hifzMarks, {'1:1': true, '2:255': false});
    });

    test('malformed new fields are skipped', () {
      final b = AppState();
      final ok = BackupPayload.apply(b, {
        'goal_met_days': ['not-a-date', '2026-12-01'],
        'hifz': {'x': true, '1:2': 'yes', '1:3': true},
        'daily_ayah_counts': {'bad': 3, '2026-12-01': 0, '2026-12-02': 4},
      });
      expect(ok, isTrue);
      expect(b.goalMetDays, {'2026-12-01'});
      expect(b.hifzMarks, {'1:3': true});
      expect(b.dailyAyahCounts, {'2026-12-02': 4});
    });
  });

  group('hijri offset', () {
    test('the offset shifts every fromDate conversion', () {
      final d = DateTime(2026, 12, 7);
      final next = DateTime(2026, 12, 8);
      final prev = DateTime(2026, 12, 6);
      final base = HijriDate.fromDate(next);
      HijriDate.dayOffset = 1;
      final shifted = HijriDate.fromDate(d);
      expect(
        [shifted.year, shifted.month, shifted.day],
        [base.year, base.month, base.day],
      );
      HijriDate.dayOffset = 0;
      final basePrev = HijriDate.fromDate(prev);
      HijriDate.dayOffset = -1;
      final back = HijriDate.fromDate(d);
      expect(
        [back.year, back.month, back.day],
        [basePrev.year, basePrev.month, basePrev.day],
      );
    });

    test('AppState pushes the offset on update', () {
      final s = AppState();
      s.update(() => s.hijriOffset = 2);
      expect(HijriDate.dayOffset, 2);
      s.update(() => s.hijriOffset = 0);
      expect(HijriDate.dayOffset, 0);
    });
  });
}
