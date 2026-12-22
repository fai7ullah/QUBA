import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer_calc.dart';

/// All user settings + reading state, persisted with SharedPreferences.
/// Defaults follow the plan: Muslim World League + Hanafi, Kabul fallback.
class AppState extends ChangeNotifier {
  static const double kabulLat = 34.5553;
  static const double kabulLng = 69.2075;

  // Dark is the main look (Umar, 2026-11-28): dark background, white
  // text, so the liquid glass reads properly. Light stays available
  // in Settings.
  ThemeMode themeMode = ThemeMode.dark;
  String calcMethod = 'mwl'; // a PrayerMethod id (see prayer_calc.dart)
  bool asrHanafi = true;

  /// High-latitude rule: 'auto' (default), 'midnight', 'oneseventh',
  /// 'anglebased'. See [PrayerCalc].
  String highLatRule = 'auto';

  /// Per-prayer minute adjustments for [Fajr, Sunrise, Dhuhr, Asr,
  /// Maghrib, Isha], each clamped to -30..+30.
  List<int> prayerAdjust = [0, 0, 0, 0, 0, 0];

  /// Hijri date correction in days (-2..+2) for moon-sighting differences.
  int hijriOffset = 0;

  /// Azkar sets completed: "yyyy-MM-dd:morning" / ":evening" / ":after".
  Set<String> azkarDone = {};

  /// Today's tap counts per Azkar item: "yyyy-MM-dd:set:index" -> taps.
  /// Only today's entries are kept (older ones are dropped on load).
  Map<String, int> azkarCounts = {};

  /// Daily reminder for the morning / evening Azkar (off by default).
  bool azkarMorningNotify = false;
  bool azkarEveningNotify = false;

  /// Rate-the-app prompt state: how many times asked, the epoch day
  /// before which we must not ask again, and whether the user rated.
  int rateAsks = 0;
  int rateNextAfterDay = 0;
  bool rateDone = false;
  double arabicFontSize = 30;

  /// Font size of the Quran translation under each verse (reader,
  /// verse of the day). 15 was the fixed size before it was adjustable.
  double translationFontSize = 15;

  // ---- Verse of the day ----
  /// Daily morning notification with the verse of the day (on by
  /// default) and its time as minutes after midnight (08:00).
  bool votdNotify = true;
  int votdMinutes = 8 * 60;

  // ---- Daily reading goal ----
  /// Ayahs to read per day. An ayah counts once per day, after it has
  /// stayed on screen for a few seconds in the reader, or when its
  /// Mushaf page was open long enough to read (see [noteAyahsRead]).
  int dailyGoalAyahs = 10;

  /// Optional gentle evening reminder when today's goal is not met yet
  /// (off by default) and its time as minutes after midnight (21:00).
  bool goalReminderOn = false;
  int goalReminderMinutes = 21 * 60;

  /// Ayahs counted per local day: "yyyy-MM-dd" -> count.
  Map<String, int> dailyAyahCounts = {};

  /// Local days ("yyyy-MM-dd") on which the goal was reached. Stored
  /// (not derived from counts) so changing the goal later never
  /// rewrites past streaks.
  Set<String> goalMetDays = {};

  /// Ayahs counted today ("surah:ayah"), so one ayah counts once a day.
  /// Only today's set is kept; [_ayahsReadDate] says which day it is.
  Set<String> ayahsReadToday = {};
  String _ayahsReadDate = '';

  // ---- Hifz (memorisation) ----
  /// "surah:ayah" -> true (I know it) / false (needs review).
  /// Unmarked ayahs are absent.
  Map<String, bool> hifzMarks = {};

  /// Quran translation shown under each verse: 'en.yusufali' (default
  /// since round 4), 'en.pickthall', 'ur.jalandhry', 'fa.ghomshei',
  /// or 'none' (Arabic only).
  /// Replaces the old showTranslation toggle (round 3): 'none' means
  /// hidden. The old 'showTranslation' preference is still read once for
  /// users upgrading from a build that had the toggle.
  String translationId = 'en.yusufali';

  /// True when a translation is shown (translationId != 'none').
  bool get showTranslation => translationId != 'none';

  /// Active reciter (audio edition id): 'ar.alafasy' (default),
  /// 'ar.abdulsamad', 'ar.mahermuaiqly', 'ar.saoodshuraym'.
  String reciterId = 'ar.alafasy';

  /// First-run onboarding completed. Since 2026-12-22 the language
  /// and location steps are mandatory explicit choices on every
  /// fresh install (owner's order); only the download offer and
  /// Adhan steps can be skipped.
  bool onboardingDone = false;

  /// The user explicitly tapped a language in first-install setup
  /// (or is an existing user from before this gate existed).
  bool languageChosen = false;

  /// The user explicitly chose a location (GPS, city, or Kabul)
  /// in first-install setup (or is an existing user).
  bool locationChosen = false;

  /// First-install offline-download offer has been shown/answered.
  bool downloadOfferSeen = false;

  /// Downloads only on Wi-Fi (Download Manager setting, default on
  /// so a fresh install never eats mobile data by surprise).
  bool wifiOnlyDownloads = true;

  /// Anonymous analytics opt-out (Settings). Analytics only ever
  /// sends aggregate, non-personal events; see analytics.dart.
  bool analyticsOptOut = false;

  /// Prayer log: "yyyy-MM-dd" -> set of prayer names marked prayed
  /// (Fajr, Dhuhr, Asr, Maghrib, Isha). Sunrise is not a prayer and is
  /// never logged.
  Map<String, Set<String>> prayerLog = {};

