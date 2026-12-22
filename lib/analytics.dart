import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'app_state.dart';
import 'quba_log.dart';

/// Anonymous usage analytics + crash reporting (2026-12-22).
///
/// PRIVACY CONTRACT (owner-approved):
/// - Aggregate, anonymous events ONLY: app open, screen names,
///   selected UI language, app version, platform. No names, no
///   accounts, no location, no device identifiers, and NEVER what a
///   person reads, prays, bookmarks or notes.
/// - The user can opt out in Settings (appState.analyticsOptOut).
/// - Offline-first: events queue on-device (capped) and send later;
///   the app never waits on analytics.
///
/// ACTIVATION: events are only sent when a collection endpoint is
/// configured at build time:
///   flutter build apk --release \
///     --dart-define=QUBA_ANALYTICS_ENDPOINT=https://…/collect
/// Until the owner creates the Firebase project (or another
/// endpoint) and a build carries that define, events stay queued
/// locally and nothing leaves the phone. Crash reports follow the
/// same path (error type + stack, no personal data).
class Analytics {
  Analytics._();
  static final Analytics instance = Analytics._();

  static const String _endpoint =
      String.fromEnvironment('QUBA_ANALYTICS_ENDPOINT');

  /// True when this build can actually deliver events.
  static bool get configured => _endpoint.isNotEmpty;

  static const _queueKey = 'analytics_queue_v1';
  static const _maxQueue = 200;
  bool _sending = false;

  bool get _enabled => !appState.analyticsOptOut;

  /// Record one anonymous event. [name] is a fixed vocabulary
  /// (app_open, screen_view, download_started, live_haramain_open);
  /// [params] must never contain personal data.
  Future<void> log(String name, [Map<String, Object?> params = const {}]) async {
    if (!_enabled) return;
    final event = <String, Object?>{
      'event': name,
      'lang': appState.lang,
      'platform': defaultTargetPlatform.name,
      'ts': DateTime.now().toUtc().toIso8601String(),
      ...params,
    };
    await _enqueue(event);
    unawaited(_flush());
  }

  Future<void> logScreen(String screen) =>
      log('screen_view', {'screen': screen});

  /// Crash/error report: exception type + truncated stack only.
  Future<void> logError(Object error, StackTrace? stack) async {
    if (!_enabled) return;
    await _enqueue({
      'event': 'crash',
      'error_type': error.runtimeType.toString(),
      'stack': (stack?.toString() ?? '').split('\n').take(12).join('\n'),
      'lang': appState.lang,
      'platform': defaultTargetPlatform.name,
      'ts': DateTime.now().toUtc().toIso8601String(),
    });
    unawaited(_flush());
  }

  Future<void> _enqueue(Map<String, Object?> event) async {
    try {
      final p = await SharedPreferences.getInstance();
      final queue = p.getStringList(_queueKey) ?? <String>[];
      queue.add(jsonEncode(event));
      while (queue.length > _maxQueue) {
        queue.removeAt(0);
      }
      await p.setStringList(_queueKey, queue);
    } catch (e) {
      qubaLog('QUBA analytics queue error: $e');
    }
  }

  Future<void> _flush() async {
    if (!configured || _sending || !_enabled) return;
    _sending = true;
    try {
      final p = await SharedPreferences.getInstance();
      final queue = p.getStringList(_queueKey) ?? <String>[];
      if (queue.isEmpty) return;
      final res = await http
          .post(
            Uri.parse(_endpoint),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'events': queue.map(jsonDecode).toList()}),
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        await p.remove(_queueKey);
      }
    } catch (e) {
      // Offline or endpoint down: keep the queue, try next event.
      qubaLog('QUBA analytics flush error: $e');
    } finally {
      _sending = false;
    }
  }

  /// Number of queued (unsent) events — shown in Settings so the
  /// owner/user can see analytics is honest about its state.
  Future<int> queuedCount() async {
    try {
      final p = await SharedPreferences.getInstance();
      return (p.getStringList(_queueKey) ?? const []).length;
    } catch (_) {
      return 0;
    }
  }

  /// Install the global error handlers. Errors still surface in
  /// debug; in release they are reported anonymously and the app
  /// keeps running where Flutter allows.
  void installErrorHandlers() {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      previous?.call(details);
      unawaited(logError(details.exception, details.stack));
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      unawaited(logError(error, stack));
      return true;
    };
  }
}

/// True on Android/iOS where [Platform] is available (kept tiny so
/// tests on the host never touch dart:io platform checks).
bool get analyticsPlatformSupported =>
    !kIsWeb && (Platform.isAndroid || Platform.isIOS);
