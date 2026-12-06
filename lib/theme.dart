import 'dart:math' as math;

import 'package:flutter/material.dart';

/// QUBA design tokens — build-30 Golden Arch theme.
///
/// Light mode is a warm cream body with solid premium cards, deep
/// emerald ink and gold accents. Dark mode keeps the same identity
/// on a deep emerald/navy body with cream text and gold accents.
class QubaColors {
  // Brand (shared by both themes)
  static const emerald = Color(0xFF0B5F3B);
  static const emeraldDeep = Color(0xFF064A32);
  static const emeraldBright = Color(0xFF2E9E63);
  static const gold = Color(0xFFC9A45C);
  static const champagne = Color(0xFFF3E3BC);

  // Light — Golden Arch cream body, solid cards, emerald ink.
  static const creamBg = Color(0xFFF7F0DF);
  static const creamSecondary = Color(0xFFFFF8E8);
  static const creamCard = Color(0xFFFFFFFF);
  static const creamBorder = Color(0xFFE4D2A8);
  static const inkText = Color(0xFF17211B);
  static const inkMuted = Color(0xFF6B6A5E);
  static const mintActive = Color(0xFFDDF4E5);
  static const mintActiveText = Color(0xFF064A32);

  // Dark — deep emerald/navy body, solid cards, cream text.
  static const nightBg = Color(0xFF07140F);
  static const nightSecondary = Color(0xFF0B1F18);
  static const nightCard = Color(0xFF10261D);
  static const nightBorder = Color(0xFF8A6D3B);
  static const nightText = Color(0xFFFFF7E6);
  static const nightMuted = Color(0xFFD8CDB4);
  static const nightActive = Color(0xFF14532D);
  static const nightActiveText = Color(0xFFFFE9A8);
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
    emerald: QubaColors.emerald,
    emeraldDeep: QubaColors.emerald,
    gold: QubaColors.gold,
    champagne: QubaColors.champagne,
    activeFill: QubaColors.mintActive,
    activeText: QubaColors.mintActiveText,
    pattern: Color(0x1FC9A45C),
    shadow: Color(0x26064A32),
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
    pattern: Color(0x2EC9A45C),
    shadow: Color(0x99000000),
    onEmerald: Colors.white,
  );

  static QubaPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkPalette
      : lightPalette;
}

FilledButtonThemeData _solidFilledButton(bool dark) => FilledButtonThemeData(
  style: FilledButton.styleFrom(
    backgroundColor: QubaColors.emerald,
    foregroundColor: Colors.white,
    elevation: 0,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: QubaColors.gold, width: 1.2),
    ),
  ),
);

ElevatedButtonThemeData _solidElevatedButton(bool dark) =>
    ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: dark ? QubaColors.nightCard : Colors.white,
        foregroundColor: dark ? QubaColors.nightText : QubaColors.inkText,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: dark ? QubaColors.nightBorder : QubaColors.creamBorder,
            width: 1.2,
          ),
        ),
      ),
    );

SegmentedButtonThemeData _solidSegmentedButton(bool dark) =>
    SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (dark ? QubaColors.nightActive : QubaColors.mintActive)
              : (dark ? QubaColors.nightCard : Colors.white),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (dark ? QubaColors.nightActiveText : QubaColors.mintActiveText)
              : (dark ? QubaColors.nightText : QubaColors.inkText),
        ),
        side: WidgetStateProperty.all(
          BorderSide(
            color: dark ? QubaColors.nightBorder : QubaColors.creamBorder,
            width: 1.1,
          ),
        ),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        ),
      ),
    );

ChipThemeData _solidChip(bool dark) => ChipThemeData(
  backgroundColor: dark ? QubaColors.nightCard : Colors.white,
  selectedColor: dark ? QubaColors.nightActive : QubaColors.mintActive,
  side: BorderSide(
    color: dark ? QubaColors.nightBorder : QubaColors.creamBorder,
    width: 1.1,
  ),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
  labelStyle: TextStyle(
    color: dark ? QubaColors.nightText : QubaColors.inkText,
  ),
  secondaryLabelStyle: TextStyle(
    color: dark ? QubaColors.nightActiveText : QubaColors.mintActiveText,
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
      onSurface: QubaColors.inkText,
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
      foregroundColor: QubaColors.inkText,
      elevation: 0,
      centerTitle: false,
    ),
    dividerColor: QubaColors.creamBorder,
    iconTheme: const IconThemeData(color: QubaColors.inkText),
    textTheme: base.textTheme.apply(
      bodyColor: QubaColors.inkText,
      displayColor: QubaColors.inkText,
    ),
    filledButtonTheme: _solidFilledButton(false),
    elevatedButtonTheme: _solidElevatedButton(false),
    segmentedButtonTheme: _solidSegmentedButton(false),
    chipTheme: _solidChip(false),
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
      onSurface: QubaColors.nightText,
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
    dividerColor: QubaColors.nightBorder,
    iconTheme: const IconThemeData(color: QubaColors.nightText),
    textTheme: base.textTheme.apply(
      bodyColor: QubaColors.nightText,
      displayColor: QubaColors.nightText,
    ),
    filledButtonTheme: _solidFilledButton(true),
    elevatedButtonTheme: _solidElevatedButton(true),
    segmentedButtonTheme: _solidSegmentedButton(true),
    chipTheme: _solidChip(true),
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