  /// Verse notes: "surah:ayah" -> free text. Empty text = no note.
  Map<String, String> notes = {};

  /// Epoch days (UTC days since 1970-01-01) with reading activity:
  /// opening the reader or advancing the last-read position.
  Set<int> readingDays = {};

  /// Surahs downloaded verse-by-verse per reciter: "edition:surah"
  /// (e.g. "ar.mahermuaiqly:2"). Alafasy whole-surah files use the
  /// separate [downloadedSurahs] set below.
  Set<String> downloadedAyahSets = {};

  /// UI language: 'en' (default), 'ps' Pashto, 'fa' Dari/Farsi, 'ur' Urdu,
  /// 'ar' Arabic, 'id' Indonesian, 'tr' Turkish, 'bn' Bengali, 'fr' French,
  /// 'ms' Malay.
  String lang = 'en';
  bool get isRtl => const {'ps', 'fa', 'ur', 'ar'}.contains(lang);

  /// Mushaf style for the Arabic Quran text shown everywhere in the app:
  /// 'madani' (Uthmani script, default) or 'indopak' (IndoPak script).
  /// The text itself comes from QuranRepository; this only picks it.
  String mushafStyle = 'madani';
  bool get isIndoPak => mushafStyle == 'indopak';

  /// Khatma plan: goal days (0 = no plan), global ayah index (0-based)
  /// where the plan started, start day as epoch day.
  int khatmaDays = 0;
  int khatmaStartGlobal = 0;
  int khatmaStartDay = 0;

  /// Tasbih: total count per phrase key, and the current session target.
  Map<String, int> tasbihTotals = {};
  int tasbihTarget = 33;

  double lat = kabulLat;
  double lng = kabulLng;
  String locationName = 'Kabul (default)';
  bool locationIsGps = false;

  /// Notification toggle per prayer key: fajr, sunrise, dhuhr, asr, maghrib, isha.
  Map<String, bool> prayerNotify = {
    'Fajr': true,
    'Sunrise': false,
    'Dhuhr': true,
    'Asr': true,
    'Maghrib': true,
    'Isha': true,
  };

  /// Fasting tracker: "yyyy-MM-dd" -> fast type, one of [fastTypes]
  /// ('ramadan', 'sunnah' voluntary, 'qaza' make-up).
  Map<String, String> fastLog = {};

  /// Make-up (qaza) fasts owed in total, as the user set it with the
  /// counter. Remaining = total minus make-up fasts logged
  /// ([qazaRemaining]); the counter's +/- keeps that remaining honest.
  int qazaOwedTotal = 0;

  /// Reminder the evening before Monday and Thursday (off by default).
  bool fastReminder = false;

  // ------------------------------------------------------------------
  // Prayer extras (2026-12-08): Adhan voice, pre-prayer reminder,
  // auto-silent, Friday reminders, Qaza tracker.
  // ------------------------------------------------------------------

  /// Adhan voice for every prayer alert except Fajr: 'default' (the
  /// original athan_adhan), 'makkah', 'madinah' or 'chime'.
  String adhanVoice = 'default';

  /// Adhan voice for Fajr: 'same' (follow [adhanVoice], default),
  /// 'fajr' (Fajr Adhan with "as-salatu khayrun min an-nawm"),
  /// 'default', 'makkah', 'madinah' or 'chime'.
  String fajrAdhanVoice = 'same';

  /// Minutes before each enabled prayer alert to send a heads-up
  /// reminder: 0 (off, default), 5, 10, 15, 20 or 30.
  int preReminderMinutes = 0;

  /// Silence the phone during each prayer (needs Do Not Disturb access).
  /// Off by default.
  bool autoSilent = false;

  /// How long the auto-silent window lasts (it starts 5 minutes after
  /// the Adhan, so the Adhan itself is never cut off).
  int autoSilentMinutes = 20;

  /// 'vibrate' (default) or 'silent'.
  String autoSilentMode = 'vibrate';

  /// Friday reminders: Jumu'ah (an hour before Dhuhr) and Surah Al-Kahf
  /// (Friday morning). Off by default.
  bool jumuahReminder = false;
  bool kahfReminder = false;

  /// Live next-prayer countdown in the notification bar (a silent,
  /// ongoing notification; Android only). Off by default.
  bool prayerCountdownNotif = false;

  /// Qaza (missed prayers still owed): prayer name -> count. Keys are
  /// [qazaPrayers]. [qazaPrayersMadeUp] counts every Qaza prayer made up.
  Map<String, int> qaza = {};
  int qazaPrayersMadeUp = 0;

  static const qazaPrayers = [
    'Fajr',
    'Dhuhr',
    'Asr',
    'Maghrib',
    'Isha',
    'Witr',
  ];
  static const adhanVoices = ['default', 'makkah', 'madinah', 'chime'];
  static const fajrAdhanVoices = [
    'same',
    'fajr',
    'default',
    'makkah',
    'madinah',
    'chime',
  ];
  static const preReminderOptions = [0, 5, 10, 15, 20, 30];
  static const autoSilentOptions = [15, 20, 30, 45, 60];

  int lastReadSurah = 1;
  int lastReadAyah = 1;
  Set<String> bookmarks = {}; // "surah:ayah"
  Set<int> downloadedSurahs = {};

