import 'dart:math' as math;

import 'package:flutter/material.dart';

/// QUBA design tokens — build-29 picture theme.
///
/// Both modes sit on Umar's blue mosque background pictures with
/// white text; accents are dark blue to match (deep navy primary,
/// bright blue highlights, pale blue tints). Dark mode uses the
/// night picture with the same white font and blue accents.
class QubaColors {
  // Brand (shared by both themes)
  static const emerald = Color(0xFF0B3D91);
  static const emeraldDeep = Color(0xFF06265C);
  static const emeraldBright = Color(0xFF5FB8FF);
  static const gold = Color(0xFFC9A45C);
  static const champagne = Color(0xFFE8D6B5);

  // Light — screenshot palette with clear v4 glass tint.
  static const creamBg = Color(0xFF0A2E5E); // deep-blue fallback behind the picture
  static const creamSecondary = Color(0xFF0D3568);
  static const creamCard = Color(0x14F2FBF5); // clear glass, low tint
  static const creamBorder = Color(0xF2FFFFFF); // bright glass rim
  static const inkText = Color(0xFFFFFFFF); // white font on the picture (build-29)
  static const inkMuted = Color(0xFFD9E8F7); // light blue-grey secondary
  static const mintActive = Color(0x4D0B3D91);
  static const mintActiveText = Color(0xFFFFFFFF);

  // Dark — professional black, not green-washed.
  static const nightBg = Color(0xFF050505);
  static const nightSecondary = Color(0xFF0B0F0D);
  static const nightCard = Color(0x14161D19); // clear glass, low tint
  static const nightBorder = Color(0x40FFFFFF);
  static const nightText = Color(0xFFFFFFFF);
  static const nightMuted = Color(0xFFD9E8F7);
  static const nightActive = Color(0xFF0B2E5E);
  static const nightActiveText = Color(0xFFBFE0FF);
}

/// Resolved palette for the current brightness. Every screen reads its
/// colors through [QubaPalette.of] so light/dark stay consistent.
class QubaPalette {
  const QubaPalette({
    required this.dark,
    required this.bg,
    required this.bgSecondary,
    required this.cardFill,
    required this.cardBorder,
    required this.ink,
    required this.muted,
    required this.emerald,
    required this.emeraldDeep,
    required this.gold,
    required this.champagne,
    required this.activeFill,
    required this.activeText,
    required this.pattern,
    required this.shadow,
    required this.onEmerald,
  });

  final bool dark;
  final Color bg;
  final Color bgSecondary;
  final Color cardFill;
  final Color cardBorder;
  final Color ink;
  final Color muted;
  final Color emerald;
  final Color emeraldDeep;
  final Color gold;
  final Color champagne;
  final Color activeFill;
  final Color activeText;
  final Color pattern;
  final Color shadow;
  final Color onEmerald;

  static const lightPalette = QubaPalette(
    dark: false,
    bg: QubaColors.creamBg,
    bgSecondary: QubaColors.creamSecondary,
    cardFill: QubaColors.creamCard,
    cardBorder: QubaColors.creamBorder,
    ink: QubaColors.inkText,
    muted: QubaColors.inkMuted,
    emerald: Color(0xFF7FC4FF),
    emeraldDeep: QubaColors.emerald,
    gold: QubaColors.gold,
    champagne: QubaColors.champagne,
    activeFill: QubaColors.mintActive,
    activeText: QubaColors.mintActiveText,
    pattern: Color(0x33FFFFFF),
    shadow: Color(0x66000000),
    onEmerald: Colors.white,
  );

