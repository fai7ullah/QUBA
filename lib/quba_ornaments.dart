import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// QUBA ornaments: the Islamic geometric (girih) lattice used, at very
/// low opacity, behind screen headers and empty areas; plus the gold-foil
/// pieces of the Quran reader (surah header frame and ayah-number
/// rosettes). Everything is drawn in code — no image assets.

// ---------------------------------------------------------------------------
// Gold foil
// ---------------------------------------------------------------------------

/// Gold-foil gradient stops: deep antique gold → bright leaf → warm
/// gold → pale highlight → antique gold, like light raking over gilding.
class QubaFoil {
  static const deep = Color(0xFF9A7532);
  static const warm = Color(0xFFC9A45C);
  static const leaf = Color(0xFFE9CF8F);
  static const pale = Color(0xFFF7E8BE);

  static LinearGradient gradient({
    Alignment begin = Alignment.topLeft,
    Alignment end = Alignment.bottomRight,
  }) => LinearGradient(
    begin: begin,
    end: end,
    colors: const [deep, leaf, warm, pale, warm, deep],
    stops: const [0.0, 0.22, 0.45, 0.58, 0.78, 1.0],
  );

  static Shader shader(Rect rect) => gradient().createShader(rect);
}

// ---------------------------------------------------------------------------
// Girih lattice
// ---------------------------------------------------------------------------

/// Star-and-cross girih lattice: an eight-point star at every node of a
/// square grid, the stars' axial points joined by short bars, so the
/// spaces between them read as the classic cross tiles. Stroke-only,
/// meant to be painted at very low opacity.
class GirihPatternPainter extends CustomPainter {
  GirihPatternPainter({
    required this.color,
    this.cell = 56,
    this.strokeWidth = 0.8,
  });

  final Color color;
  final double cell;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a == 0 || size.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final r = cell * 0.30; // star tip radius
    final inner = r * math.cos(math.pi / 4) / math.cos(math.pi / 8);
    final star = Path();
    for (var i = 0; i < 16; i++) {
      final a = -math.pi / 2 + i * math.pi / 8;
      final rr = i.isEven ? r : inner;
      final x = rr * math.cos(a);
      final y = rr * math.sin(a);
      i == 0 ? star.moveTo(x, y) : star.lineTo(x, y);
    }
    star.close();
    // Small diamond at each cell centre (the heart of the cross tile).
    final d = cell * 0.09;
    final diamond = Path()
      ..moveTo(0, -d)
      ..lineTo(d, 0)
      ..lineTo(0, d)
      ..lineTo(-d, 0)
      ..close();
    final path = Path();
    final cols = (size.width / cell).ceil() + 1;
    final rows = (size.height / cell).ceil() + 1;
    for (var i = 0; i <= cols; i++) {
      for (var j = 0; j <= rows; j++) {
        final o = Offset(i * cell, j * cell);
        path.addPath(star, o);
        // Bars from the star's right and bottom tips to the next star.
        path.moveTo(o.dx + r, o.dy);
        path.lineTo(o.dx + cell - r, o.dy);
        path.moveTo(o.dx, o.dy + r);
        path.lineTo(o.dx, o.dy + cell - r);
        path.addPath(diamond, o + Offset(cell / 2, cell / 2));
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant GirihPatternPainter old) =>
      old.color != color || old.cell != cell || old.strokeWidth != strokeWidth;
}

/// A soft, vignetted girih lattice behind [child] (a header, an empty
/// state, a card). The pattern fades out towards [fadeTo] so it never
/// competes with content. [opacity] is the lattice's peak gold alpha.
class QubaPatternBackdrop extends StatelessWidget {
  const QubaPatternBackdrop({
    super.key,
    required this.child,
    this.opacity,
    this.cell = 44,
    this.fadeFrom = AlignmentDirectional.topEnd,
    this.radius = 1.15,
    this.clip = true,
    this.bleed = EdgeInsets.zero,
  });

  final Widget child;

  /// Peak alpha of the gold lines (defaults: 0.16 light / 0.14 dark).
  final double? opacity;
  final double cell;

  /// Where the pattern is strongest; it fades radially from here.
  final AlignmentDirectional fadeFrom;
  final double radius;
  final bool clip;

