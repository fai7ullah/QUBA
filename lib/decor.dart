import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'i18n.dart';
import 'theme.dart';

/// Brand art for QUBA, drawn with code: the header (arch logo mark +
/// wordmark) and the prayer medallions.
///
/// Round 4 (2026-11-21): the mosque skyline, crescent moon, birds,
/// olive branch and bottom green waves were REMOVED at the owner's
/// request — the background is plain now. Only the logo mark and the
/// functional prayer medallions remain.

const Color _gold = Color(0xFFC9A45C);

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------

/// "QUBA — Your Islamic Companion" Golden Arch header: integrated
/// golden mosque arch artwork across the top, gold QUBA wordmark on
/// the calm dark side, and small round actions at the top end.
class QubaHeader extends StatelessWidget {
  const QubaHeader({super.key, required this.onSettings});
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return SizedBox(
      key: const ValueKey('quba-golden-arch-header'),
      height: 238,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/golden_arch_header.webp',
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  const Color(0xFF04120D).withValues(alpha: 0.88),
                  const Color(0xFF04120D).withValues(alpha: 0.55),
                  Colors.transparent,
                ],
                stops: const [0, 0.45, 0.78],
              ),
            ),
          ),
          Positioned(
            left: 22,
            right: 22,
            top: 34,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'QUBA',
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 48,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                            color: Color(0xFFE3C27A),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          tr('tagline'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _HeaderAction(
                  icon: Icons.settings_rounded,
                  onTap: onSettings,
                  palette: p,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.icon,
    required this.onTap,
    required this.palette,
  });
  final IconData icon;
  final VoidCallback onTap;
  final QubaPalette palette;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Ink(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF07140F).withValues(alpha: 0.55),
            border: Border.all(color: palette.gold, width: 1.2),
          ),
          child: Icon(icon, size: 22, color: const Color(0xFFE3C27A)),
        ),
      ),
    );
  }
}

/// True when the interface language is English.
bool get appLangIsEnglish => appState.lang == 'en';

// ---------------------------------------------------------------------------
// Painters
// ---------------------------------------------------------------------------

/// Pointed-arch logo mark: green arch outline, dome, door and gold base.
class ArchLogoPainter extends CustomPainter {
  const ArchLogoPainter({required this.outline, required this.dome});
  final Color outline;
  final Color dome;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Solid emerald dome silhouette with crescent and arched doorway,
    // as in the reference logo tile.
    final silhouette = Path()
      ..moveTo(w * 0.14, h * 0.92)
      ..lineTo(w * 0.14, h * 0.66)
      ..cubicTo(w * 0.14, h * 0.44, w * 0.34, h * 0.40, w * 0.5, h * 0.16)
      ..cubicTo(w * 0.66, h * 0.40, w * 0.86, h * 0.44, w * 0.86, h * 0.66)
      ..lineTo(w * 0.86, h * 0.92)
      ..close();
    canvas.drawPath(silhouette, Paint()..color = dome);
    // Crescent finial above the dome.
    final crescentR = w * 0.09;
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(
        Rect.fromCircle(center: Offset(w * 0.5, h * 0.10), radius: crescentR),
      ),
      Path()..addOval(
        Rect.fromCircle(
          center: Offset(
            w * 0.5 + crescentR * 0.45,
            h * 0.10 - crescentR * 0.25,
          ),
          radius: crescentR * 0.82,
        ),
      ),
    );
    canvas.drawPath(crescent, Paint()..color = outline);
    // Arched doorway cut into the silhouette.
    final door = Path()
      ..moveTo(w * 0.41, h * 0.92)
      ..lineTo(w * 0.41, h * 0.74)
      ..quadraticBezierTo(w * 0.41, h * 0.64, w * 0.5, h * 0.64)
      ..quadraticBezierTo(w * 0.59, h * 0.64, w * 0.59, h * 0.74)
      ..lineTo(w * 0.59, h * 0.92)
      ..close();
    canvas.drawPath(door, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant ArchLogoPainter old) =>
      old.outline != outline || old.dome != dome;
}

/// Scalloped (8-lobed) medallion badge: cream rim, emerald face.
class MedallionPainter extends CustomPainter {
  const MedallionPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;

    Path scallop(double radius) {
      final path = Path();
      const n = 128;
      for (var i = 0; i <= n; i++) {
        final a = 2 * math.pi * i / n;
        final rr = radius * (0.94 + 0.06 * math.cos(8 * a));
        final pt = Offset(c.dx + rr * math.cos(a), c.dy + rr * math.sin(a));
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      return path..close();
    }

    // Shadow.
    canvas.drawPath(
      scallop(r).shift(const Offset(0, 1.2)),
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    // Rim.
    canvas.drawPath(
      scallop(r),
      Paint()..color = dark ? const Color(0xFFCFC3A3) : const Color(0xFFF1E8D2),
    );
    canvas.drawPath(
      scallop(r),
      Paint()
        ..color = _gold.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    // Face.
    final face = scallop(r * 0.86);
    canvas.drawPath(
      face,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF0F7054), Color(0xFF064735)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      face,
      Paint()
        ..color = _gold.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant MedallionPainter old) => old.dark != dark;
}

/// Gold glyph for a prayer medallion: 'fajr' (sun on the horizon) or 'ring'
/// (the gold sun-ring used for Sunrise, Asr, Maghrib and Isha).
class PrayerGlyphPainter extends CustomPainter {
  const PrayerGlyphPainter({required this.kind, required this.color});
  final String kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final c = size.center(Offset.zero);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.075
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;

    if (kind == 'fajr') {
      final center = Offset(c.dx, c.dy + w * 0.14);
      final r = w * 0.24;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        math.pi,
        math.pi,
        true,
        fill,
      );
      canvas.drawLine(
        Offset(c.dx - w * 0.40, center.dy),
        Offset(c.dx + w * 0.40, center.dy),
        stroke,
      );
      for (var i = 0; i < 5; i++) {
        final a = math.pi + i * math.pi / 4;
        canvas.drawLine(
          Offset(
            center.dx + math.cos(a) * r * 1.35,
            center.dy + math.sin(a) * r * 1.35,
          ),
          Offset(
            center.dx + math.cos(a) * r * 1.8,
            center.dy + math.sin(a) * r * 1.8,
          ),
          stroke,
        );
      }
      return;
    }

    // Ring with a little rising sun inside.
    canvas.drawCircle(c, w * 0.38, stroke);
    final inner = Offset(c.dx, c.dy + w * 0.08);
    canvas.drawArc(
      Rect.fromCircle(center: inner, radius: w * 0.17),
      math.pi,
      math.pi,
      true,
      fill,
    );
    canvas.drawLine(
      Offset(c.dx - w * 0.2, inner.dy),
      Offset(c.dx + w * 0.2, inner.dy),
      stroke..strokeWidth = w * 0.06,
    );
    canvas.drawLine(
      Offset(c.dx, c.dy - w * 0.26),
      Offset(c.dx, c.dy - w * 0.17),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant PrayerGlyphPainter old) =>
      old.kind != kind || old.color != color;
}