  static const darkPalette = QubaPalette(
    dark: true,
    bg: QubaColors.nightBg,
    bgSecondary: QubaColors.nightSecondary,
    cardFill: QubaColors.nightCard,
    cardBorder: QubaColors.nightBorder,
    ink: QubaColors.nightText,
    muted: QubaColors.nightMuted,
    emerald: QubaColors.emeraldBright,
    emeraldDeep: QubaColors.emeraldDeep,
    gold: QubaColors.gold,
    champagne: QubaColors.champagne,
    activeFill: QubaColors.nightActive,
    activeText: QubaColors.nightActiveText,
    pattern: Color(0x33FFFFFF),
    shadow: Color(0x99000000),
    onEmerald: Colors.white,
  );

  static QubaPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkPalette
      : lightPalette;
}

FilledButtonThemeData _glassFilledButton(bool dark) => FilledButtonThemeData(
  style: FilledButton.styleFrom(
    backgroundColor: dark
        ? QubaColors.emeraldBright.withValues(alpha: 0.85)
        : QubaColors.emerald.withValues(alpha: 0.92),
    foregroundColor: Colors.white,
    elevation: 0,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(
        color: Colors.white.withValues(alpha: dark ? 0.45 : 0.65),
        width: 1.2,
      ),
    ),
  ),
);

ElevatedButtonThemeData _glassElevatedButton(bool dark) =>
    ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: dark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.55),
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: Colors.white.withValues(alpha: dark ? 0.35 : 0.85),
            width: 1.2,
          ),
        ),
      ),
    );

SegmentedButtonThemeData _glassSegmentedButton(bool dark) =>
    SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (dark ? QubaColors.nightActive : QubaColors.mintActive)
              : Colors.white.withValues(alpha: dark ? 0.05 : 0.14),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (dark ? QubaColors.nightActiveText : Colors.white)
              : Colors.white,
        ),
        side: WidgetStateProperty.all(
          BorderSide(
            color: Colors.white.withValues(alpha: dark ? 0.35 : 0.85),
            width: 1.1,
          ),
        ),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        ),
      ),
    );

ChipThemeData _glassChip(bool dark) => ChipThemeData(
  backgroundColor: Colors.white.withValues(alpha: dark ? 0.05 : 0.14),
  selectedColor: dark ? QubaColors.nightActive : QubaColors.mintActive,
  side: BorderSide(
    color: Colors.white.withValues(alpha: dark ? 0.35 : 0.85),
    width: 1.1,
  ),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
  labelStyle: const TextStyle(color: Colors.white),
  secondaryLabelStyle: TextStyle(
    color: dark ? QubaColors.nightActiveText : Colors.white,
    fontWeight: FontWeight.w700,
  ),
);

ThemeData qubaLightTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: QubaColors.emerald,
      brightness: Brightness.light,
      primary: QubaColors.emerald,
      secondary: QubaColors.gold,
      surface: QubaColors.creamSecondary,
      onSurface: Colors.white,
      onSurfaceVariant: QubaColors.inkMuted,
      onPrimary: Colors.white,
    ),
    scaffoldBackgroundColor: QubaColors.creamBg,
    fontFamily: 'Roboto',
  );
  return base.copyWith(
    cardTheme: CardThemeData(
      color: QubaColors.creamCard,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: const BorderSide(color: QubaColors.creamBorder, width: 1.4),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: QubaColors.creamBg,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
    ),
    dividerColor: Colors.white.withValues(alpha: 0.18),
    iconTheme: const IconThemeData(color: Colors.white),
    textTheme: base.textTheme.apply(
      bodyColor: Colors.white,
      displayColor: Colors.white,
    ),
    filledButtonTheme: _glassFilledButton(false),
    elevatedButtonTheme: _glassElevatedButton(false),
    segmentedButtonTheme: _glassSegmentedButton(false),
    chipTheme: _glassChip(false),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? QubaColors.emeraldBright : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? QubaColors.emeraldBright.withValues(alpha: 0.35)
            : null,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: QubaColors.creamSecondary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        side: BorderSide(color: QubaColors.creamBorder, width: 1.4),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: QubaColors.creamSecondary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(30)),
        side: BorderSide(color: QubaColors.creamBorder, width: 1.4),
      ),
    ),
  );
}

