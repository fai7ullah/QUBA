import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// QUBA's own thin-line icon set.
///
/// Every glyph is drawn on a 24×24 grid with round caps and joins and a
/// single hairline stroke (1.6–2 logical px, whatever the icon size), so
/// navigation, Home tiles and the Extras list all read as one family.
/// Gold by default; pass [QubaIcon.color] for muted / active states.
///
/// Material icons stay in use for small utility actions (back, close,
/// share, chevrons) where a universal glyph is clearer.
enum QubaGlyph {
  home,
  quran,
  hadith,
  extras,
  settings,
  prayer,
  qibla,
  duas,
  tasbih,
  names,
  calendar,
  zakat,
  fasting,
  mosques,
  khatma,
  azkar,
  progress,
  qaza,
  tafsir,
  testMode,
  hifz,
  ramadan,
  widget,
  search,
  moon,
  live,
}

/// Paints one [QubaGlyph] at [size] in [color].
///
/// [weight] scales the stroke slightly (1.0 = regular, ~1.2 for an
/// active navigation tab); the stroke always stays within 1.4–2.2 px.
class QubaIcon extends StatelessWidget {
  const QubaIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.color,
    this.weight = 1.0,
    this.semanticLabel,
  });

  final QubaGlyph glyph;
  final double size;
  final Color? color;
  final double weight;
  final String? semanticLabel;

  /// Default gold: the brand gold in dark mode, a deeper antique gold in
  /// light mode so thin lines keep their contrast on ivory.
  static Color defaultColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? QubaColors.gold
      : const Color(0xFFA9833A);

  @override
  Widget build(BuildContext context) {
    final c = color ?? defaultColor(context);
    final icon = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: QubaIconPainter(glyph: glyph, color: c, weight: weight),
      ),
    );
    if (semanticLabel == null) return ExcludeSemantics(child: icon);
    return Semantics(label: semanticLabel, child: icon);
  }
}

class QubaIconPainter extends CustomPainter {
  QubaIconPainter({required this.glyph, required this.color, this.weight = 1});

  final QubaGlyph glyph;
  final Color color;
  final double weight;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    if (side <= 0) return;
    final scale = side / 24;
    // Hairline in screen pixels: 1.6 at 24px, never thinner than 1.4 or
    // heavier than 2.2 (active tabs use weight ~1.2).
    final px = ((side / 24) * 1.6 * weight).clamp(1.4, 2.2).toDouble();
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(scale);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = px / scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    _QubaGlyphs(canvas, stroke, fill).draw(glyph);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant QubaIconPainter old) =>
      old.glyph != glyph || old.color != color || old.weight != weight;
}

/// The drawings, in 24-unit grid coordinates.
class _QubaGlyphs {
  _QubaGlyphs(this.c, this.s, this.f);
  final Canvas c;
  final Paint s;
  final Paint f;

  void draw(QubaGlyph g) {
    switch (g) {
      case QubaGlyph.home:
        _home();
      case QubaGlyph.quran:
        _quran();
      case QubaGlyph.hadith:
        _hadith();
      case QubaGlyph.extras:
        _extras();
      case QubaGlyph.settings:
        _settings();
      case QubaGlyph.prayer:
        _prayer();
      case QubaGlyph.qibla:
        _qibla();
      case QubaGlyph.duas:
        _duas();
      case QubaGlyph.tasbih:
        _tasbih();
      case QubaGlyph.names:
        _names();
      case QubaGlyph.calendar:
        _calendar();
      case QubaGlyph.zakat:
        _zakat();
      case QubaGlyph.fasting:
        _fasting();
      case QubaGlyph.mosques:
        _mosques();
      case QubaGlyph.khatma:
        _khatma();
      case QubaGlyph.azkar:
        _azkar();
      case QubaGlyph.progress:
        _progress();
      case QubaGlyph.qaza:
        _qaza();
      case QubaGlyph.tafsir:
        _tafsir();
      case QubaGlyph.testMode:
        _testMode();
      case QubaGlyph.hifz:
        _hifz();
      case QubaGlyph.ramadan:
        _ramadan();
      case QubaGlyph.widget:
        _widget();
      case QubaGlyph.search:
        _search();
      case QubaGlyph.live:
        _live();
      case QubaGlyph.moon:
        _moon();
    }
  }

