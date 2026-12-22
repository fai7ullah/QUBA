import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'quba_log.dart';

/// Native helpers for the prayer extras (MainActivity.kt / SilentMode.kt).
/// Every call is best-effort: on a platform without the channel (tests,
/// iOS) it returns a safe default instead of throwing.

/// One Adhan voice: its raw sound (res/raw/[raw]) and its notification
/// channel. Android locks a channel's sound when the channel is first
/// created, so every sound needs its own channel id.
class AdhanSound {
  const AdhanSound(this.id, this.raw, this.channelId);

  /// 'default', 'makkah', 'madinah', 'fajr' or 'chime'.
  final String id;

  /// Raw resource name; MUST be listed in res/raw/keep.xml.
  final String raw;
  final String channelId;

  /// i18n key of the voice's label.
  String get labelKey => 'adhan_voice_$id';

  /// 'default' keeps the existing channel so current installs are
  /// untouched (prayer_athan_v4, the original athan_adhan sound).
  static const all = {
    'default': AdhanSound('default', 'athan_adhan', 'prayer_athan_v4'),
    'makkah': AdhanSound('makkah', 'athan_makkah', 'prayer_athan_makkah_v1'),
    'madinah': AdhanSound(
      'madinah',
      'athan_madinah',
      'prayer_athan_madinah_v1',
    ),
    'fajr': AdhanSound('fajr', 'athan_fajr', 'prayer_athan_fajr_v1'),
    'chime': AdhanSound('chime', 'athan_chime', 'prayer_athan_chime_v1'),
  };

  static AdhanSound byId(String id) => all[id] ?? all['default']!;

  /// The sound for [prayer] given the two voice settings. Fajr uses
  /// [fajrVoice] unless it is 'same'.
  static AdhanSound forPrayer(String prayer, String voice, String fajrVoice) {
    if (prayer == 'Fajr' && fajrVoice != 'same') return byId(fajrVoice);
    if (voice == 'fajr') return byId('default');
    return byId(voice);
  }
}

/// Plays a short preview of an Adhan voice with the platform's own
/// MediaPlayer (the just_audio player stays free for the Quran).
class AdhanPreview {
  AdhanPreview._() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onComplete') playing.value = null;
    });
  }
  static final AdhanPreview instance = AdhanPreview._();

  static const _channel = MethodChannel('quba/adhan_preview');

  /// Voice id currently previewing, or null.
  final ValueNotifier<String?> playing = ValueNotifier<String?>(null);

  Future<bool> play(AdhanSound sound) async {
    try {
      final ok =
          await _channel.invokeMethod<bool>('play', {'name': sound.raw}) ??
          false;
      playing.value = ok ? sound.id : null;
      return ok;
    } catch (_) {
      playing.value = null;
      return false;
    }
  }

  Future<void> stop() async {
    playing.value = null;
    try {
      await _channel.invokeMethod('stop');
    } catch (_) {}
  }
}

/// Native Adhan alarms: QUBA plays the Adhan itself on the alarm stream
/// at prayer time (AdhanAlarm.kt), because some phones (OPPO/ColorOS)
/// show the notification but drop its channel sound.
class AdhanAlarmBridge {
  AdhanAlarmBridge._();
  static final AdhanAlarmBridge instance = AdhanAlarmBridge._();

  static const _channel = MethodChannel('quba/adhan_alarm');

  /// Replaces every native Adhan alarm. Returns how many were set, or -1
  /// when the native side is unavailable (then use notifications).
  Future<int> schedule(List<AdhanAlarmItem> items) async {
    try {
      return await _channel.invokeMethod<int>('schedule', {
            'items': [for (final i in items) i.toMap()],
          }) ??
          -1;
    } catch (e) {
      qubaLog('QUBA: native adhan schedule failed: $e');
      return -1;
    }
  }

  Future<bool> test(AdhanAlarmItem item) async {
    try {
      return await _channel.invokeMethod<bool>('test', item.toMap()) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> disable() async {
    try {
      await _channel.invokeMethod('disable');
    } catch (_) {}
  }

  /// Localised labels + the app theme for the native full-screen Adhan
  /// screen and the notification's Stop / Snooze buttons (AdhanActivity).
  /// Keys: stop, snooze, snoozed, heading, theme ('light'|'dark'|'system').
  Future<void> setUi(Map<String, String> ui) async {
    try {
      await _channel.invokeMethod('setUi', {'ui': ui});
    } catch (_) {}
  }

  /// Shows the live next-prayer countdown notification for [items] (it
  /// rolls to the next item natively at each prayer time). Returns how
  /// many items were kept, or -1 when the native side is unavailable.
  Future<int> countdown(
    List<CountdownItem> items, {
    required String channelName,
    required String channelDesc,
  }) async {
    try {
      return await _channel.invokeMethod<int>('countdown', {
            'items': [for (final i in items) i.toMap()],
            'channelName': channelName,
            'channelDesc': channelDesc,
          }) ??
          -1;
    } catch (e) {
      qubaLog('QUBA: countdown notification failed: $e');
      return -1;
    }
  }

  /// Removes the countdown notification and its roll alarm.
  Future<void> countdownDisable() async {
    try {
      await _channel.invokeMethod('countdownDisable');
    } catch (_) {}
  }
}

class AdhanAlarmItem {
  const AdhanAlarmItem(
    this.at,
    this.raw,
    this.title,
    this.body, {
    this.prayer = '',
    this.time = '',
  });
  final DateTime at;
  final String raw;
  final String title;
  final String body;

  /// Localised prayer name and time for the full-screen Adhan screen.
  final String prayer;
  final String time;

  Map<String, Object> toMap() => {
    'at': at.millisecondsSinceEpoch,
    'raw': raw,
    'title': title,
    'body': body,
    'prayer': prayer,
    'time': time,
  };
}

/// One entry of the next-prayer countdown notification: shown from the
/// previous prayer until [at], with ready-made (localised) texts.
class CountdownItem {
  const CountdownItem(this.at, this.title, this.body);
  final DateTime at;
  final String title;
  final String body;

  Map<String, Object> toMap() => {
    'at': at.millisecondsSinceEpoch,
    'title': title,
    'body': body,
  };
}

/// Auto-silent during prayer (Android ringer mode, needs Do Not Disturb
/// access).
class SilentModeBridge {
  SilentModeBridge._();
  static final SilentModeBridge instance = SilentModeBridge._();

  static const _channel = MethodChannel('quba/silent');

  /// Whether QUBA may change the ringer mode (Do Not Disturb access).
  Future<bool> hasAccess() async {
    try {
      return await _channel.invokeMethod<bool>('hasAccess') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the system "Do Not Disturb access" page.
  Future<bool> openAccessSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openAccessSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Replaces every silent window with [windows] (start, end).
  Future<void> schedule(List<(DateTime, DateTime)> windows, String mode) async {
    try {
      await _channel.invokeMethod('schedule', {
        'windows': [
          for (final w in windows)
            [w.$1.millisecondsSinceEpoch, w.$2.millisecondsSinceEpoch],
        ],
        'mode': mode,
      });
    } catch (e) {
      qubaLog('QUBA: silent schedule failed: $e');
    }
  }

  /// Cancels every window and restores the ringer if a window is active.
  Future<void> disable() async {
    try {
      await _channel.invokeMethod('disable');
    } catch (_) {}
  }
}