ThemeData qubaDarkTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: QubaColors.emeraldBright,
      brightness: Brightness.dark,
      primary: QubaColors.emeraldBright,
      secondary: QubaColors.gold,
      surface: QubaColors.nightSecondary,
      onSurface: Colors.white,
      onSurfaceVariant: QubaColors.nightMuted,
      onPrimary: Colors.white,
    ),
    scaffoldBackgroundColor: QubaColors.nightBg,
    fontFamily: 'Roboto',
  );
  return base.copyWith(
    cardTheme: CardThemeData(
      color: QubaColors.nightCard,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: const BorderSide(color: QubaColors.nightBorder, width: 1.4),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: QubaColors.nightBg,
      foregroundColor: QubaColors.nightText,
      elevation: 0,
      centerTitle: false,
    ),
    dividerColor: Colors.white.withValues(alpha: 0.14),
    iconTheme: const IconThemeData(color: Colors.white),
    textTheme: base.textTheme.apply(
      bodyColor: Colors.white,
      displayColor: Colors.white,
    ),
    filledButtonTheme: _glassFilledButton(true),
    elevatedButtonTheme: _glassElevatedButton(true),
    segmentedButtonTheme: _glassSegmentedButton(true),
    chipTheme: _glassChip(true),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? QubaColors.emeraldBright : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? QubaColors.emeraldBright.withValues(alpha: 0.35)
            : null,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: QubaColors.nightSecondary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        side: BorderSide(color: QubaColors.nightBorder, width: 1.4),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: QubaColors.nightSecondary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(30)),
        side: BorderSide(color: QubaColors.nightBorder, width: 1.4),
      ),
    ),
  );
}

/// A filled 8-point star (two overlapping squares), used for the gold
/// divider ornament and the prayer medallions.
class GeometricPatternPainter extends CustomPainter {
  GeometricPatternPainter({required this.color, this.step = 52.0});
  final Color color;
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (double x = -step; x < size.width + step; x += step) {
      for (double y = -step; y < size.height + step; y += step) {
        final cx = x + step / 2;
        final cy = y + step / 2;
        // 8-point star: two overlapping squares rotated 45°
        for (final rot in [0.0, math.pi / 4]) {
          final path = Path();
          const r = 13.0;
          for (int i = 0; i < 4; i++) {
            final a = rot + i * math.pi / 2;
            final px = cx + r * math.cos(a);
            final py = cy + r * math.sin(a);
            if (i == 0) {
              path.moveTo(px, py);
            } else {
              path.lineTo(px, py);
            }
          }
          path.close();
          canvas.drawPath(path, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant GeometricPatternPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.step != step;
}

/// A filled 8-point star (two overlapping squares), used for the gold
/// divider ornament and the prayer medallions.
class Star8Painter extends CustomPainter {
  Star8Painter({required this.fill, this.stroke, this.strokeWidth = 0});
  final Color fill;
  final Color? stroke;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width / 2;
    for (final rot in [0.0, math.pi / 4]) {
      final square = Path();
      for (int i = 0; i < 4; i++) {
        final a = rot + i * math.pi / 2 - math.pi / 4;
        final px = cx + r * math.cos(a);
        final py = cy + r * math.sin(a);
        if (i == 0) {
          square.moveTo(px, py);
        } else {
          square.lineTo(px, py);
        }
      }
      square.close();
      path.addPath(square, Offset.zero);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = fill
        ..style = PaintingStyle.fill,
    );
    if (stroke != null && strokeWidth > 0) {
      canvas.drawPath(
        path,
        Paint()
          ..color = stroke!
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      );
    }
  }

  @override
  bool shouldRepaint(covariant Star8Painter oldDelegate) =>
      oldDelegate.fill != fill ||
      oldDelegate.stroke != stroke ||
      oldDelegate.strokeWidth != strokeWidth;
}