  // ---- shared motifs ------------------------------------------------------

  void _line(double x0, double y0, double x1, double y1) =>
      c.drawLine(Offset(x0, y0), Offset(x1, y1), s);

  void _dot(double x, double y, [double r = 0.9]) =>
      c.drawCircle(Offset(x, y), r, f);

  /// Outline of a crescent: a disc minus an offset disc.
  Path _crescentPath(double cx, double cy, double r, {double cut = 0.78}) {
    final outer = Path()
      ..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
    final inner = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(cx + r * 0.48, cy - r * 0.3),
          radius: r * cut,
        ),
      );
    return Path.combine(PathOperation.difference, outer, inner);
  }

  /// Eight-point star outline ({8/2}: two interlaced squares).
  Path _star8(double cx, double cy, double r, {double rot = 0}) {
    final p = Path();
    final inner = r * math.cos(math.pi / 4) / math.cos(math.pi / 8);
    for (var i = 0; i < 16; i++) {
      final a = rot - math.pi / 2 + i * math.pi / 8;
      final rr = i.isEven ? r : inner;
      final o = Offset(cx + rr * math.cos(a), cy + rr * math.sin(a));
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  /// Four-point sparkle.
  Path _sparkle(double cx, double cy, double r) {
    final k = r * 0.28;
    return Path()
      ..moveTo(cx, cy - r)
      ..quadraticBezierTo(cx + k, cy - k, cx + r, cy)
      ..quadraticBezierTo(cx + k, cy + k, cx, cy + r)
      ..quadraticBezierTo(cx - k, cy + k, cx - r, cy)
      ..quadraticBezierTo(cx - k, cy - k, cx, cy - r)
      ..close();
  }

  /// Pointed (ogee-topped) arch from [x0]..[x1], springing at [spring]
  /// and peaking at [peak], standing on [base].
  Path _arch(double x0, double x1, double base, double spring, double peak) {
    final mid = (x0 + x1) / 2;
    final w = x1 - x0;
    return Path()
      ..moveTo(x0, base)
      ..lineTo(x0, spring)
      ..cubicTo(
        x0,
        spring - w * 0.36,
        mid - w * 0.08,
        peak + w * 0.14,
        mid,
        peak,
      )
      ..cubicTo(
        mid + w * 0.08,
        peak + w * 0.14,
        x1,
        spring - w * 0.36,
        x1,
        spring,
      )
      ..lineTo(x1, base);
  }

  /// Open book: two gently curved pages meeting at a spine.
  void _openBook(double top, double bottom, {double half = 8.5}) {
    const cx = 12.0;
    final l = cx - half;
    final r = cx + half;
    final h = bottom - top;
    final left = Path()
      ..moveTo(cx, top + 1.2)
      ..cubicTo(
        cx - half * 0.35,
        top - 0.2,
        l + half * 0.25,
        top - 0.4,
        l,
        top + 0.4,
      )
      ..lineTo(l, bottom - 1.2)
      ..cubicTo(
        l + half * 0.3,
        bottom - 2.0,
        cx - half * 0.35,
        bottom - 1.6,
        cx,
        bottom,
      );
    final right = Path()
      ..moveTo(cx, top + 1.2)
      ..cubicTo(
        cx + half * 0.35,
        top - 0.2,
        r - half * 0.25,
        top - 0.4,
        r,
        top + 0.4,
      )
      ..lineTo(r, bottom - 1.2)
      ..cubicTo(
        r - half * 0.3,
        bottom - 2.0,
        cx + half * 0.35,
        bottom - 1.6,
        cx,
        bottom,
      );
    c.drawPath(left, s);
    c.drawPath(right, s);
    _line(cx, top + 1.2, cx, bottom);
    if (h > 9) {
      // Two faint text lines on each page.
      for (final y in [top + h * 0.38, top + h * 0.58]) {
        _line(l + 2.2, y, cx - 2.2, y - 0.3);
        _line(cx + 2.2, y - 0.3, r - 2.2, y);
      }
    }
  }

  // ---- glyphs -------------------------------------------------------------

  void _home() {
    // Roof, walls and a small pointed-arch door.
    c.drawPath(
      Path()
        ..moveTo(3.2, 11.2)
        ..lineTo(12, 3.8)
        ..lineTo(20.8, 11.2),
      s,
    );
    c.drawPath(
      Path()
        ..moveTo(5.6, 9.4)
        ..lineTo(5.6, 20.4)
        ..lineTo(18.4, 20.4)
        ..lineTo(18.4, 9.4),
      s,
    );
    c.drawPath(_arch(9.8, 14.2, 20.4, 16.4, 12.6), s);
  }

  void _quran() {
    // Open Mushaf resting on a rehal (folding stand).
    _openBook(4.4, 16.2);
    _line(6.2, 20.6, 15.4, 16.4);
    _line(17.8, 20.6, 8.6, 16.4);
    c.drawPath(_star8(12, 2.4, 1.2), f);
  }

  void _hadith() {
    // Bound book with a spine and a small star medallion on the cover.
    final r = RRect.fromLTRBR(5, 3.2, 19, 20.8, const Radius.circular(2));
    c.drawRRect(r, s);
    _line(8, 3.2, 8, 20.8);
    c.drawPath(_star8(13.5, 10, 3.2), s);
    _line(10.6, 16.4, 16.4, 16.4);
  }

  void _extras() {
    const rad = Radius.circular(2);
    c.drawRRect(RRect.fromLTRBR(3.6, 3.6, 10.4, 10.4, rad), s);
    c.drawRRect(RRect.fromLTRBR(13.6, 3.6, 20.4, 10.4, rad), s);
    c.drawRRect(RRect.fromLTRBR(3.6, 13.6, 10.4, 20.4, rad), s);
    c.drawPath(_star8(17, 17, 3.9), s);
  }

  void _settings() {
    // Eight-tooth gear with a hub.
    const cx = 12.0, cy = 12.0;
    const ro = 9.2, ri = 7.1;
    final p = Path();
    for (var k = 0; k < 8; k++) {
      final a = k * math.pi / 4;
      final pts = [
        (ri, a - 0.30),
        (ro, a - 0.17),
        (ro, a + 0.17),
        (ri, a + 0.30),
      ];
      for (var j = 0; j < pts.length; j++) {
        final o = Offset(
          cx + pts[j].$1 * math.cos(pts[j].$2),
          cy + pts[j].$1 * math.sin(pts[j].$2),
        );
        (k == 0 && j == 0) ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
    }
    p.close();
    c.drawPath(p, s);
    c.drawCircle(const Offset(cx, cy), 3.1, s);
  }

  void _prayer() {
    // Mihrab arch with a crescent hanging inside.
    c.drawPath(_arch(5.4, 18.6, 20.8, 10.6, 3.0), s);
    _line(3.4, 20.8, 20.6, 20.8);
    c.drawPath(_crescentPath(11.4, 14.4, 3.2), s);
  }

  void _qibla() {
    // Compass ring, tick marks and a slender needle.
    c.drawCircle(const Offset(12, 12), 9, s);
    for (var k = 0; k < 4; k++) {
      final a = k * math.pi / 2;
      _line(
        12 + 9 * math.cos(a),
        12 + 9 * math.sin(a),
        12 + 7.6 * math.cos(a),
        12 + 7.6 * math.sin(a),
      );
    }
    final needle = Path()
      ..moveTo(16.4, 7.6)
      ..lineTo(13.3, 13.3)
      ..lineTo(7.6, 16.4)
      ..lineTo(10.7, 10.7)
      ..close();
    c.drawPath(needle, s);
    _dot(12, 12, 0.95);
  }

  void _live() {
    // Kaaba block with a play triangle: live broadcast from Makkah.
    c.drawRRect(
      RRect.fromLTRBR(4.2, 6.2, 19.8, 19.4, const Radius.circular(1.6)),
      s,
    );
    _line(4.2, 10.2, 19.8, 10.2);
    final play = Path()
      ..moveTo(10.4, 12.6)
      ..lineTo(10.4, 17.2)
      ..lineTo(14.6, 14.9)
      ..close();
    c.drawPath(play, f);
  }

  void _duas() {
    // Two open palms raised in supplication (2026-12-22 fix): both
    // hands point UP in the same direction, fingers together at the
    // top, thumbs on the INNER sides facing each other — the classic
    // dua position. The right hand is the exact mirror of the left,
    // so the pair is perfectly symmetric in LTR and RTL alike.
    for (final mirror in [false, true]) {
      c.save();
      if (mirror) {
        c.translate(24, 0);
        c.scale(-1, 1);
      }
      c.translate(7.4, 20.6);
      c.rotate(-0.08);
      final hand = Path()
        ..moveTo(-2.6, 0)
        ..lineTo(-2.6, -10.5)
        ..cubicTo(-2.6, -13.8, 0.8, -14.6, 1.6, -12.2)
        ..lineTo(2.0, -8.5)
        // Thumb on the inner side, curving out toward the other hand.
        ..cubicTo(3.8, -9.8, 5.2, -8.6, 4.4, -6.8)
        ..cubicTo(3.8, -5.2, 2.6, -3.8, 2.2, -2.4)
        ..lineTo(2.2, 0);
      c.drawPath(hand, s);
      // Finger separations, both hands identical.
      _line(-0.9, -12.8, -0.9, -8.8);
      _line(0.7, -13.2, 0.7, -9.0);
      c.restore();
    }
  }

  void _tasbih() {
    // A loop of beads with a tassel.
    const cx = 12.0, cy = 9.6, r = 6.6;
    const n = 11;
    for (var i = 0; i < n; i++) {
      // Leave the bottom open where the tassel hangs.
      final a = math.pi / 2 + (i + 1) * (2 * math.pi) / (n + 1);
      c.drawCircle(Offset(cx + r * math.cos(a), cy + r * math.sin(a)), 1.15, s);
    }
    c.drawCircle(Offset(cx, cy + r), 1.4, s);
    _line(cx, cy + r + 1.4, cx, 19.4);
    c.drawPath(
      Path()
        ..moveTo(cx, 19.2)
        ..lineTo(10.2, 21.6)
        ..lineTo(13.8, 21.6)
        ..close(),
      s,
    );
  }

  void _names() {
    // Asma' al-Husna medallion: eight-point star around a ring.
    c.drawPath(_star8(12, 12, 9.4), s);
    c.drawCircle(const Offset(12, 12), 4.2, s);
    _dot(12, 12, 1.0);
  }

  void _calendar() {
    c.drawRRect(
      RRect.fromLTRBR(3.6, 5.4, 20.4, 20.6, const Radius.circular(2.6)),
      s,
    );
    _line(8, 3.4, 8, 7.4);
    _line(16, 3.4, 16, 7.4);
    _line(3.6, 9.8, 20.4, 9.8);
    c.drawPath(_crescentPath(11.6, 15.3, 3.0), s);
  }

  void _zakat() {
    // A neat stack of coins.
    const cx = 12.0, rx = 6.8, ry = 2.4;
    c.drawOval(
      Rect.fromCenter(
        center: const Offset(cx, 6.6),
        width: rx * 2,
        height: ry * 2,
      ),
      s,
    );
    _line(cx - rx, 6.6, cx - rx, 17.4);
    _line(cx + rx, 6.6, cx + rx, 17.4);
    for (final y in [10.2, 13.8, 17.4]) {
      c.drawArc(
        Rect.fromCenter(center: Offset(cx, y), width: rx * 2, height: ry * 2),
        0,
        math.pi,
        false,
        s,
      );
    }
  }

  void _fasting() {
    // Iftar: a crescent above a shallow bowl.
    c.drawPath(_crescentPath(12, 7.6, 3.8), s);
    c.drawPath(
      Path()
        ..moveTo(3.8, 14.2)
        ..lineTo(20.2, 14.2)
        ..cubicTo(20.2, 18.2, 16.6, 20.6, 12, 20.6)
        ..cubicTo(7.4, 20.6, 3.8, 18.2, 3.8, 14.2)
        ..close(),
      s,
    );
  }

  void _mosques() {
    // Dome with finial between two minarets.
    _line(2.6, 20.8, 21.4, 20.8);
    c.drawPath(
      Path()
        ..moveTo(7.4, 20.8)
        ..lineTo(7.4, 13.2)
        ..lineTo(16.6, 13.2)
        ..lineTo(16.6, 20.8),
      s,
    );
    c.drawPath(
      Path()
        ..moveTo(7.6, 13.2)
        ..cubicTo(7.6, 9.6, 10.0, 8.6, 12, 7.0)
        ..cubicTo(14.0, 8.6, 16.4, 9.6, 16.4, 13.2),
      s,
    );
    _line(12, 7.0, 12, 4.6);
    _dot(12, 3.9, 0.85);
    for (final x in [4.2, 19.8]) {
      c.drawPath(
        Path()
          ..moveTo(x - 1.1, 20.8)
          ..lineTo(x - 1.1, 9.0)
          ..lineTo(x, 6.6)
          ..lineTo(x + 1.1, 9.0)
          ..lineTo(x + 1.1, 20.8),
        s,
      );
    }
    c.drawPath(_arch(10.4, 13.6, 20.8, 17.4, 15.0), s);
  }

  void _khatma() {
    // Closed Mushaf with a ribbon bookmark and a completion star.
    c.drawPath(
      Path()
        ..moveTo(5.2, 18.8)
        ..lineTo(5.2, 5.4)
        ..cubicTo(5.2, 4.2, 6.0, 3.4, 7.2, 3.4)
        ..lineTo(18.8, 3.4)
        ..lineTo(18.8, 17.2)
        ..lineTo(7.2, 17.2)
        ..cubicTo(6.0, 17.2, 5.2, 18.0, 5.2, 18.8)
        ..cubicTo(5.2, 19.8, 6.0, 20.6, 7.2, 20.6)
        ..lineTo(18.8, 20.6),
      s,
    );
    c.drawPath(
      Path()
        ..moveTo(14, 3.4)
        ..lineTo(14, 9.4)
        ..lineTo(15.6, 8.0)
        ..lineTo(17.2, 9.4)
        ..lineTo(17.2, 3.4),
      s,
    );
    c.drawPath(_star8(10.2, 10.6, 2.6), s);
  }

  void _azkar() {
    // Sun on the horizon (morning & evening remembrance).
    _line(2.8, 16.6, 21.2, 16.6);
    _line(7.2, 20.2, 16.8, 20.2);
    c.drawArc(
      Rect.fromCircle(center: const Offset(12, 16.6), radius: 4.8),
      math.pi,
      math.pi,
      false,
      s,
    );
    for (final a in [180.0, 225.0, 270.0, 315.0, 360.0]) {
      final r = a * math.pi / 180;
      _line(
        12 + 7.0 * math.cos(r),
        16.6 + 7.0 * math.sin(r),
        12 + 8.8 * math.cos(r),
        16.6 + 8.8 * math.sin(r),
      );
    }
  }

  void _progress() {
    // Rising columns under a star.
    const rad = Radius.circular(1.2);
    c.drawRRect(RRect.fromLTRBR(4, 14, 8, 20.6, rad), s);
    c.drawRRect(RRect.fromLTRBR(10, 10.4, 14, 20.6, rad), s);
    c.drawRRect(RRect.fromLTRBR(16, 6.8, 20, 20.6, rad), s);
    c.drawPath(_sparkle(7, 6.2, 3.0), s);
  }

  void _qaza() {
    // Clock face with a returning arrow (make-up prayers).
    const cx = 12.0, cy = 12.4, r = 8.2;
    c.drawArc(
      Rect.fromCircle(center: const Offset(cx, cy), radius: r),
      -math.pi * 0.62,
      math.pi * 1.82,
      false,
      s,
    );
    final a = -math.pi * 0.62;
    final tip = Offset(cx + r * math.cos(a), cy + r * math.sin(a));
    c.drawPath(
      Path()
        ..moveTo(tip.dx - 3.0, tip.dy - 0.6)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(tip.dx - 0.4, tip.dy + 3.0),
      s,
    );
    c.drawPath(
      Path()
        ..moveTo(cx, 7.8)
        ..lineTo(cx, cy)
        ..lineTo(15.2, 14.2),
      s,
    );
  }

  void _tafsir() {
    // A page of commentary with a magnifier.
    c.drawPath(
      Path()
        ..moveTo(15, 3.4)
        ..lineTo(6.6, 3.4)
        ..cubicTo(5.5, 3.4, 4.8, 4.1, 4.8, 5.2)
        ..lineTo(4.8, 18.8)
        ..cubicTo(4.8, 19.9, 5.5, 20.6, 6.6, 20.6)
        ..lineTo(11, 20.6),
      s,
    );
    _line(15, 3.4, 19.2, 7.6);
    _line(19.2, 7.6, 19.2, 10.4);
    _line(8, 8, 14, 8);
    _line(8, 11.4, 12.4, 11.4);
    _line(8, 14.8, 10.6, 14.8);
    c.drawCircle(const Offset(16.2, 15.6), 3.0, s);
    _line(18.4, 17.8, 20.6, 20.0);
  }

  void _testMode() {
    // Checklist card.
    c.drawRRect(
      RRect.fromLTRBR(4.4, 3.4, 19.6, 20.6, const Radius.circular(2.4)),
      s,
    );
    c.drawPath(
      Path()
        ..moveTo(7.4, 8.6)
        ..lineTo(8.8, 10.0)
        ..lineTo(11.2, 7.4),
      s,
    );
    _line(13.2, 8.8, 16.6, 8.8);
    c.drawPath(
      Path()
        ..moveTo(7.4, 15.0)
        ..lineTo(8.8, 16.4)
        ..lineTo(11.2, 13.8),
      s,
    );
    _line(13.2, 15.2, 16.6, 15.2);
  }

  void _hifz() {
    // Open book with a light of remembrance above it.
    _openBook(10.4, 20.6, half: 8.8);
    c.drawPath(_sparkle(12, 5.0, 3.0), s);
    _dot(6.6, 5.6, 0.8);
    _dot(17.4, 5.6, 0.8);
  }

  void _ramadan() {
    // Fanous lantern.
    c.drawCircle(const Offset(12, 2.9), 1.0, s);
    c.drawPath(
      Path()
        ..moveTo(9.0, 6.8)
        ..lineTo(12, 4.0)
        ..lineTo(15.0, 6.8)
        ..close(),
      s,
    );
    c.drawPath(
      Path()
        ..moveTo(8.6, 6.8)
        ..lineTo(15.4, 6.8)
        ..lineTo(17.2, 10.0)
        ..lineTo(17.2, 16.0)
        ..lineTo(15.0, 19.4)
        ..lineTo(9.0, 19.4)
        ..lineTo(6.8, 16.0)
        ..lineTo(6.8, 10.0)
        ..close(),
      s,
    );
    c.drawPath(
      Path()
        ..moveTo(12, 10.0)
        ..cubicTo(13.6, 12.0, 13.6, 14.4, 12, 16.2)
        ..cubicTo(10.4, 14.4, 10.4, 12.0, 12, 10.0)
        ..close(),
      s,
    );
    _line(10, 21.4, 14, 21.4);
  }

  void _widget() {
    const rad = Radius.circular(2.2);
    c.drawRRect(RRect.fromLTRBR(3.6, 3.6, 10.6, 10.6, rad), s);
    c.drawRRect(RRect.fromLTRBR(13.4, 3.6, 20.4, 10.6, rad), s);
    c.drawRRect(RRect.fromLTRBR(3.6, 13.4, 20.4, 20.4, rad), s);
  }

  void _search() {
    c.drawCircle(const Offset(10.6, 10.6), 6.4, s);
    _line(15.4, 15.4, 20.4, 20.4);
  }

  void _moon() {
    c.drawPath(_crescentPath(11, 12.6, 7.6), s);
    c.drawPath(_sparkle(18.2, 6.0, 2.6), s);
  }
}
