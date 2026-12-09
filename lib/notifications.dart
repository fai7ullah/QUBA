import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'app_state.dart';
import 'i18n.dart';
import 'prayer_calc.dart';
import 'prayer_extras.dart';
import 'prayer_native.dart';
import 'prayer_service.dart';
import 'verse_of_day.dart';

/// Result of a [NotificationService.scheduleAll] run. Scheduling never
/// fails silently: the caller (and the Settings screen) can see exactly
/// what happened.
/// - [scheduled]: alerts actually registered.
/// - [failed]: prayers that could not be scheduled at all.
/// - [exactAlarms]: whether exact alarms were used (false = fell back
///   to inexact scheduling because the exact-alarm permission is off).
class ScheduleResult {
  const ScheduleResult({
    required this.scheduled,
    required this.failed,
    required this.exactAlarms,
  });
  final int scheduled;
  final int failed;
  final bool exactAlarms;

  bool get ok => failed == 0 && scheduled > 0;
}

/// Permission state for the Settings screen. Both flags come from live
/// platform queries, never from cached guesses.
class NotificationPermissionState {
  const NotificationPermissionState({
    required this.notificationsEnabled,
    required this.exactAlarmsEnabled,
  });
  final bool notificationsEnabled;
  final bool exactAlarmsEnabled;

  bool get allGranted => notificationsEnabled && exactAlarmsEnabled;
}

