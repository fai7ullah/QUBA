import 'package:flutter_test/flutter_test.dart';

import 'package:quba/app_state.dart';
import 'package:quba/i18n.dart';
import 'package:quba/islamic_events.dart';
import 'package:quba/prayer_calc.dart';
import 'package:quba/screens/events_screen.dart';

void main() {
  tearDown(() {
    HijriDate.dayOffset = 0;
    appState.lang = 'en';
  });

  group('Islamic events countdown', () {
    test('next event from 11 Dec 2026 is 27 Rajab 1448 (Miraj)', () {
      final next = nextIslamicEvent(DateTime(2026, 12, 11, 19, 30))!;
      expect(next.key, 'notable_miraj');
      expect(next.hijri.toString(), '27 Rajab 1448 AH');
      expect(next.date, DateTime(2027, 1, 6));
      expect(next.daysLeft, 26);
    });

    test('Ramadan 1448 begins 8 Feb 2027, 59 days from 11 Dec 2026', () {
      final ramadan = upcomingIslamicEvents(
        DateTime(2026, 12, 11),
      ).firstWhere((e) => e.key == 'notable_ramadan_begins');
      expect(ramadan.hijri.month, 9);
      expect(ramadan.hijri.day, 1);
      expect(ramadan.date, DateTime(2027, 2, 8));
      expect(ramadan.daysLeft, 59);
    });

    test('an event falling today counts as 0 days', () {
      final today = nextIslamicEvent(DateTime(2027, 2, 8, 23, 59))!;
      expect(today.key, 'notable_ramadan_begins');
      expect(today.daysLeft, 0);
      final dayBefore = nextIslamicEvent(DateTime(2027, 2, 7))!;
      expect(dayBefore.key, 'notable_ramadan_begins');
      expect(dayBefore.daysLeft, 1);
    });

    test('12 months list every notable day once, soonest first', () {
      final list = upcomingIslamicEvents(DateTime(2026, 12, 11));
      expect(list.map((e) => e.key).toSet(), notableHijriDays.values.toSet());
      expect(list.length, notableHijriDays.length);
      for (var i = 1; i < list.length; i++) {
        expect(list[i].daysLeft, greaterThan(list[i - 1].daysLeft));
      }
      for (final e in list) {
        expect(notableHijriDays['${e.hijri.month}-${e.hijri.day}'], e.key);
        expect(HijriDate.fromDate(e.date).toString(), e.hijri.toString());
      }
    });

    test('the user Hijri day correction shifts the Gregorian date', () {
      HijriDate.dayOffset = 1;
      final ramadan = upcomingIslamicEvents(
        DateTime(2026, 12, 11),
      ).firstWhere((e) => e.key == 'notable_ramadan_begins');
      expect(ramadan.date, DateTime(2027, 2, 7));
    });

    test('countdown labels: Today / Tomorrow / in N days', () {
      appState.lang = 'en';
      expect(eventCountdownText(0), 'Today');
      expect(eventCountdownText(1), 'Tomorrow');
      expect(eventCountdownText(58), 'in 58 days');
      expect(eventBadgeText(58), '58 days');
      expect(QubaStrings.all.containsKey('events_note'), isTrue);
    });
  });
}