  bool _ready = false;
  bool get ready => _ready;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    themeMode = switch (p.getString('themeMode')) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
    calcMethod = p.getString('calcMethod') ?? 'mwl';
    asrHanafi = p.getBool('asrHanafi') ?? true;
    highLatRule = p.getString('high_lat_rule') ?? 'auto';
    if (!const {
      'auto',
      'midnight',
      'oneseventh',
      'anglebased',
    }.contains(highLatRule)) {
      highLatRule = 'auto';
    }
    final adj = (p.getStringList('prayer_adjust') ?? const [])
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    prayerAdjust = [
      for (var i = 0; i < 6; i++)
        (i < adj.length ? adj[i] : 0).clamp(-30, 30).toInt(),
    ];
    hijriOffset = (p.getInt('hijri_offset') ?? 0).clamp(-2, 2).toInt();
    azkarDone = (p.getStringList('azkar_done') ?? const []).toSet();
    final todayKey = _dateKey(DateTime.now());
    azkarCounts = {};
    for (final e in p.getStringList('azkar_counts') ?? const <String>[]) {
      final i = e.lastIndexOf('=');
      if (i <= 0 || !e.startsWith(todayKey)) continue;
      final v = int.tryParse(e.substring(i + 1));
      if (v != null && v > 0) azkarCounts[e.substring(0, i)] = v;
    }
    azkarMorningNotify = p.getBool('azkar_morning_notify') ?? false;
    azkarEveningNotify = p.getBool('azkar_evening_notify') ?? false;
    rateAsks = p.getInt('rate_asks') ?? 0;
    rateNextAfterDay = p.getInt('rate_next_after_day') ?? 0;
    rateDone = p.getBool('rate_done') ?? false;
    arabicFontSize = p.getDouble('arabicFontSize') ?? 30;
    translationFontSize = (p.getDouble('translation_font_size') ?? 15)
        .clamp(12.0, 26.0)
        .toDouble();
    votdNotify = p.getBool('votd_notify') ?? true;
    votdMinutes = (p.getInt('votd_minutes') ?? 8 * 60).clamp(0, 1439).toInt();
    dailyGoalAyahs = (p.getInt('daily_goal_ayahs') ?? 10)
        .clamp(1, 1000)
        .toInt();
    goalReminderOn = p.getBool('goal_reminder_on') ?? false;
    goalReminderMinutes = (p.getInt('goal_reminder_minutes') ?? 21 * 60)
        .clamp(0, 1439)
        .toInt();
    dailyAyahCounts = {};
    for (final e in p.getStringList('daily_ayah_counts') ?? const <String>[]) {
      final i = e.indexOf('=');
      if (i <= 0) continue;
      final v = int.tryParse(e.substring(i + 1));
      if (v != null && v > 0) dailyAyahCounts[e.substring(0, i)] = v;
    }
    goalMetDays = (p.getStringList('goal_met_days') ?? const []).toSet();
    _ayahsReadDate = p.getString('ayahs_read_date') ?? '';
    ayahsReadToday = _ayahsReadDate == todayKey
        ? (p.getStringList('ayahs_read_today') ?? const []).toSet()
        : <String>{};
    if (_ayahsReadDate != todayKey) _ayahsReadDate = todayKey;
    hifzMarks = {};
    for (final e in p.getStringList('hifz_marks') ?? const <String>[]) {
      final i = e.indexOf('=');
      if (i <= 0) continue;
      hifzMarks[e.substring(0, i)] = e.substring(i + 1) == '1';
    }
    translationId =
        p.getString('translation_id') ??
        ((p.getBool('showTranslation') ?? true) ? 'en.yusufali' : 'none');
    reciterId = p.getString('reciter_id') ?? 'ar.alafasy';
    // No stored flag: an install from before onboarding existed. If it
    // already saved a location, it is an existing user — skip the flow.
    onboardingDone =
        p.getBool('onboarding_done') ??
        (p.containsKey('lat') || p.containsKey('locationName'));
    // Existing users (onboarding already done, incl. legacy installs)
    // are never re-gated; fresh installs must choose explicitly.
    languageChosen = p.getBool('language_chosen') ?? onboardingDone;
    locationChosen = p.getBool('location_chosen') ?? onboardingDone;
    downloadOfferSeen = p.getBool('download_offer_seen') ?? onboardingDone;
    wifiOnlyDownloads = p.getBool('wifi_only_downloads') ?? true;
    analyticsOptOut = p.getBool('analytics_opt_out') ?? false;
    final logEntries = p.getStringList('prayer_log') ?? const [];
    final log = <String, Set<String>>{};
    for (final e in logEntries) {
      final i = e.indexOf(':');
      if (i > 0) {
        log.putIfAbsent(e.substring(0, i), () => {}).add(e.substring(i + 1));
      }
    }
    prayerLog = log;
    try {
      final rawNotes = p.getString('verse_notes_json');
      if (rawNotes != null && rawNotes.isNotEmpty) {
        final decoded = jsonDecode(rawNotes) as Map<String, dynamic>;
        notes = decoded.map((k, v) => MapEntry(k, v as String));
      }
    } catch (_) {
      notes = {};
    }
    readingDays = (p.getStringList('reading_days') ?? const [])
        .map((e) => int.tryParse(e) ?? -1)
        .where((d) => d >= 0)
        .toSet();
    downloadedAyahSets = (p.getStringList('downloaded_ayah_sets') ?? const [])
        .toSet();
    lang = p.getString('ui_lang') ?? 'en';
    mushafStyle = p.getString('mushaf_style') ?? 'madani';
    khatmaDays = p.getInt('khatma_days') ?? 0;
    khatmaStartGlobal = p.getInt('khatma_start_global') ?? 0;
    khatmaStartDay = p.getInt('khatma_start_day') ?? 0;
    tasbihTarget = p.getInt('tasbih_target') ?? 33;
    tasbihTotals = {
      for (final e in p.getStringList('tasbih_totals') ?? const [])
        if (e.contains(':'))
          e.split(':')[0]: int.tryParse(e.split(':')[1]) ?? 0,
    };
    lat = p.getDouble('lat') ?? kabulLat;
    lng = p.getDouble('lng') ?? kabulLng;
    locationName = p.getString('locationName') ?? 'Kabul (default)';
    locationIsGps = p.getBool('locationIsGps') ?? false;
    for (final k in prayerNotify.keys.toList()) {
      prayerNotify[k] = p.getBool('notify_$k') ?? prayerNotify[k]!;
    }
    fastLog = {};
    for (final e in p.getStringList('fast_log') ?? const <String>[]) {
      final i = e.indexOf('=');
      if (i <= 0) continue;
      final type = e.substring(i + 1);
      if (fastTypes.contains(type)) fastLog[e.substring(0, i)] = type;
    }
    qazaOwedTotal = (p.getInt('qaza_owed_total') ?? 0).clamp(0, 100000).toInt();
    fastReminder = p.getBool('fast_reminder') ?? false;
    adhanVoice = p.getString('adhan_voice') ?? 'default';
    if (!adhanVoices.contains(adhanVoice)) adhanVoice = 'default';
    fajrAdhanVoice = p.getString('fajr_adhan_voice') ?? 'same';
    if (!fajrAdhanVoices.contains(fajrAdhanVoice)) fajrAdhanVoice = 'same';
    preReminderMinutes = p.getInt('pre_reminder_min') ?? 0;
    if (!preReminderOptions.contains(preReminderMinutes)) {
      preReminderMinutes = 0;
    }
    autoSilent = p.getBool('auto_silent') ?? false;
    autoSilentMinutes = p.getInt('auto_silent_min') ?? 20;
    if (!autoSilentOptions.contains(autoSilentMinutes)) autoSilentMinutes = 20;
    autoSilentMode = p.getString('auto_silent_mode') == 'silent'
        ? 'silent'
        : 'vibrate';
    jumuahReminder = p.getBool('jumuah_reminder') ?? false;
    kahfReminder = p.getBool('kahf_reminder') ?? false;
    prayerCountdownNotif = p.getBool('prayer_countdown_notif') ?? false;
    qaza = {};
    for (final e in p.getStringList('qaza_counts') ?? const <String>[]) {
      final i = e.indexOf(':');
      if (i <= 0) continue;
      final name = e.substring(0, i);
      final v = int.tryParse(e.substring(i + 1));
      if (qazaPrayers.contains(name) && v != null && v > 0) qaza[name] = v;
    }
    qazaPrayersMadeUp = (p.getInt('qaza_made_up') ?? 0)
        .clamp(0, 1 << 30)
        .toInt();
    lastReadSurah = p.getInt('lastReadSurah') ?? 1;
    lastReadAyah = p.getInt('lastReadAyah') ?? 1;
    bookmarks = (p.getStringList('bookmarks') ?? const []).toSet();
    downloadedSurahs = (p.getStringList('downloadedSurahs') ?? const [])
        .map(int.parse)
        .toSet();
    // Round 4: Yusuf Ali is the new default English translation, for
    // new installs AND existing users. One-time migration, done here
    // at the END of load (all fields are read, so _save is safe):
    // anyone still on the old default (Pickthall) moves to Yusuf Ali
    // once. The flag keeps it one-time, so a user who re-picks
    // Pickthall afterwards is never moved again.
    if (p.getBool('translation_migrated_yusufali') != true) {
      if (translationId == 'en.pickthall') translationId = 'en.yusufali';
      await p.setBool('translation_migrated_yusufali', true);
      await _save();
    }
    _applyDerived();
    _ready = true;
    notifyListeners();
  }

  /// Pushes settings that other layers read statically.
  void _applyDerived() {
    HijriDate.dayOffset = hijriOffset;
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('themeMode', themeMode.name);
    await p.setString('calcMethod', calcMethod);
    await p.setBool('asrHanafi', asrHanafi);
    await p.setString('high_lat_rule', highLatRule);
    await p.setStringList(
      'prayer_adjust',
      prayerAdjust.map((e) => '$e').toList(),
    );
    await p.setInt('hijri_offset', hijriOffset);
    await p.setStringList('azkar_done', azkarDone.toList());
    await p.setStringList('azkar_counts', [
      for (final e in azkarCounts.entries) '${e.key}=${e.value}',
    ]);
    await p.setBool('azkar_morning_notify', azkarMorningNotify);
    await p.setBool('azkar_evening_notify', azkarEveningNotify);
    await p.setInt('rate_asks', rateAsks);
    await p.setInt('rate_next_after_day', rateNextAfterDay);
    await p.setBool('rate_done', rateDone);
    await p.setDouble('arabicFontSize', arabicFontSize);
    await p.setDouble('translation_font_size', translationFontSize);
    await p.setBool('votd_notify', votdNotify);
    await p.setInt('votd_minutes', votdMinutes);
    await p.setInt('daily_goal_ayahs', dailyGoalAyahs);
    await p.setBool('goal_reminder_on', goalReminderOn);
    await p.setInt('goal_reminder_minutes', goalReminderMinutes);
    await p.setStringList('daily_ayah_counts', [
      for (final e in dailyAyahCounts.entries) '${e.key}=${e.value}',
    ]);
    await p.setStringList('goal_met_days', goalMetDays.toList());
    await p.setString('ayahs_read_date', _ayahsReadDate);
    await p.setStringList('ayahs_read_today', ayahsReadToday.toList());
    await p.setStringList('hifz_marks', [
      for (final e in hifzMarks.entries) '${e.key}=${e.value ? 1 : 0}',
    ]);
    await p.setString('translation_id', translationId);
    await p.setString('reciter_id', reciterId);
    await p.setBool('onboarding_done', onboardingDone);
    await p.setBool('language_chosen', languageChosen);
    await p.setBool('location_chosen', locationChosen);
    await p.setBool('download_offer_seen', downloadOfferSeen);
    await p.setBool('wifi_only_downloads', wifiOnlyDownloads);
    await p.setBool('analytics_opt_out', analyticsOptOut);
    await p.setStringList('prayer_log', [
      for (final date in prayerLog.keys)
        for (final prayer in prayerLog[date]!) '$date:$prayer',
    ]);
    await p.setString('verse_notes_json', jsonEncode(notes));
    await p.setStringList(
      'reading_days',
      readingDays.map((d) => d.toString()).toList(),
    );
    await p.setStringList('downloaded_ayah_sets', downloadedAyahSets.toList());
    await p.setString('ui_lang', lang);
    await p.setString('mushaf_style', mushafStyle);
    await p.setInt('khatma_days', khatmaDays);
    await p.setInt('khatma_start_global', khatmaStartGlobal);
    await p.setInt('khatma_start_day', khatmaStartDay);
    await p.setInt('tasbih_target', tasbihTarget);
    await p.setStringList(
      'tasbih_totals',
      tasbihTotals.entries.map((e) => '${e.key}:${e.value}').toList(),
    );
    await p.setDouble('lat', lat);
    await p.setDouble('lng', lng);
    await p.setString('locationName', locationName);
    await p.setBool('locationIsGps', locationIsGps);
    for (final e in prayerNotify.entries) {
      await p.setBool('notify_${e.key}', e.value);
    }
    await p.setStringList('fast_log', [
      for (final e in fastLog.entries) '${e.key}=${e.value}',
    ]);
    await p.setInt('qaza_owed_total', qazaOwedTotal);
    await p.setBool('fast_reminder', fastReminder);
    await p.setString('adhan_voice', adhanVoice);
    await p.setString('fajr_adhan_voice', fajrAdhanVoice);
    await p.setInt('pre_reminder_min', preReminderMinutes);
    await p.setBool('auto_silent', autoSilent);
    await p.setInt('auto_silent_min', autoSilentMinutes);
    await p.setString('auto_silent_mode', autoSilentMode);
    await p.setBool('jumuah_reminder', jumuahReminder);
    await p.setBool('kahf_reminder', kahfReminder);
    await p.setBool('prayer_countdown_notif', prayerCountdownNotif);
    await p.setStringList('qaza_counts', [
      for (final e in qaza.entries)
        if (e.value > 0) '${e.key}:${e.value}',
    ]);
    await p.setInt('qaza_made_up', qazaPrayersMadeUp);
    await p.setInt('lastReadSurah', lastReadSurah);
    await p.setInt('lastReadAyah', lastReadAyah);
    await p.setStringList('bookmarks', bookmarks.toList());
    await p.setStringList(
      'downloadedSurahs',
      downloadedSurahs.map((e) => '$e').toList(),
    );
  }

  void update(VoidCallback fn) {
    fn();
    _applyDerived();
    notifyListeners();
    _save();
  }

  void setLastRead(int surah, int ayah) {
    if (surah == lastReadSurah && ayah == lastReadAyah) return;
    lastReadSurah = surah;
    lastReadAyah = ayah;
    readingDays.add(_epochDayNow());
    _save();
    notifyListeners();
  }

  bool isBookmarked(int surah, int ayah) => bookmarks.contains('$surah:$ayah');

  void toggleBookmark(int surah, int ayah) {
    update(() {
      final key = '$surah:$ayah';
      if (!bookmarks.remove(key)) bookmarks.add(key);
    });
  }

  void setKhatma(int days, int startGlobal) {
    update(() {
      khatmaDays = days;
      khatmaStartGlobal = startGlobal;
      khatmaStartDay = DateTime.now().difference(DateTime.utc(1970)).inDays;
    });
  }

  void clearKhatma() => update(() => khatmaDays = 0);

  void addTasbihTotal(String key, int delta) =>
      update(() => tasbihTotals[key] = (tasbihTotals[key] ?? 0) + delta);

  void markDownloaded(int surah) => update(() => downloadedSurahs.add(surah));
  void unmarkDownloaded(int surah) =>
      update(() => downloadedSurahs.remove(surah));

  // ------------------------------------------------------------------
  // Round 3: reciter, translation, onboarding, prayer log, notes,
  // reading streak, per-reciter downloads.
  // ------------------------------------------------------------------

  void setReciter(String id) => update(() => reciterId = id);

  void setTranslation(String id) => update(() => translationId = id);

  void completeOnboarding() => update(() => onboardingDone = true);

  /// True only when first-install setup is fully satisfied.
  bool get setupComplete =>
      onboardingDone && languageChosen && locationChosen;

  static int _epochDayNow() =>
      DateTime.now().difference(DateTime.utc(1970)).inDays;

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Toggle one prayer as prayed on [date] (prayer names: Fajr, Dhuhr,
  /// Asr, Maghrib, Isha).
  void togglePrayed(DateTime date, String prayer) {
    update(() {
      final key = _dateKey(date);
      final set = prayerLog.putIfAbsent(key, () => {});
      if (!set.remove(prayer)) set.add(prayer);
      if (set.isEmpty) prayerLog.remove(key);
    });
  }

  bool isPrayed(DateTime date, String prayer) =>
      prayerLog[_dateKey(date)]?.contains(prayer) ?? false;

  /// How many of the 5 prayers were marked prayed on [date].
  int prayedCountOn(DateTime date) => prayerLog[_dateKey(date)]?.length ?? 0;

  /// Prayed counts for the last 7 days, oldest first.
  List<int> prayedLast7Days() {
    final now = DateTime.now();
    return List.generate(
      7,
      (i) => prayedCountOn(now.subtract(Duration(days: 6 - i))),
    );
  }

  /// Free-text note on one verse (empty string = no note).
  String noteFor(int surah, int ayah) => notes['$surah:$ayah'] ?? '';

  void setNote(int surah, int ayah, String text) {
    update(() {
      final key = '$surah:$ayah';
      if (text.trim().isEmpty) {
        notes.remove(key);
      } else {
        notes[key] = text.trim();
      }
    });
  }

  void deleteNote(int surah, int ayah) =>
      update(() => notes.remove('$surah:$ayah'));

  /// Notes sorted by surah then ayah: (surah, ayah, text).
  List<(int, int, String)> get notesSorted {
    final out = <(int, int, String)>[];
    for (final entry in notes.entries) {
      final parts = entry.key.split(':');
      if (parts.length != 2) continue;
      final s = int.tryParse(parts[0]);
      final a = int.tryParse(parts[1]);
      if (s == null || a == null) continue;
      out.add((s, a, entry.value));
    }
    out.sort(
      (x, y) => x.$1 != y.$1 ? x.$1.compareTo(y.$1) : x.$2.compareTo(y.$2),
    );
    return out;
  }

  /// Mark today as a reading day (called when the reader opens).
  void recordReadingDay() {
    if (readingDays.add(_epochDayNow())) {
      _save();
      notifyListeners();
    }
  }

  /// Consecutive days with reading activity, ending today (or yesterday
  /// if today has no activity yet).
  int get readingStreak {
    var day = _epochDayNow();
    if (!readingDays.contains(day)) day -= 1;
    var streak = 0;
    while (readingDays.contains(day)) {
      streak++;
      day -= 1;
    }
    return streak;
  }

  bool get readToday => readingDays.contains(_epochDayNow());

  // ------------------------------------------------------------------
  // Daily habits: prayer streak, totals, Azkar, rate prompt.
  // ------------------------------------------------------------------

  /// True when all five prayers are marked prayed on [date].
  bool allFivePrayedOn(DateTime date) => prayedCountOn(date) >= 5;

  /// Consecutive days with all five prayers marked, ending today (or
  /// yesterday while today is still incomplete). Capped at 3660 days.
  int get prayerStreak {
    var day = DateTime.now();
    if (!allFivePrayedOn(day)) day = day.subtract(const Duration(days: 1));
    var streak = 0;
    while (streak < 3660 && allFivePrayedOn(day)) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Every prayer ever marked prayed.
  int get totalPrayed {
    var n = 0;
    for (final s in prayerLog.values) {
      n += s.length;
    }
    return n;
  }

  /// Sum of the tasbih counters (all phrases).
  int get tasbihLifetime {
    var n = 0;
    for (final v in tasbihTotals.values) {
      n += v;
    }
    return n;
  }

  /// Longest run of consecutive reading days ever recorded.
  int get longestReadingStreak {
    if (readingDays.isEmpty) return 0;
    final days = readingDays.toList()..sort();
    var best = 1;
    var run = 1;
    for (var i = 1; i < days.length; i++) {
      if (days[i] == days[i - 1] + 1) {
        run++;
        if (run > best) best = run;
      } else if (days[i] != days[i - 1]) {
        run = 1;
      }
    }
    return best;
  }

  Timer? _saveTimer;

  /// Persist soon (coalesces rapid taps into one write).
  void _saveSoon() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), _save);
  }

  String _azkarCountKey(String set, int index) =>
      '${_dateKey(DateTime.now())}:$set:$index';

  /// Taps recorded today for item [index] of Azkar set [set].
  int azkarTaps(String set, int index) =>
      azkarCounts[_azkarCountKey(set, index)] ?? 0;

  /// Record one tap (never above [target]); returns the new tap count.
  int azkarTap(String set, int index, int target) {
    final k = _azkarCountKey(set, index);
    final next = ((azkarCounts[k] ?? 0) + 1).clamp(0, target).toInt();
    azkarCounts[k] = next;
    notifyListeners();
    _saveSoon();
    return next;
  }

  /// Clear today's taps for one Azkar set.
  void azkarResetSet(String set) {
    final prefix = '${_dateKey(DateTime.now())}:$set:';
    update(() => azkarCounts.removeWhere((k, _) => k.startsWith(prefix)));
  }

  String azkarKey(DateTime date, String set) => '${_dateKey(date)}:$set';

  bool isAzkarDone(DateTime date, String set) =>
      azkarDone.contains(azkarKey(date, set));

  void setAzkarDone(DateTime date, String set, bool done) {
    update(() {
      final k = azkarKey(date, set);
      if (done) {
        azkarDone.add(k);
      } else {
        azkarDone.remove(k);
      }
    });
  }

  /// Consecutive days on which at least one Azkar set was completed.
  int get azkarStreak {
    bool any(DateTime d) =>
        isAzkarDone(d, 'morning') ||
        isAzkarDone(d, 'evening') ||
        isAzkarDone(d, 'after');
    var day = DateTime.now();
    if (!any(day)) day = day.subtract(const Duration(days: 1));
    var streak = 0;
    while (streak < 3660 && any(day)) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Should the "rate QUBA" prompt be shown now? Only after a real
  /// achievement (7-day prayer or reading streak), at most twice, and
  /// never again once the user rated.
  bool get shouldAskForRating {
    if (rateDone || rateAsks >= 2) return false;
    if (_epochDayNow() < rateNextAfterDay) return false;
    return prayerStreak >= 7 || readingStreak >= 7;
  }

  /// Record that the prompt was shown; the next one waits 30 days.
  void noteRatingAsked() => update(() {
    rateAsks++;
    rateNextAfterDay = _epochDayNow() + 30;
  });

  void noteRated() => update(() => rateDone = true);

  // ------------------------------------------------------------------
  // Daily reading goal (ayahs per day) + goal streak.
  // ------------------------------------------------------------------

  /// Today's local date key ("yyyy-MM-dd").
  String get todayKey => _dateKey(DateTime.now());

  /// Ayahs counted today (0 after midnight until something is read).
  int get ayahsReadTodayCount =>
      _ayahsReadDate == todayKey ? ayahsReadToday.length : 0;

  bool get goalMetToday => goalMetDays.contains(todayKey);

  /// Today's progress towards the goal, 0..1.
  double get goalProgressToday => dailyGoalAyahs <= 0
      ? 1
      : (ayahsReadTodayCount / dailyGoalAyahs).clamp(0.0, 1.0).toDouble();

  /// Count [ayahs] (surah, ayah) as read today. Each ayah counts once
  /// per day. Returns true when this call just reached today's goal
  /// (the caller cancels today's goal reminder then).
  bool noteAyahsRead(Iterable<(int, int)> ayahs) {
    final today = todayKey;
    if (_ayahsReadDate != today) {
      _ayahsReadDate = today;
      ayahsReadToday = {};
    }
    var added = false;
    for (final (surah, ayah) in ayahs) {
      if (ayahsReadToday.add('$surah:$ayah')) added = true;
    }
    if (!added) return false;
    dailyAyahCounts[today] = ayahsReadToday.length;
    readingDays.add(_epochDayNow());
    final justMet =
        ayahsReadToday.length >= dailyGoalAyahs && goalMetDays.add(today);
    _pruneDailyCounts();
    notifyListeners();
    _saveSoon();
    return justMet;
  }

  /// Keep about 13 months of per-day counts (the met days are kept
  /// forever: they are what the best streak is computed from).
  void _pruneDailyCounts() {
    if (dailyAyahCounts.length <= 400) return;
    final keys = dailyAyahCounts.keys.toList()..sort();
    for (final k in keys.take(keys.length - 400)) {
      dailyAyahCounts.remove(k);
    }
  }

  /// Change the daily goal. Only today's status follows the new goal;
  /// past days keep the status they earned.
  void setDailyGoal(int ayahs) => update(() {
    dailyGoalAyahs = ayahs.clamp(1, 1000).toInt();
    final today = todayKey;
    if (ayahsReadTodayCount >= dailyGoalAyahs) {
      goalMetDays.add(today);
    } else {
      goalMetDays.remove(today);
    }
  });

  static DateTime _dayBefore(DateTime d) =>
      DateTime(d.year, d.month, d.day - 1);

  /// Consecutive days with the goal met, ending today (or yesterday
  /// while today's goal is still open). Capped at 3660 days.
  int get goalStreak {
    var day = DateTime.now();
    if (!goalMetDays.contains(_dateKey(day))) day = _dayBefore(day);
    var streak = 0;
    while (streak < 3660 && goalMetDays.contains(_dateKey(day))) {
      streak++;
      day = _dayBefore(day);
    }
    return streak;
  }

  /// Longest run of consecutive goal-met days ever.
  int get bestGoalStreak {
    final days = <int>[];
    for (final k in goalMetDays) {
      final d = DateTime.tryParse(k);
      if (d == null) continue;
      days.add(
        DateTime.utc(
          d.year,
          d.month,
          d.day,
        ).difference(DateTime.utc(1970)).inDays,
      );
    }
    if (days.isEmpty) return 0;
    days.sort();
    var best = 1;
    var run = 1;
    for (var i = 1; i < days.length; i++) {
      if (days[i] == days[i - 1] + 1) {
        run++;
        if (run > best) best = run;
      } else if (days[i] != days[i - 1]) {
        run = 1;
      }
    }
    return best;
  }

  // ------------------------------------------------------------------
  // Hifz (memorisation) marks.
  // ------------------------------------------------------------------

  /// true = "I know it", false = "Needs review", null = not marked.
  bool? hifzMark(int surah, int ayah) => hifzMarks['$surah:$ayah'];

  /// Set (or clear, with null) one ayah's memorisation mark.
  void setHifzMark(int surah, int ayah, bool? known) => update(() {
    final key = '$surah:$ayah';
    if (known == null) {
      hifzMarks.remove(key);
    } else {
      hifzMarks[key] = known;
    }
  });

  int _hifzCount(int surah, bool known) {
    final prefix = '$surah:';
    var n = 0;
    for (final e in hifzMarks.entries) {
      if (e.value == known && e.key.startsWith(prefix)) n++;
    }
    return n;
  }

  /// Ayahs of [surah] marked "I know it".
  int hifzKnownCount(int surah) => _hifzCount(surah, true);

  /// Ayahs of [surah] marked "Needs review".
  int hifzReviewCount(int surah) => _hifzCount(surah, false);

  /// Surahs with at least one memorisation mark, ascending.
  List<int> get hifzSurahs {
    final out = <int>{};
    for (final k in hifzMarks.keys) {
      final s = int.tryParse(k.split(':').first);
      if (s != null) out.add(s);
    }
    return out.toList()..sort();
  }

  /// Clear every memorisation mark of one surah.
  void clearHifzSurah(int surah) =>
      update(() => hifzMarks.removeWhere((k, _) => k.startsWith('$surah:')));

  // ------------------------------------------------------------------
  // Fasting tracker (Ramadan, voluntary sunnah, make-up/qaza).
  // ------------------------------------------------------------------

  /// The fast types the tracker logs.
  static const List<String> fastTypes = ['ramadan', 'sunnah', 'qaza'];

  /// The fast type logged on [date], or null when none.
  String? fastOn(DateTime date) => fastLog[_dateKey(date)];

  /// Log a fast of [type] on [date]; null clears the day.
  void setFast(DateTime date, String? type) {
    if (type != null && !fastTypes.contains(type)) return;
    update(() {
      final key = _dateKey(date);
      if (type == null) {
        fastLog.remove(key);
      } else {
        fastLog[key] = type;
      }
    });
  }

  /// Make-up fasts logged so far.
  int get qazaMadeUp => fastLog.values.where((t) => t == 'qaza').length;

  /// Make-up fasts still owed (never negative).
  int get qazaRemaining {
    final r = qazaOwedTotal - qazaMadeUp;
    return r < 0 ? 0 : r;
  }

  /// Change the remaining make-up fasts by [delta] (the +/- counter).
  /// The total is re-based on what has been made up, so remaining moves
  /// by exactly one per tap and never goes below zero.
  void adjustQazaRemaining(int delta) {
    final next = (qazaRemaining + delta).clamp(0, 10000).toInt();
    update(() => qazaOwedTotal = qazaMadeUp + next);
  }

  /// Fasts of [type] (or any type when null) logged in [year]/[month]
  /// (month null = the whole year).
  int fastCount({String? type, required int year, int? month}) {
    final prefix = month == null
        ? '${year.toString().padLeft(4, '0')}-'
        : '${year.toString().padLeft(4, '0')}-'
              '${month.toString().padLeft(2, '0')}-';
    var n = 0;
    for (final e in fastLog.entries) {
      if (!e.key.startsWith(prefix)) continue;
      if (type == null || e.value == type) n++;
    }
    return n;
  }

  /// Every fast of [type] ever logged (all types when null).
  int fastTotal([String? type]) => type == null
      ? fastLog.length
      : fastLog.values.where((t) => t == type).length;

  /// Per-reciter verse-by-verse downloads ("edition:surah").
  bool isSurahDownloadedFor(String reciter, int surah) =>
      downloadedAyahSets.contains('$reciter:$surah');

  void markSurahDownloadedFor(String reciter, int surah) =>
      update(() => downloadedAyahSets.add('$reciter:$surah'));

  void unmarkSurahDownloadedFor(String reciter, int surah) =>
      update(() => downloadedAyahSets.remove('$reciter:$surah'));

  // ------------------------------------------------------------------
  // Qaza (missed prayers) tracker.
  // ------------------------------------------------------------------

  /// Upper bound per prayer: 100 years of daily prayers.
  static const qazaMax = 36600;

  int qazaFor(String prayer) => qaza[prayer] ?? 0;

  /// Every Qaza prayer still owed.
  int get qazaTotal {
    var n = 0;
    for (final v in qaza.values) {
      n += v;
    }
    return n;
  }

  /// Change the owed count for [prayer] by [delta] (never below 0).
  void qazaAdjust(String prayer, int delta) {
    if (!qazaPrayers.contains(prayer)) return;
    update(() {
      final next = (qazaFor(prayer) + delta).clamp(0, qazaMax).toInt();
      if (next == 0) {
        qaza.remove(prayer);
      } else {
        qaza[prayer] = next;
      }
    });
  }

  /// One Qaza of [prayer] was prayed: owed -1, made-up +1.
  void qazaMakeUp(String prayer) {
    if (qazaFor(prayer) <= 0) return;
    update(() {
      final next = qazaFor(prayer) - 1;
      if (next <= 0) {
        qaza.remove(prayer);
      } else {
        qaza[prayer] = next;
      }
      qazaPrayersMadeUp++;
    });
  }

  /// Add [days] missed days: one of each of the five prayers per day,
  /// plus Witr when [includeWitr].
  void qazaAddDays(int days, {required bool includeWitr}) {
    if (days <= 0) return;
    update(() {
      for (final name in qazaPrayers) {
        if (name == 'Witr' && !includeWitr) continue;
        qaza[name] = (qazaFor(name) + days).clamp(0, qazaMax).toInt();
      }
    });
  }

  /// Clear every owed count (the made-up total is kept).
  void qazaReset() => update(() => qaza.clear());
}

/// Global app state singleton.
final appState = AppState();