/// Prayer alert scheduling with exact alarms.
/// - Times are computed on-device; notifications are scheduled 7 days ahead.
/// - Rescheduling happens on every app start and on any relevant settings
///   change; after a device reboot, Android restores the plugin's stored
///   alarms via the boot receiver declared in AndroidManifest, and the app
///   re-registers the rolling 7-day window on next open.
/// - Round 4 (2026-11-21): the 7-day Athan soak test FAILED at day 3 —
//    no notifications at all on the owner's OPPO. Prime suspects: a
///   denied notification / exact-alarm permission (init used to ignore
///   the results, so a denial failed SILENTLY) or ColorOS battery
///   optimisation killing the alarms. This version surfaces the
///   permission state in Settings, never fails silently, falls back to
///   inexact scheduling when exact alarms are denied, and offers a
///   1-minute test notification.
/// - The notification sound is the Adhan the user picked (Settings >
///   Adhan & prayer alerts): one channel per sound, see [AdhanSound]
///   (the default voice keeps channel prayer_athan_v4).
///   Android locks a channel's sound at first creation, so the new
///   sound needed a NEW channel id — changing the file alone would not
///   have changed the sound on existing installs.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// v3 (2026-12-07): plays the Adhan as an ALARM sound, so it is heard
  /// even when the ringer/notification volume is low. A new id is needed
  /// because Android locks a channel's sound settings at creation.
  /// v4 (2026-12-08): build-35 shipped without the sound file (stripped by
  /// resource shrinking), so v3 may be locked to no sound on some phones.
  static const _channelId = 'prayer_athan_v4';
  static const _oldChannelIds = [
    'prayer_athan',
    'prayer_athan_v2',
    'prayer_athan_v3',
  ];
  static const _power = MethodChannel('quba/power');

  /// The round-1..3 channel (short chime sound). Deleted on init so the
  /// old channel — and its locked-in chime — cannot linger.
  static const _legacyChannelId = 'prayer_athan';

  /// Notification id for the 1-minute test alert. Prayer alerts use
  /// 1000 + day * 10 + prayerIndex, so 7 can never collide.
  static const testNotificationId = 7;

  /// Last scheduleAll outcome, for the Settings screen to display.
  ScheduleResult? lastResult;

  /// Opens the reader at a verse. Set by main.dart (it owns the
  /// navigator); used when the user taps a verse-of-the-day or a
  /// reading-goal notification.
  static void Function(int surah, int ayah)? onOpenVerse;

  /// Payloads: `votd:<surah>:<ayah>` opens that verse; `goal` opens the
  /// reader at the last-read place. Anything else (prayer, Azkar, test
  /// alerts) just opens the app as before.
  static void _handlePayload(String? payload) {
    final open = onOpenVerse;
    if (payload == null || open == null) return;
    if (payload.startsWith('votd:')) {
      final parts = payload.split(':');
      if (parts.length != 3) return;
      final s = int.tryParse(parts[1]);
      final a = int.tryParse(parts[2]);
      if (s != null && a != null) open(s, a);
    } else if (payload == 'goal') {
      open(appState.lastReadSurah, appState.lastReadAyah);
    }
  }

  Future<void> init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('QUBA tz fallback: $e');
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Kabul'));
      } catch (_) {}
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      const InitializationSettings(android: androidInit),
      onDidReceiveNotificationResponse: (r) => _handlePayload(r.payload),
    );
    // App launched by tapping a notification: open what it points at.
    try {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _handlePayload(launch!.notificationResponse?.payload);
      }
    } catch (_) {}

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      // Drop the legacy chime channel (best-effort).
      for (final id in [_legacyChannelId, ..._oldChannelIds]) {
        try {
          await android.deleteNotificationChannel(id);
        } catch (_) {}
      }
      // Ask for the notification permission once (a normal runtime
      // dialog on Android 13+; on older Android, and when the user has
      // already decided, it just returns the stored decision).
      // The result is NOT trusted here — Settings re-queries the live
      // state with [permissionState] instead.
      // First run: the onboarding Adhan step asks instead, in context.
      if (appState.onboardingDone) {
        try {
          await android.requestNotificationsPermission();
        } catch (_) {}
      }
      // Battery optimisation (ColorOS/MIUI etc. kill alarms of
      // optimised apps): ask once to exempt QUBA so the Adhan fires.
      // (Not during first-run onboarding either: it is asked next launch.)
      if (appState.onboardingDone) await _askBatteryExemptionOnce();
      // NOTE: exact alarms are NOT requested here — on Android 12+
      // that call opens the system settings page, which must only
      // happen when the user taps the button in Settings.
    }
    _initialized = true;
  }

  Future<void> _askBatteryExemptionOnce() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('asked_battery_exemption') == true) return;
      await prefs.setBool('asked_battery_exemption', true);
      await _power.invokeMethod('requestIgnoreBatteryOptimizations');
    } catch (_) {}
  }

  /// Opens the system prompt to let QUBA run alarms without battery
  /// restrictions. Returns true when already exempt.
  Future<bool> requestBatteryExemption() async {
    try {
      return await _power.invokeMethod<bool>(
            'requestIgnoreBatteryOptimizations',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Live permission state, queried from the platform each time.
  Future<NotificationPermissionState> permissionState() async {
    if (!_initialized) await init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) {
      // Non-Android: no runtime permission model for notifications.
      return const NotificationPermissionState(
        notificationsEnabled: true,
        exactAlarmsEnabled: true,
      );
    }
    var notif = true;
    var exact = false;
    try {
      notif = await android.areNotificationsEnabled() ?? true;
    } catch (_) {}
    try {
      exact = await android.canScheduleExactNotifications() ?? false;
    } catch (_) {}
    return NotificationPermissionState(
      notificationsEnabled: notif,
      exactAlarmsEnabled: exact,
    );
  }

  /// Ask Android for the notification permission. Returns true when
  /// granted. On Android 13+, if the user previously denied, the system
  /// shows no dialog and this returns false — the user must then enable
  /// it in the system settings (Settings offers that button).
  Future<bool> requestNotificationPermission() async {
    if (!_initialized) await init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return true;
    try {
      return await android.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Ask Android for the exact-alarm permission (needed for on-time Athan).
  /// Returns true when granted, or when the platform does not need it.
  /// On Android 12+ this opens the system "Alarms & reminders" page.
  Future<bool> requestExactAlarmPermission() async {
    if (!_initialized) await init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return true;
    try {
      return await android.requestExactAlarmsPermission() ?? true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _canScheduleExact() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return true;
    try {
      return await android.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Channel name for one Adhan voice. The default voice keeps the
  /// original name so existing installs see no change.
  String _channelName(AdhanSound sound) => sound.id == 'default'
      ? tr('notif_channel')
      : '${tr('notif_channel')} · ${tr(sound.labelKey)}';

  /// Alert details for the Adhan sound [s]. One channel per sound: Android locks a
  /// channel's sound when it is created.
  NotificationDetails _details(AdhanSound s) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        s.id == 'default' ? _channelId : s.channelId,
        _channelName(s),
        channelDescription: tr('notif_channel_desc'),
        importance: Importance.max,
        priority: Priority.high,
        sound: RawResourceAndroidNotificationSound(s.raw),
        playSound: true,
        enableVibration: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
      ),
    );
  }

  /// Creates the channel for [sound] up front (idempotent), so its sound
  /// and alarm audio usage are fixed before the first alert fires.
  Future<void> _ensureAdhanChannel(AdhanSound sound) async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return;
    try {
      await android.createNotificationChannel(
        AndroidNotificationChannel(
          sound.id == 'default' ? _channelId : sound.channelId,
          _channelName(sound),
          description: tr('notif_channel_desc'),
          importance: Importance.max,
          playSound: true,
          sound: RawResourceAndroidNotificationSound(sound.raw),
          enableVibration: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
    } catch (e) {
      debugPrint('QUBA: channel ${sound.channelId} failed: $e');
    }
  }

  /// Cancel the prayer alerts (ids 1000..1065) without touching the
  /// 1-minute test alert, so a reschedule never eats a pending test.
  Future<void> _cancelPrayerAlerts() async {
    for (var day = 0; day < 7; day++) {
      for (var i = 0; i < 6; i++) {
        try {
          await _plugin.cancel(1000 + day * 10 + i);
        } catch (_) {}
      }
    }
  }

  /// Cancel everything and re-schedule the next 7 days from current settings.
  /// Never throws and never fails silently: every prayer is tried
  /// exact-first (when allowed) with an inexact retry, and the outcome
  /// is returned + stored in [lastResult].
  Future<ScheduleResult> scheduleAll(AppState state) async {
    if (!_initialized) await init();
    await _cancelPrayerAlerts();
    final canExact = await _canScheduleExact();
    final now = DateTime.now();
    final mainSound = AdhanSound.forPrayer(
      'Dhuhr',
      state.adhanVoice,
      state.fajrAdhanVoice,
    );
    final fajrSound = AdhanSound.forPrayer(
      'Fajr',
      state.adhanVoice,
      state.fajrAdhanVoice,
    );
    await _ensureAdhanChannel(mainSound);
    if (fajrSound.id != mainSound.id) await _ensureAdhanChannel(fajrSound);
    var scheduled = 0;
    var failed = 0;
    var exactUsed = false;
    // Native Adhan first: QUBA plays the Adhan itself (alarm stream),
    // which OEM builds cannot mute the way they mute a channel sound.
    final nativeItems = <AdhanAlarmItem>[];
    // Labels + theme for the native full-screen Adhan screen.
    await AdhanAlarmBridge.instance.setUi(_adhanUi(state));
    for (var day = 0; day < 7; day++) {
      final date = now.add(Duration(days: day));
      for (final e in PrayerService.dayList(date, state)) {
        if (state.prayerNotify[e.name] != true) continue;
        if (!e.time.isAfter(now)) continue;
        final s = e.name == 'Fajr' ? fajrSound : mainSound;
        nativeItems.add(
          AdhanAlarmItem(
            e.time,
            s.raw,
            trf('notif_title', {'prayer': trPrayer(e.name)}),
            trf('notif_body', {'prayer': trPrayer(e.name)}),
            prayer: trPrayer(e.name),
            time: PrayerService.formatTime(e.time),
          ),
        );
      }
    }
    final nativeCount = await AdhanAlarmBridge.instance.schedule(nativeItems);
    final useNative = nativeCount >= 0 && nativeCount == nativeItems.length;
    if (useNative) {
      scheduled = nativeCount;
      exactUsed = canExact;
    } else if (nativeCount > 0) {
      // Partly set: drop them so no prayer alerts twice.
      await AdhanAlarmBridge.instance.disable();
    }
    for (var day = 0; day < 7 && !useNative; day++) {
      final date = now.add(Duration(days: day));
      final entries = PrayerService.dayList(date, state);
      for (var i = 0; i < entries.length; i++) {
        final e = entries[i];
        if (state.prayerNotify[e.name] != true) continue;
        if (!e.time.isAfter(now)) continue;
        final id = 1000 + day * 10 + i;
        final when = tz.TZDateTime.from(e.time, tz.local);
        final title = trf('notif_title', {'prayer': trPrayer(e.name)});
        final body = trf('notif_body', {'prayer': trPrayer(e.name)});
        final details = _details(e.name == 'Fajr' ? fajrSound : mainSound);
        var done = false;
        // Alarm-clock mode first: Android and OEM battery savers
        // (ColorOS, MIUI) treat it like the Clock app's alarms and
        // do not delay or drop it. Then exact, then inexact.
        if (canExact) {
          try {
            await _plugin.zonedSchedule(
              id,
              title,
              body,
              when,
              details,
              androidScheduleMode: AndroidScheduleMode.alarmClock,
              payload: e.name,
            );
            done = true;
            exactUsed = true;
          } catch (_) {}
        }
        if (canExact && !done) {
          try {
            await _plugin.zonedSchedule(
              id,
              title,
              body,
              when,
              details,
              androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
              payload: e.name,
            );
            done = true;
            exactUsed = true;
          } catch (_) {
            // Exact scheduling can still fail on some devices even
            // when the check passed — fall through to the inexact
            // retry below instead of dropping this prayer.
          }
        }
        if (!done) {
          try {
            await _plugin.zonedSchedule(
              id,
              title,
              body,
              when,
              details,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              payload: e.name,
            );
            done = true;
          } catch (_) {
            failed++;
          }
        }
        if (done) scheduled++;
      }
    }
    // Azkar reminders ride along with every prayer reschedule so they
    // follow the (possibly adjusted) prayer times.
    await scheduleAzkar(state);
    // The daily reading reminders roll their 7-day window forward on
    // every reschedule too (app start, settings changes).
    await scheduleVerseOfDay(state);
    await scheduleGoalReminder(state);
    await scheduleFasting(state);
    // Prayer extras follow the same times: heads-up reminders, Friday
    // reminders and the auto-silent windows.
    await schedulePreReminders(state, canExact: canExact);
    await scheduleFriday(state);
    await scheduleAutoSilent(state);
    await scheduleCountdown(state);
    final result = ScheduleResult(
      scheduled: scheduled,
      failed: failed,
      exactAlarms: exactUsed,
    );
    lastResult = result;
    debugPrint(
      'QUBA: scheduled ${result.scheduled} prayer notifications '
      '(${result.failed} failed, exact=${result.exactAlarms})',
    );
    return result;
  }

  // ------------------------------------------------------------------
  // Azkar reminders (morning after Fajr, evening after Asr).
  // ------------------------------------------------------------------

  static const _azkarChannelId = 'azkar_reminders';

  /// Azkar alerts use ids 2000 + day * 2 + (0 morning | 1 evening) —
  /// clear of the prayer ids (1000..1065) and the test id (7).
  static int _azkarId(int day, bool morning) =>
      2000 + day * 2 + (morning ? 0 : 1);

  NotificationDetails _azkarDetails() {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _azkarChannelId,
        tr('azkar_channel'),
        channelDescription: tr('azkar_channel_desc'),
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
  }

  /// When a reminder should fire: [gapMinutes] after [start], but always
  /// inside the window [start, end): if the window is too short, use the
  /// middle of it.
  static DateTime azkarTime(DateTime start, DateTime end, int gapMinutes) {
    final candidate = start.add(Duration(minutes: gapMinutes));
    if (candidate.isBefore(end)) return candidate;
    return start.add(Duration(minutes: (end.difference(start).inMinutes ~/ 2)));
  }

  /// (Re)schedules the next 7 days of Azkar reminders from the current
  /// settings. Never throws. Inexact alarms are enough here (a reminder
  /// a few minutes late is fine), so no exact-alarm permission is needed.
  Future<void> scheduleAzkar(AppState state) async {
    try {
      if (!_initialized) await init();
      for (var day = 0; day < 7; day++) {
        for (final morning in const [true, false]) {
          try {
            await _plugin.cancel(_azkarId(day, morning));
          } catch (_) {}
        }
      }
      if (!state.azkarMorningNotify && !state.azkarEveningNotify) return;
      final now = DateTime.now();
      for (var day = 0; day < 7; day++) {
        final date = now.add(Duration(days: day));
        final list = PrayerService.dayList(date, state);
        DateTime timeOf(String name) =>
            list.firstWhere((e) => e.name == name).time;
        final fajr = timeOf('Fajr');
        final sunrise = timeOf('Sunrise');
        final asr = timeOf('Asr');
        final maghrib = timeOf('Maghrib');
        for (final morning in const [true, false]) {
          if (morning && !state.azkarMorningNotify) continue;
          if (!morning && !state.azkarEveningNotify) continue;
          final at = morning
              ? azkarTime(fajr, sunrise, 20)
              : azkarTime(asr, maghrib, 20);
          if (!at.isAfter(now)) continue;
          try {
            await _plugin.zonedSchedule(
              _azkarId(day, morning),
              tr(
                morning
                    ? 'azkar_morning_notif_title'
                    : 'azkar_evening_notif_title',
              ),
              tr(
                morning
                    ? 'azkar_morning_notif_body'
                    : 'azkar_evening_notif_body',
              ),
              tz.TZDateTime.from(at, tz.local),
              _azkarDetails(),
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              payload: morning ? 'azkar_morning' : 'azkar_evening',
            );
          } catch (_) {
            // One failed reminder must not stop the others.
          }
        }
      }
    } catch (e) {
      debugPrint('QUBA: azkar scheduling failed: $e');
    }
  }

  // ------------------------------------------------------------------
  // Verse of the day (morning) + reading-goal reminder (evening).
  // ------------------------------------------------------------------

  static const _votdChannelId = 'verse_of_day';
  static const _goalChannelId = 'reading_goal';

  /// Verse-of-the-day alerts use ids 3000..3006 and goal reminders
  /// 3100..3106: one per weekday slot (calendar day number mod 7), so
  /// today's id is always known and can be cancelled on its own — clear
  /// of the test id (7), prayers (1000..1065) and Azkar (2000..2013).
  static int votdId(DateTime date) => 3000 + VerseOfDay.dayNumber(date) % 7;
  static int goalId(DateTime date) => 3100 + VerseOfDay.dayNumber(date) % 7;

  NotificationDetails _quietDetails(
    String channelId,
    String channelName,
    String channelDesc,
    String body,
  ) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDesc,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        styleInformation: BigTextStyleInformation(body),
      ),
    );
  }

  /// The local time [minutes] after midnight on the day [day] days
  /// from [now].
  static DateTime _at(DateTime now, int day, int minutes) =>
      DateTime(now.year, now.month, now.day + day, minutes ~/ 60, minutes % 60);

  /// (Re)schedules the next 7 mornings of verse-of-the-day alerts.
  /// Each one carries that day's verse (translation in the user's
  /// chosen translation, or the Arabic when none is chosen). Never
  /// throws; inexact alarms are fine for a daily verse.
  Future<void> scheduleVerseOfDay(AppState state) async {
    try {
      if (!_initialized) await init();
      for (var i = 0; i < 7; i++) {
        try {
          await _plugin.cancel(3000 + i);
        } catch (_) {}
      }
      if (!state.votdNotify) return;
      final now = DateTime.now();
      for (var day = 0; day < 7; day++) {
        final at = _at(now, day, state.votdMinutes);
        if (!at.isAfter(now)) continue;
        final ref = VerseOfDay.forDate(at);
        final text =
            VerseOfDay.translation(ref, state) ?? VerseOfDay.arabic(ref);
        final body = '$text\n— ${VerseOfDay.reference(ref)}';
        try {
          await _plugin.zonedSchedule(
            votdId(at),
            tr('votd_title'),
            body,
            tz.TZDateTime.from(at, tz.local),
            _quietDetails(
              _votdChannelId,
              tr('votd_channel'),
              tr('votd_channel_desc'),
              body,
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: 'votd:${ref.$1}:${ref.$2}',
          );
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('QUBA: verse-of-day scheduling failed: $e');
    }
  }

  /// (Re)schedules the next 7 evenings of the gentle reading-goal
  /// reminder. Today's is skipped when the goal is already met; when
  /// the goal is reached later today, [cancelTodayGoalReminder] drops
  /// it. Never throws.
  Future<void> scheduleGoalReminder(AppState state) async {
    try {
      if (!_initialized) await init();
      for (var i = 0; i < 7; i++) {
        try {
          await _plugin.cancel(3100 + i);
        } catch (_) {}
      }
      if (!state.goalReminderOn) return;
      final now = DateTime.now();
      final body = trf('goal_notif_body', {'n': state.dailyGoalAyahs});
      for (var day = 0; day < 7; day++) {
        if (day == 0 && state.goalMetToday) continue;
        final at = _at(now, day, state.goalReminderMinutes);
        if (!at.isAfter(now)) continue;
        try {
          await _plugin.zonedSchedule(
            goalId(at),
            tr('goal_notif_title'),
            body,
            tz.TZDateTime.from(at, tz.local),
            _quietDetails(
              _goalChannelId,
              tr('goal_channel'),
              tr('goal_channel_desc'),
              body,
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: 'goal',
          );
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('QUBA: goal reminder scheduling failed: $e');
    }
  }

  /// Today's goal is met: drop today's evening reminder.
  Future<void> cancelTodayGoalReminder() async {
    try {
      if (!_initialized) return;
      await _plugin.cancel(goalId(DateTime.now()));
    } catch (_) {}
  }

  // ------------------------------------------------------------------
  // Fasting reminders: the evening before Monday and Thursday.
  // ------------------------------------------------------------------

  static const _fastChannelId = 'fasting_reminders';

  /// Fasting reminders use ids 4000 + day (day 0..13) — clear of the
  /// prayer (1000..1065), Azkar (2000..2013) and test (7) ids.
  static int fastingId(int day) => 4000 + day;
  static const fastingDays = 14;

  NotificationDetails _fastingDetails() {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _fastChannelId,
        tr('fast_channel'),
        channelDescription: tr('fast_channel_desc'),
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
  }

  /// True when fasting is not allowed on [date] (Eid al-Fitr, Eid
  /// al-Adha and the days of Tashreeq), by the app's Hijri date.
  static bool isForbiddenFastDay(DateTime date) {
    final h = HijriDate.fromDate(date);
    return (h.month == 10 && h.day == 1) ||
        (h.month == 12 && h.day >= 10 && h.day <= 13);
  }

  /// When the reminder for the evening of [date] fires: 20 minutes
  /// after Isha, but no later than 22:30 and never before Maghrib.
  static DateTime fastingReminderTime(DateTime maghrib, DateTime isha) {
    final day = DateTime(isha.year, isha.month, isha.day);
    var at = isha.add(const Duration(minutes: 20));
    final cap = day.add(const Duration(hours: 22, minutes: 30));
    if (at.isAfter(cap) || at.day != day.day) at = cap;
    if (!at.isAfter(maghrib)) at = maghrib.add(const Duration(minutes: 30));
    return at;
  }

  /// (Re)schedules the next 14 days of Monday/Thursday fasting
  /// reminders. Skipped when tomorrow is in Ramadan (already fasting)
  /// or a day fasting is not allowed. Never throws; inexact is enough.
  Future<void> scheduleFasting(AppState state) async {
    try {
      if (!_initialized) await init();
      for (var day = 0; day < fastingDays; day++) {
        try {
          await _plugin.cancel(fastingId(day));
        } catch (_) {}
      }
      if (!state.fastReminder) return;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      for (var day = 0; day < fastingDays; day++) {
        final date = today.add(Duration(days: day));
        final tomorrow = date.add(const Duration(days: 1));
        final wd = tomorrow.weekday;
        if (wd != DateTime.monday && wd != DateTime.thursday) continue;
        if (HijriDate.fromDate(tomorrow).month == 9) continue;
        if (isForbiddenFastDay(tomorrow)) continue;
        final list = PrayerService.dayList(date, state);
        final at = fastingReminderTime(list[4].time, list[5].time);
        if (!at.isAfter(now)) continue;
        final monday = wd == DateTime.monday;
        try {
          await _plugin.zonedSchedule(
            fastingId(day),
            tr(monday ? 'fast_notif_mon_title' : 'fast_notif_thu_title'),
            tr('fast_notif_body'),
            tz.TZDateTime.from(at, tz.local),
            _fastingDetails(),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: 'fasting',
          );
        } catch (_) {
          // One failed reminder must not stop the others.
        }
      }
    } catch (e) {
      debugPrint('QUBA: fasting scheduling failed: $e');
    }
  }

  // ------------------------------------------------------------------
  // Pre-prayer reminders (ids 5000..5065).
  // ------------------------------------------------------------------

  static const _preChannelId = 'prayer_pre_reminder_v1';

  NotificationDetails _preDetails() {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _preChannelId,
        tr('pre_reminder_channel'),
        channelDescription: tr('pre_reminder_channel_desc'),
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
      ),
    );
  }

  /// (Re)schedules a heads-up [AppState.preReminderMinutes] before each
  /// enabled prayer alert for the next 7 days. Never throws.
  Future<void> schedulePreReminders(
    AppState state, {
    required bool canExact,
  }) async {
    try {
      if (!_initialized) await init();
      for (var day = 0; day < 7; day++) {
        for (var i = 0; i < 6; i++) {
          try {
            await _plugin.cancel(PrayerExtras.preReminderId(day, i));
          } catch (_) {}
        }
      }
      final minutes = state.preReminderMinutes;
      if (minutes <= 0) return;
      final now = DateTime.now();
      for (var day = 0; day < 7; day++) {
        final entries = PrayerService.dayList(
          now.add(Duration(days: day)),
          state,
        );
        for (var i = 0; i < entries.length; i++) {
          final e = entries[i];
          if (state.prayerNotify[e.name] != true) continue;
          final at = PrayerExtras.preReminderTime(e.time, minutes);
          if (!at.isAfter(now)) continue;
          try {
            await _plugin.zonedSchedule(
              PrayerExtras.preReminderId(day, i),
              trf('pre_reminder_title', {'prayer': trPrayer(e.name)}),
              trf('pre_reminder_body', {
                'prayer': trPrayer(e.name),
                'minutes': minutes,
              }),
              tz.TZDateTime.from(at, tz.local),
              _preDetails(),
              androidScheduleMode: canExact
                  ? AndroidScheduleMode.exactAllowWhileIdle
                  : AndroidScheduleMode.inexactAllowWhileIdle,
              payload: 'pre_${e.name}',
            );
          } catch (_) {
            // One failed reminder must not stop the others.
          }
        }
      }
    } catch (e) {
      debugPrint('QUBA: pre-reminder scheduling failed: $e');
    }
  }

  // ------------------------------------------------------------------
  // Friday: Jumu'ah + Surah Al-Kahf (ids 5100..5110).
  // ------------------------------------------------------------------

  static const _fridayChannelId = 'friday_reminders_v1';

  NotificationDetails _fridayDetails() {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _fridayChannelId,
        tr('friday_channel'),
        channelDescription: tr('friday_channel_desc'),
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
      ),
    );
  }

  /// (Re)schedules the Jumu'ah and Al-Kahf reminders for the Fridays in
  /// the next two weeks. Never throws.
  Future<void> scheduleFriday(AppState state) async {
    try {
      if (!_initialized) await init();
      for (
        var id = PrayerExtras.fridayBase;
        id <= PrayerExtras.fridayLast;
        id++
      ) {
        try {
          await _plugin.cancel(id);
        } catch (_) {}
      }
      if (!state.jumuahReminder && !state.kahfReminder) return;
      final now = DateTime.now();
      var week = 0;
      for (var day = 0; day < PrayerExtras.fridayHorizonDays; day++) {
        final date = now.add(Duration(days: day));
        if (date.weekday != DateTime.friday) continue;
        final list = PrayerService.dayList(date, state);
        DateTime timeOf(String name) =>
            list.firstWhere((e) => e.name == name).time;
        final jobs = [
          if (state.jumuahReminder)
            (
              PrayerExtras.jumuahId(week),
              PrayerExtras.jumuahTime(timeOf('Dhuhr')),
              'jumuah_notif_title',
              'jumuah_notif_body',
              'jumuah',
            ),
          if (state.kahfReminder)
            (
              PrayerExtras.kahfId(week),
              PrayerExtras.kahfTime(timeOf('Sunrise')),
              'kahf_notif_title',
              'kahf_notif_body',
              'kahf',
            ),
        ];
        for (final j in jobs) {
          if (!j.$2.isAfter(now)) continue;
          try {
            await _plugin.zonedSchedule(
              j.$1,
              tr(j.$3),
              tr(j.$4),
              tz.TZDateTime.from(j.$2, tz.local),
              _fridayDetails(),
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              payload: j.$5,
            );
          } catch (_) {}
        }
        week++;
        if (week > 4) break;
      }
    } catch (e) {
      debugPrint('QUBA: Friday scheduling failed: $e');
    }
  }

  // ------------------------------------------------------------------
  // Auto-silent during prayer (native AlarmManager, see SilentMode.kt).
  // ------------------------------------------------------------------

  /// Hands the next 7 days of silent windows to the platform, or turns
  /// the feature off there (restoring the ringer if a window is
  /// active). Never throws.
  Future<void> scheduleAutoSilent(AppState state) async {
    try {
      if (!state.autoSilent) {
        await SilentModeBridge.instance.disable();
        return;
      }
      final now = DateTime.now();
      final days = [
        for (var day = 0; day < 7; day++)
          PrayerService.dayList(now.add(Duration(days: day)), state),
      ];
      await SilentModeBridge.instance.schedule(
        PrayerExtras.silentWindows(days, now, state.autoSilentMinutes),
        state.autoSilentMode,
      );
    } catch (e) {
      debugPrint('QUBA: auto-silent scheduling failed: $e');
    }
  }

  /// Labels and theme the native Adhan screen (AdhanActivity) shows.
  static Map<String, String> _adhanUi(AppState state) => {
    'stop': tr('adhan_stop'),
    'snooze': tr('adhan_snooze'),
    'snoozed': tr('adhan_snoozed'),
    'heading': tr('adhan_screen_heading'),
    'theme': state.themeMode.name,
  };

  // ------------------------------------------------------------------
  // Live next-prayer countdown notification (native, PrayerCountdown.kt).
  // ------------------------------------------------------------------

  /// The prayers the countdown counts down to, in order, from [now]:
  /// the five daily prayers (not Sunrise) of [days] still ahead.
  static List<PrayerEntry> countdownEntries(
    List<List<PrayerEntry>> days,
    DateTime now,
  ) => [
    for (final day in days)
      for (final e in day)
        if (e.name != 'Sunrise' && e.time.isAfter(now)) e,
  ];

  /// Shows (or removes) the ongoing "Next: Asr 3:42 PM" notification
  /// with a live countdown. It rolls to the next prayer natively, so the
  /// next 7 days are handed over. Never throws.
  Future<void> scheduleCountdown(AppState state) async {
    try {
      if (!state.prayerCountdownNotif) {
        await AdhanAlarmBridge.instance.countdownDisable();
        return;
      }
      final now = DateTime.now();
      final days = [
        for (var day = 0; day < 7; day++)
          PrayerService.dayList(now.add(Duration(days: day)), state),
      ];
      final items = [
        for (final e in countdownEntries(days, now))
          CountdownItem(
            e.time,
            trf('countdown_notif_title', {
              'prayer': trPrayer(e.name),
              'time': PrayerService.formatTime(e.time),
            }),
            tr('countdown_notif_body'),
          ),
      ];
      await AdhanAlarmBridge.instance.countdown(
        items,
        channelName: tr('countdown_channel'),
        channelDesc: tr('countdown_channel_desc'),
      );
    } catch (e) {
      debugPrint('QUBA: countdown scheduling failed: $e');
    }
  }

  /// Schedules a one-off test notification 1 minute from now so the
  /// user can verify alerts work without waiting for prayer time.
  /// Returns false when it could not be scheduled.
  Future<bool> sendTestNotification() async {
    if (!_initialized) await init();
    try {
      final canExact = await _canScheduleExact();
      // The test plays the Adhan chosen for the other prayers.
      final sound = AdhanSound.forPrayer('Dhuhr', appState.adhanVoice, 'same');
      await AdhanAlarmBridge.instance.setUi(_adhanUi(appState));
      final at = DateTime.now().add(const Duration(minutes: 1));
      final nativeOk = await AdhanAlarmBridge.instance.test(
        AdhanAlarmItem(
          at,
          sound.raw,
          tr('notif_test_title'),
          tr('notif_test_body'),
          prayer: tr('adhan_screen_test'),
          time: PrayerService.formatTime(at),
        ),
      );
      if (nativeOk) return true;
      await _ensureAdhanChannel(sound);
      await _plugin.zonedSchedule(
        testNotificationId,
        tr('notif_test_title'),
        tr('notif_test_body'),
        tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1)),
        _details(sound),
        androidScheduleMode: canExact
            ? AndroidScheduleMode.alarmClock
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'test',
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
