import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Tamper self-check (security hardening, 2026-12-22).
///
/// The official QUBA builds are signed with one stable certificate.
/// If this install's signing certificate differs, the APK was
/// modified and re-signed by someone else and the user is warned.
/// (When the proper release key replaces the stable test key at
/// Play launch, update [expectedSignerSha256] in the same build.)
class SecurityCheck {
  static const _channel = MethodChannel('quba/security');

  /// SHA-256 of the stable QUBA signing certificate (build-40 signer).
  static const expectedSignerSha256 =
      '90135b5875afd0cc162ad0ddc161bf72a4d0071926eed3a17a4af3eb0908a40e';

  /// True when the signature matches (or cannot be read — never block
  /// a genuine user on a platform error). False only on a definite
  /// mismatch.
  static Future<bool> signatureMatches() async {
    if (kIsWeb) return true;
    try {
      final actual =
          await _channel.invokeMethod<String>('signingCertSha256');
      if (actual == null || actual.isEmpty) return true;
      return actual.toLowerCase() == expectedSignerSha256;
    } catch (_) {
      return true;
    }
  }
}
