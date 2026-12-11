import 'prayer_calc.dart';

/// Notable days of the Hijri year, keyed `'month-day'` → i18n key.
///
/// One shared source for the Hijri calendar screen (dots + the month's
/// notable-days list) and the Islamic events countdown (Home card and
/// the Upcoming events screen).
const Map<String, String> notableHijriDays = {
  '1-1': 'notable_new_year',
  '1-10': 'notable_ashura',
  '3-12': 'notable_mawlid',
  '7-27': 'notable_miraj',
  '8-15': 'notable_baraah',
  '9-1': 'notable_ramadan_begins',
  '9-27': 'notable_qadr',
  '10-1': 'notable_eid_fitr',
  '12-9': 'notable_arafah',
  '12-10': 'notable_eid_adha',
};

/// One upcoming occurrence of a notable day.
class IslamicEvent {
  const IslamicEvent({
    required this.key,
    required this.hijri,
    required this.date,
    required this.daysLeft,
  });

  /// i18n key of the event name (one of [notableHijriDays]' values).
  final String key;

  /// Hijri date of the occurrence (with the user's day correction).
  final HijriDate hijri;

  /// Local Gregorian calendar day (midnight) of the occurrence.
  final DateTime date;

  /// Whole days from today: 0 = today, 1 = tomorrow.
  final int daysLeft;
}

/// Upcoming notable days from [from] (inclusive, local day) for the
/// next [days] days, soonest first.
///
/// Scans calendar days forward with [HijriDate.fromDate], so the
/// user's Hijri day correction ([HijriDate.dayOffset]) is respected.
/// Dates are calendar days (built from y/m/d, so daylight-saving
/// changes never skip or repeat a day).
List<IslamicEvent> upcomingIslamicEvents(DateTime from, {int days = 365}) {
  final start = DateTime(from.year, from.month, from.day);
  final out = <IslamicEvent>[];
  for (var i = 0; i < days; i++) {
    final d = DateTime(start.year, start.month, start.day + i);
    final h = HijriDate.fromDate(d);
    final key = notableHijriDays['${h.month}-${h.day}'];
    if (key != null) {
      out.add(IslamicEvent(key: key, hijri: h, date: d, daysLeft: i));
    }
  }
  return out;
}

/// The next notable day on or after [from], or null if none falls in
/// the next [days] days (cannot happen for a full year).
IslamicEvent? nextIslamicEvent(DateTime from, {int days = 365}) {
  final list = upcomingIslamicEvents(from, days: days);
  return list.isEmpty ? null : list.first;
}
