import 'prayer_service.dart';

/// Pure scheduling maths for the prayer extras, kept free of plugins so
/// it is unit-tested (test/prayer_extras_test.dart).
///
/// Notification ids (each range is reserved for one feature):
///   7            test alert
///   1000..1065   prayer alerts (1000 + day * 10 + prayer index)
///   2000..2013   Azkar
///   3000..3006   verse of the day
///   3100..3106   reading goal
///   4000..4013   fasting
///   5000..5065   pre-prayer reminders (5000 + day * 10 + prayer index)
///   5100..5110   Friday: Jumu'ah (5100 + week * 2) and Al-Kahf (+1)
class PrayerExtras {
  /// The five daily prayers (Sunrise is not a prayer).
  static const fardPrayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

  static const preReminderBase = 5000;
  static const fridayBase = 5100;
  static const fridayLast = 5110;

  /// How many days ahead Friday reminders look (two Fridays at most).
  static const fridayHorizonDays = 14;

  /// Auto-silent starts this long after the Adhan so the Adhan itself
  /// (up to ~4 minutes) is never cut off.
  static const silentDelay = Duration(minutes: 5);

  static int preReminderId(int day, int prayerIndex) =>
      preReminderBase + day * 10 + prayerIndex;

  static int jumuahId(int week) => fridayBase + week * 2;
  static int kahfId(int week) => fridayBase + week * 2 + 1;

  /// When the heads-up for a prayer at [prayerTime] fires.
  static DateTime preReminderTime(DateTime prayerTime, int minutes) =>
      prayerTime.subtract(Duration(minutes: minutes));

  /// Jumu'ah reminder: one hour before Dhuhr on Friday.
  static DateTime jumuahTime(DateTime dhuhr) =>
      dhuhr.subtract(const Duration(hours: 1));

  /// Al-Kahf reminder: Friday morning, one hour after sunrise.
  static DateTime kahfTime(DateTime sunrise) =>
      sunrise.add(const Duration(hours: 1));

  /// Auto-silent window for one prayer.
  static (DateTime, DateTime) silentWindow(DateTime prayerTime, int minutes) {
    final start = prayerTime.add(silentDelay);
    return (start, start.add(Duration(minutes: minutes)));
  }

  /// Silent windows for the five prayers over [days] days from [now],
  /// skipping windows that already ended.
  static List<(DateTime, DateTime)> silentWindows(
    List<List<PrayerEntry>> daysList,
    DateTime now,
    int minutes,
  ) {
    final out = <(DateTime, DateTime)>[];
    for (final day in daysList) {
      for (final e in day) {
        if (!fardPrayers.contains(e.name)) continue;
        final w = silentWindow(e.time, minutes);
        if (w.$2.isAfter(now)) out.add(w);
      }
    }
    return out;
  }
}