  /// Lets the pattern extend past the child's box (e.g. under a page
  /// margin) — use with [clip] false.
  final EdgeInsets bleed;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final a = opacity ?? (p.dark ? 0.14 : 0.16);
    final center = fadeFrom.resolve(Directionality.of(context));
    return Stack(
      clipBehavior: clip ? Clip.hardEdge : Clip.none,
      children: [
        Positioned(
          left: -bleed.left,
          top: -bleed.top,
          right: -bleed.right,
          bottom: -bleed.bottom,
          child: IgnorePointer(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => RadialGradient(
                center: center,
                radius: radius,
                colors: const [Colors.white, Color(0x00FFFFFF)],
              ).createShader(rect),
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: GirihPatternPainter(
                    color: p.gold.withValues(alpha: a),
                    cell: cell,
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Reader: gold-foil surah header
// ---------------------------------------------------------------------------

/// Gold-foil surah header for the verse-by-verse reader: an ornate
/// double frame stroked with a foil gradient, corner rosettes, side
/// finials, a soft girih field, and a central cartouche holding the
/// surah's Arabic name (from the Quran data, in the Quran font).
class GoldSurahHeader extends StatelessWidget {
  const GoldSurahHeader({
    super.key,
    required this.arabicName,
    required this.arabicFontFamily,
    required this.title,
    this.subtitle,
  });

  /// The surah's Arabic name, exactly as stored in the Quran data.
  final String arabicName;
  final String arabicFontFamily;

  /// Latin/UI line under the frame (e.g. "2 · Al-Baqarah").
  final String title;

  /// Muted line (e.g. "The Cow · 286 verses · Medinan").
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final heading = QubaFonts.heading(context);
    final serif = heading == QubaFonts.serif;
    return Semantics(
      header: true,
      label: '$arabicName, $title',
      child: Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 14),
        child: Column(
          children: [
            SizedBox(
              key: const ValueKey('gold-surah-header'),
              height: 92,
              child: CustomPaint(
                painter: _SurahFramePainter(dark: p.dark),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 72),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ExcludeSemantics(
                        child: Text(
                          arabicName,
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.center,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            fontFamily: arabicFontFamily,
                            fontSize: 30,
                            height: 1.25,
                            color: p.dark
                                ? QubaFoil.leaf
                                : const Color(0xFF6B4F1D),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            ExcludeSemantics(
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: heading,
                  fontSize: serif ? 22 : 18,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: p.emeraldDeep,
                ),
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              ExcludeSemantics(
                child: Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: p.muted),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SurahFramePainter extends CustomPainter {
  _SurahFramePainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final foil = QubaFoil.shader(rect);
    Paint stroke(double w) => Paint()
      ..shader = foil
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    final fillFoil = Paint()
      ..shader = foil
      ..style = PaintingStyle.fill;

    // Panel: a warm parchment wash (light) / deep emerald (dark).
    final outer = RRect.fromRectAndRadius(
      rect.deflate(1.5),
      const Radius.circular(14),
    );
    canvas.drawRRect(
      outer,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF123A2C), Color(0xFF0A2219)]
              : const [Color(0xFFFFFBF1), Color(0xFFF6EBD3)],
        ).createShader(rect),
    );
    // Girih field inside the frame, very faint.
    canvas.save();
    canvas.clipRRect(outer);
    GirihPatternPainter(
      color: QubaFoil.warm.withValues(alpha: dark ? 0.12 : 0.14),
      cell: 30,
      strokeWidth: 0.7,
    ).paint(canvas, size);
    canvas.restore();

    // Double frame.
    canvas.drawRRect(outer, stroke(1.6));
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(6), const Radius.circular(10)),
      stroke(0.8),
    );

    // Corner rosettes.
    for (final c in [
      const Offset(12, 12),
      Offset(size.width - 12, 12),
      Offset(12, size.height - 12),
      Offset(size.width - 12, size.height - 12),
    ]) {
      _star(canvas, c, 5.2, fillFoil);
      canvas.drawCircle(
        c,
        1.5,
        Paint()..color = dark ? const Color(0xFF0E2B21) : Colors.white,
      );
    }

    // Central cartouche: pointed-oval ends, foil stroke, soft glow.
    final cy = size.height / 2;
    final cw = math.min(size.width * 0.66, size.width - 120);
    final x0 = (size.width - cw) / 2;
    final x1 = x0 + cw;
    final h = size.height * 0.64;
    final top = cy - h / 2;
    final bot = cy + h / 2;
    Path cartouche(double inset) {
      final tip = 18.0 - inset;
      return Path()
        ..moveTo(x0 + tip, top + inset)
        ..lineTo(x1 - tip, top + inset)
        ..cubicTo(
          x1 - inset * 0.2,
          top + inset,
          x1 + 6 - inset,
          cy - 4,
          x1 + 8 - inset,
          cy,
        )
        ..cubicTo(
          x1 + 6 - inset,
          cy + 4,
          x1 - inset * 0.2,
          bot - inset,
          x1 - tip,
          bot - inset,
        )
        ..lineTo(x0 + tip, bot - inset)
        ..cubicTo(
          x0 + inset * 0.2,
          bot - inset,
          x0 - 6 + inset,
          cy + 4,
          x0 - 8 + inset,
          cy,
        )
        ..cubicTo(
          x0 - 6 + inset,
          cy - 4,
          x0 + inset * 0.2,
          top + inset,
          x0 + tip,
          top + inset,
        )
        ..close();
    }

    canvas.drawPath(
      cartouche(0),
      Paint()..color = dark ? const Color(0xFF071E16) : const Color(0xFFFFFDF7),
    );
    canvas.drawPath(
      cartouche(0),
      Paint()
        ..shader = RadialGradient(
          colors: [
            QubaFoil.leaf.withValues(alpha: dark ? 0.16 : 0.22),
            QubaFoil.leaf.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTRB(x0, top, x1, bot)),
    );
    canvas.drawPath(cartouche(0), stroke(1.6));
    canvas.drawPath(cartouche(3.5), stroke(0.7));

    // Finials either side of the cartouche: a bar, a diamond and a
    // small eight-point star leading out to the frame.
    for (final dir in [-1.0, 1.0]) {
      final start = dir < 0 ? x0 - 10 : x1 + 10;
      final end = dir < 0 ? 22.0 : size.width - 22;
      final p = Path()
        ..moveTo(start, cy)
        ..lineTo(end, cy);
      canvas.drawPath(p, stroke(1.0));
      final mid = (start + end) / 2;
      _star(canvas, Offset(mid, cy), 6.5, fillFoil);
      canvas.drawCircle(
        Offset(mid, cy),
        2.0,
        Paint()..color = dark ? const Color(0xFF0E2B21) : Colors.white,
      );
      _diamond(canvas, Offset(start + dir * 2, cy), 3.2, fillFoil);
      _diamond(canvas, Offset(end, cy), 2.4, fillFoil);
    }

    // Static sheen across the top edge.
    canvas.save();
    canvas.clipRRect(outer);
    final sheen = Rect.fromLTWH(0, 0, size.width, size.height * 0.45);
    canvas.drawRect(
      sheen,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: dark ? 0.05 : 0.35),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(sheen),
    );
    canvas.restore();
  }

  void _star(Canvas canvas, Offset c, double r, Paint paint) {
    final inner = r * math.cos(math.pi / 4) / math.cos(math.pi / 8);
    final p = Path();
    for (var i = 0; i < 16; i++) {
      final a = -math.pi / 2 + i * math.pi / 8;
      final rr = i.isEven ? r : inner;
      final o = c + Offset(rr * math.cos(a), rr * math.sin(a));
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(p..close(), paint);
  }

  void _diamond(Canvas canvas, Offset c, double r, Paint paint) {
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + r, c.dy)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - r, c.dy)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _SurahFramePainter old) => old.dark != dark;
}

// ---------------------------------------------------------------------------
// Reader: gold ayah-number rosette
// ---------------------------------------------------------------------------

/// Gold ornamental ayah-number marker: an eight-point rosette stroked in
/// foil, an inner ring, four dots, and the verse number in the centre.
class AyahNumberRosette extends StatelessWidget {
  const AyahNumberRosette({super.key, required this.number, this.size = 36});

  final int number;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final label = '$number';
    final fs = size * (label.length >= 3 ? 0.28 : 0.34);
    return Semantics(
      label: '$number',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _AyahRosettePainter(dark: p.dark),
          child: Center(
            child: Text(
              label,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: fs,
                height: 1,
                fontWeight: FontWeight.w700,
                color: p.dark ? QubaFoil.leaf : const Color(0xFF7A5A22),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AyahRosettePainter extends CustomPainter {
  _AyahRosettePainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final c = rect.center;
    final r = size.shortestSide / 2 - 1;
    final foil = QubaFoil.shader(rect);
    final stroke = Paint()
      ..shader = foil
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, size.width * 0.04)
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final inner = r * math.cos(math.pi / 4) / math.cos(math.pi / 8);
    final star = Path();
    for (var i = 0; i < 16; i++) {
      final a = -math.pi / 2 + i * math.pi / 8;
      final rr = i.isEven ? r : inner;
      final o = c + Offset(rr * math.cos(a), rr * math.sin(a));
      i == 0 ? star.moveTo(o.dx, o.dy) : star.lineTo(o.dx, o.dy);
    }
    star.close();
    canvas.drawPath(
      star,
      Paint()
        ..shader = RadialGradient(
          colors: dark
              ? const [Color(0xFF1A4A39), Color(0xFF0E2B21)]
              : const [Color(0xFFFFFDF6), Color(0xFFF6E7C4)],
        ).createShader(rect),
    );
    canvas.drawPath(star, stroke);
    canvas.drawCircle(
      c,
      r * 0.62,
      Paint()
        ..shader = foil
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, size.width * 0.025),
    );
    final dot = Paint()..shader = foil;
    for (var k = 0; k < 4; k++) {
      final a = math.pi / 4 + k * math.pi / 2;
      canvas.drawCircle(
        c + Offset(r * 0.78 * math.cos(a), r * 0.78 * math.sin(a)),
        math.max(1.0, r * 0.07),
        dot,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AyahRosettePainter old) => old.dark != dark;
}
