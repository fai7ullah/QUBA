import 'package:flutter/foundation.dart';

/// Debug-only logging. In release builds this is a no-op, so no
/// internal error details leak to logcat (security hardening
/// 2026-12-22).
void qubaLog(String message) {
  if (kDebugMode) debugPrint(message);
}
