import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// QUBA design system — v1.1 "Ivory Glass".
///
/// Light mode: warm ivory (#F8F0E5) body, real frosted-glass cards,
/// emerald (#075B43) ink and gold (#C9A45C) accents.
/// Dark mode: a near-black emerald gradient (#010806 → #051A12), made
/// noticeably darker 2026-12-22 at the owner's request with a
/// soft gold ambient glow, glass cards with gold hairline borders,
/// warm cream text and gold accents for every active state.
class QubaColors {
  // Brand (shared by both themes)
  static const emerald = Color(0xFF075B43);
  static const emeraldDeep = Color(0xFF05432F);
  static const emeraldBright = Color(0xFF36A372);
  static const gold = Color(0xFFC9A45C);
  static const goldLight = Color(0xFFE6CB8E);
  static const champagne = Color(0xFFF3E3BC);

  // Light — ivory body, frosted-glass cards, emerald ink.
  static const creamBg = Color(0xFFF8F0E5);
  static const creamSecondary = Color(0xFFFCF8F1);
  static const creamCard = Color(0xFFFFFDF9);
  static const creamBorder = Color(0xFFDCC08C); // soft gold hairline
  static const inkText = Color(0xFF14201A);
  static const inkMuted = Color(0xFF6A6A5C);
  static const mintActive = Color(0xFFDCEFE4);
  static const mintActiveText = Color(0xFF05432F);

  // Dark — emerald-black gradient, glass cards, cream text, gold accents.
  static const nightBgTop = Color(0xFF010806);
  static const nightBg = Color(0xFF03100B);
  static const nightBgBottom = Color(0xFF051A12);
  static const nightSecondary = Color(0xFF06150F);
  static const nightCard = Color(0xFF081D15);
  static const nightBorder = Color(0x66C9A45C); // gold @ 40%
  static const nightText = Color(0xFFF6EDDA);
  static const nightMuted = Color(0xFFC9BEA4);
  static const nightActive = Color(0x2EC9A45C); // gold @ 18%
  static const nightActiveText = Color(0xFFF0D592);
}

/// UI font families (bundled, OFL). Quran text keeps its own
/// AmiriQuran / IndoPakQuran families and never uses these.
class QubaFonts {
  /// Latin UI body text (system sans).
  static const sans = 'Roboto';

  /// Elegant Latin serif for headings and display text.
  static const serif = 'CormorantGaramond';

  /// Pashto / Dari / Urdu / Arabic UI text.
  static const naskh = 'NotoNaskhArabic';

  /// The heading family for the current theme: Cormorant Garamond for
  /// Latin interfaces, Noto Naskh Arabic for right-to-left interfaces.
  static String? heading(BuildContext context) =>
      Theme.of(context).textTheme.headlineSmall?.fontFamily;

  /// True when headings use the Latin serif (it reads ~10% smaller
  /// than the sans at the same size, so callers may bump the size).
  static bool isSerif(BuildContext context) => heading(context) == serif;
}

/// Spacing scale (4 / 8 / 12 / 16 / 24 / 32). Use these instead of
/// ad-hoc numbers so every screen breathes the same way.
class QubaSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Horizontal page margin used by every screen.
  static const double page = 20;
}

/// Corner radii.
class QubaRadius {
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
  static const double pill = 999;
}

/// Motion tokens.
class QubaMotion {
  static const fast = Duration(milliseconds: 140);
  static const medium = Duration(milliseconds: 300);
  static const slow = Duration(milliseconds: 450);
  static const curve = Curves.easeOutCubic;
}

/// Resolved palette for the current brightness. Every screen reads its
/// colors through [QubaPalette.of] so light/dark stay consistent.
class QubaPalette {
  const QubaPalette({
    required this.dark,
    required this.bg,
    required this.bgSecondary,
    required this.bgTop,
    required this.bgBottom,
    required this.cardFill,
    required this.cardBorder,
    required this.glassTop,
    required this.glassBottom,
    required this.glassBorder,
    required this.glassHighlight,
    required this.ink,
    required this.muted,
    required this.emerald,
    required this.emeraldDeep,
    required this.gold,
    required this.champagne,
    required this.accent,
    required this.activeFill,
    required this.activeText,
    required this.pattern,
    required this.shadow,
    required this.glowA,
    required this.glowB,
    required this.onEmerald,
  });

  final bool dark;
  final Color bg;
  final Color bgSecondary;

  /// Background gradient ends.
  final Color bgTop;
  final Color bgBottom;

  /// Solid card fill (non-glass surfaces such as sheets and chips).
  final Color cardFill;
  final Color cardBorder;

  /// Frosted-glass surface: gradient fill, hairline border and the
  /// top-edge specular highlight.
  final Color glassTop;
  final Color glassBottom;
  final Color glassBorder;
  final Color glassHighlight;

  final Color ink;
  final Color muted;
  final Color emerald;

  /// Strong heading/label tint (emerald in light, gold in dark).
  final Color emeraldDeep;
  final Color gold;
  final Color champagne;

  /// The accent used for "active" icons and labels: emerald in light,
  /// gold in dark.
  final Color accent;
  final Color activeFill;
  final Color activeText;
  final Color pattern;
  final Color shadow;

  /// Ambient background glows.
  final Color glowA;
  final Color glowB;
  final Color onEmerald;

  static const lightPalette = QubaPalette(
    dark: false,
    bg: QubaColors.creamBg,
    bgSecondary: QubaColors.creamSecondary,
    bgTop: Color(0xFFFCF8F2),
    bgBottom: Color(0xFFF4EADB),
    cardFill: QubaColors.creamCard,
    cardBorder: QubaColors.creamBorder,
    glassTop: Color(0xD6FFFFFF),
    glassBottom: Color(0xB8FFF6E8),
    glassBorder: Color(0x99C9A45C), // gold @ 60%
    glassHighlight: Color(0xFFFFFFFF),
    ink: QubaColors.inkText,
    muted: QubaColors.inkMuted,
    emerald: QubaColors.emerald,
    emeraldDeep: QubaColors.emerald,
    gold: QubaColors.gold,
    champagne: QubaColors.champagne,
    accent: QubaColors.emerald,
    activeFill: QubaColors.mintActive,
    activeText: QubaColors.mintActiveText,
    pattern: Color(0x14C9A45C),
    shadow: Color(0x1F075B43),
    glowA: Color(0x2E7FC9A2),
    glowB: Color(0x33E6CB8E),
    onEmerald: Colors.white,
  );

  static const darkPalette = QubaPalette(
    dark: true,
    bg: QubaColors.nightBg,
    bgSecondary: QubaColors.nightSecondary,
    bgTop: QubaColors.nightBgTop,
    bgBottom: QubaColors.nightBgBottom,
    cardFill: QubaColors.nightCard,
    cardBorder: QubaColors.nightBorder,
    glassTop: Color(0xC2143629),
    glassBottom: Color(0xB305120C),
    glassBorder: Color(0x66C9A45C), // gold @ 40%
    glassHighlight: Color(0x26FFF3D6),
    ink: QubaColors.nightText,
    muted: QubaColors.nightMuted,
    emerald: QubaColors.emeraldBright,
    emeraldDeep: QubaColors.goldLight,
    gold: QubaColors.gold,
    champagne: QubaColors.champagne,
    accent: QubaColors.goldLight,
    activeFill: QubaColors.nightActive,
    activeText: QubaColors.nightActiveText,
    pattern: Color(0x12C9A45C),
    shadow: Color(0x8C000000),
    glowA: Color(0x2EC9A45C),
    glowB: Color(0x2E1F8A5E),
    onEmerald: Colors.white,
  );

  static QubaPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkPalette
      : lightPalette;
}

/// Subtle shiny gold edge for QUBA's cards and premium surfaces
/// (owner's order, 2026-12-11: "a little shiny gold texture borders").
///
/// A fine 1.2px diagonal gold gradient — bright champagne where the
/// light catches the top-start corner, deeper antique gold through the
/// middle, a softer gleam at the far corner — plus a faint inner
/// highlight that fades down from the top edge and a whisper of static
/// grain (deterministic speckles sitting on the border line itself).
/// Tasteful on purpose: no thick frame, no glitter, no animation.
///
/// The border is painted entirely INSIDE the child's existing bounds
/// (a foreground [CustomPaint]), so wrapping a surface changes no
/// size, spacing or layout, and taps/ripples/clipping underneath keep
/// working exactly as before. Painting is three strokes plus two
/// [Canvas.drawPoints] calls — no blur, no image texture, nothing
/// per-frame — so it stays cheap even in long scrolling lists, and
/// [QubaGoldBorderPainter.shouldRepaint] is false unless the theme,
/// radius or width actually change. The light source is physical
/// (top-left), so it reads the same in LTR and RTL.
class QubaGoldBorder extends StatelessWidget {
  const QubaGoldBorder({
    super.key,
    required this.radius,
    required this.child,
    this.width = 1.2,
    this.textured = true,
  });

  /// Corner radius of the surface being edged.
  final double radius;
  final Widget child;
  final double width;

  /// The faint static grain on the border line. Turn off only for a
  /// surface so small the grain would read as noise.
  final bool textured;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: QubaGoldBorderPainter(
      dark: Theme.of(context).brightness == Brightness.dark,
      radius: radius,
      width: width,
      textured: textured,
    ),
    child: child,
  );
}

/// Painter behind [QubaGoldBorder]; public so screens with their own
/// card surfaces (and tests) can reuse the exact same edge.
class QubaGoldBorderPainter extends CustomPainter {
  const QubaGoldBorderPainter({
    required this.dark,
    required this.radius,
    this.width = 1.2,
    this.textured = true,
  });

  final bool dark;
  final double radius;
  final double width;
  final bool textured;

  /// Diagonal foil ramp: champagne highlight, brand gold, antique
  /// depth, a second softer gleam, then gold again.
  List<Color> get _foil => dark
      ? const [
          Color(0xD9F3E3BC),
          Color(0xD9D8B96E),
          Color(0xB3A9823F),
          Color(0xCCE6CB8E),
          Color(0xB3C9A45C),
        ]
      : const [
          Color(0xE6F0D99A),
          Color(0xE6C9A45C),
          Color(0xCCAA843F),
          Color(0xE0DDBB74),
          Color(0xCCB8934A),
        ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final r = math.min(radius, math.min(size.width, size.height) / 2);
    RRect edge(double inset) => RRect.fromRectAndRadius(
      rect.deflate(inset),
      Radius.circular(math.max(0, r - inset)),
    );

    // 1. The foil line itself, fully inside the bounds.
    final line = edge(width / 2);
    canvas.drawRRect(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _foil,
          stops: const [0, 0.28, 0.55, 0.8, 1],
        ).createShader(rect),
    );

    // 2. Soft shine: a hairline just inside the foil, brightest along
    // the top edge and gone by a third of the way down.
    final shine = (dark ? QubaColors.champagne : Colors.white).withValues(
      alpha: dark ? 0.35 : 0.65,
    );
    canvas.drawRRect(
      edge(width + 0.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [shine, shine.withValues(alpha: 0)],
          stops: const [0, 0.32],
        ).createShader(rect),
    );

    if (!textured) return;
    // 3. Static grain: deterministic speckles ON the foil line, bright
    // and deep grains alternating in a fixed pattern (same card, same
    // grain, every paint — nothing twinkles). One drawPoints per tone.
    final bright = <Offset>[];
    final deep = <Offset>[];
    for (final metric in (Path()..addRRect(line)).computeMetrics()) {
      var i = 0;
      for (var d = 7.0; d < metric.length; d += 17, i++) {
        final hash = (i * 37 + 11) % 13;
        if (hash < 4) continue; // sparse: grain, not glitter
        final at = metric.getTangentForOffset(
          math.min(metric.length, d + (hash - 6) * 0.8),
        );
        if (at == null) continue;
        (hash.isEven ? bright : deep).add(at.position);
      }
    }
    void grain(List<Offset> points, Color color) {
      if (points.isEmpty) return;
      canvas.drawPoints(
        ui.PointMode.points,
        points,
        Paint()
          ..color = color
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round,
      );
    }

    grain(bright, QubaColors.champagne.withValues(alpha: dark ? 0.5 : 0.65));
    grain(deep, const Color(0xFF8F6E2E).withValues(alpha: dark ? 0.35 : 0.3));
  }

  @override
  bool shouldRepaint(covariant QubaGoldBorderPainter old) =>
      old.dark != dark ||
      old.radius != radius ||
      old.width != width ||
      old.textured != textured;
}

/// Liquid-glass specular layer (owner order 2026-12-27: extra
/// premium liquid glass, same emerald/gold/cream colours).
///
/// Painted inside the surface bounds, above the fill and below the
/// content edge: a diagonal light sheen from the top-start corner,
/// a bright rim light along the top edge that fades down the sides
/// (the refraction cue), and a soft gold bounce along the bottom.
/// Static paint only — no blur, no animation — so scrolling stays
/// cheap on ordinary phones, and trust-critical content (prayer
/// times, verse text) never moves.
class QubaLiquidGlassPainter extends CustomPainter {
  const QubaLiquidGlassPainter({required this.dark, required this.radius});
  final bool dark;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final r = math.min(radius, math.min(size.width, size.height) / 2);
    final clip = RRect.fromRectAndRadius(rect, Radius.circular(r));
    canvas.save();
    canvas.clipRRect(clip);
    // Diagonal sheen: light entering from the top-start corner.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            (dark ? QubaColors.champagne : Colors.white)
                .withValues(alpha: dark ? 0.14 : 0.38),
            (dark ? QubaColors.champagne : Colors.white)
                .withValues(alpha: 0),
            QubaColors.gold.withValues(alpha: dark ? 0.07 : 0.05),
          ],
          stops: const [0, 0.42, 1],
        ).createShader(rect),
    );
    // Rim light: bright top edge fading down both sides.
    final rim = RRect.fromRectAndRadius(
      rect.deflate(0.75),
      Radius.circular(math.max(0, r - 0.75)),
    );
    canvas.drawRRect(
      rim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            (dark ? QubaColors.champagne : Colors.white)
                .withValues(alpha: dark ? 0.55 : 0.9),
            (dark ? QubaColors.champagne : Colors.white)
                .withValues(alpha: 0.04),
            QubaColors.gold.withValues(alpha: dark ? 0.28 : 0.18),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant QubaLiquidGlassPainter old) =>
      old.dark != dark || old.radius != radius;
}

/// Typography scale. Sizes are fixed steps so hierarchy reads the same
/// on every screen; colors come from the theme.
TextTheme _qubaTextTheme(
  TextTheme base,
  Color ink,
  Color muted, {
  required String body,
  required String heading,
}) {
  // RTL UI: the Naskh subset carries no Latin letters or digits, so
  // Latin runs (names, numbers) fall through to the sans. LTR UI keeps
  // the platform's own fallback (no Naskh: it would hijack Latin on
  // platforms without Roboto).
  final fallback = body == QubaFonts.naskh ? const [QubaFonts.sans] : null;
  TextStyle? s(
    TextStyle? t,
    double size,
    FontWeight w, {
    double? height,
    double? spacing,
    Color? color,
    bool serif = false,
  }) => t?.copyWith(
    fontFamily: serif ? heading : body,
    fontFamilyFallback: fallback,
    fontSize: serif && heading == QubaFonts.serif ? size * 1.08 : size,
    fontWeight: w,
    height: height,
    letterSpacing: serif && heading == QubaFonts.serif ? 0 : spacing,
    color: color ?? ink,
  );
  return base.copyWith(
    displaySmall: s(
      serif: true,
      base.displaySmall,
      34,
      FontWeight.w700,
      height: 1.1,
      spacing: -0.5,
    ),
    headlineMedium: s(
      serif: true,
      base.headlineMedium,
      28,
      FontWeight.w700,
      height: 1.15,
      spacing: -0.3,
    ),
    headlineSmall: s(
      serif: true,
      base.headlineSmall,
      24,
      FontWeight.w700,
      height: 1.2,
      spacing: -0.2,
    ),
    titleLarge: s(
      base.titleLarge,
      20,
      FontWeight.w700,
      height: 1.25,
      serif: true,
    ),
    titleMedium: s(base.titleMedium, 16, FontWeight.w600, height: 1.3),
    titleSmall: s(base.titleSmall, 14, FontWeight.w600, height: 1.3),
    bodyLarge: s(base.bodyLarge, 16, FontWeight.w400, height: 1.45),
    bodyMedium: s(base.bodyMedium, 14, FontWeight.w400, height: 1.4),
    bodySmall: s(
      base.bodySmall,
      12.5,
      FontWeight.w400,
      height: 1.35,
      color: muted,
    ),
    labelLarge: s(base.labelLarge, 14, FontWeight.w600, spacing: 0.1),
    labelMedium: s(base.labelMedium, 12.5, FontWeight.w600, spacing: 0.2),
    labelSmall: s(
      base.labelSmall,
      11.5,
      FontWeight.w700,
      spacing: 1.2,
      color: muted,
    ),
  );
}

/// Smooth "fade-through" page transition (~280ms, easeOutCubic): the
/// incoming page fades in while rising a few pixels and settling from
/// 98% scale. Used on Android (iOS keeps the native swipe-back
/// transition). With the OS "remove animations" setting on, pages
/// switch instantly.
class QubaPageTransitionsBuilder extends PageTransitionsBuilder {
  const QubaPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 280);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 220);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    final enter = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    // Lightweight on purpose: only the incoming page fades, slides and
    // scales a touch (all compositor-only transforms); the page
    // underneath is left untouched so nothing extra is repainted.
    return FadeTransition(
      opacity: enter,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.025),
          end: Offset.zero,
        ).animate(enter),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.98, end: 1).animate(enter),
          child: child,
        ),
      ),
    );
  }
}

const _pageTransitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: QubaPageTransitionsBuilder(),
    TargetPlatform.fuchsia: QubaPageTransitionsBuilder(),
    TargetPlatform.linux: QubaPageTransitionsBuilder(),
    TargetPlatform.windows: QubaPageTransitionsBuilder(),
    TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
  },
);

FilledButtonThemeData _filledButton(bool dark, String font) =>
    FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: QubaColors.emerald,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(64, 48),
        textStyle: TextStyle(
          fontFamily: font,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QubaRadius.md),
          side: BorderSide(
            color: QubaColors.gold.withValues(alpha: dark ? 0.55 : 0.35),
            width: 1,
          ),
        ),
      ),
    );

ElevatedButtonThemeData _elevatedButton(bool dark) => ElevatedButtonThemeData(
  style: ElevatedButton.styleFrom(
    backgroundColor: dark ? QubaColors.nightCard : Colors.white,
    foregroundColor: dark ? QubaColors.nightText : QubaColors.inkText,
    elevation: 0,
    minimumSize: const Size(64, 48),
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(QubaRadius.md),
      side: BorderSide(
        color: dark ? QubaColors.nightBorder : QubaColors.creamBorder,
        width: 1,
      ),
    ),
  ),
);

OutlinedButtonThemeData _outlinedButton(bool dark) => OutlinedButtonThemeData(
  style: OutlinedButton.styleFrom(
    foregroundColor: dark ? QubaColors.goldLight : QubaColors.emerald,
    minimumSize: const Size(64, 48),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    side: BorderSide(
      color: dark ? QubaColors.nightBorder : QubaColors.creamBorder,
    ),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(QubaRadius.md),
    ),
  ),
);

TextButtonThemeData _textButton(bool dark, String font) => TextButtonThemeData(
  style: TextButton.styleFrom(
    foregroundColor: dark ? QubaColors.goldLight : QubaColors.emerald,
    textStyle: TextStyle(
      fontFamily: font,
      fontSize: 14.5,
      fontWeight: FontWeight.w700,
    ),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(QubaRadius.sm),
    ),
  ),
);

SegmentedButtonThemeData _segmentedButton(bool dark) =>
    SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (dark ? QubaColors.nightActive : QubaColors.mintActive)
              : Colors.transparent,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (dark ? QubaColors.nightActiveText : QubaColors.mintActiveText)
              : (dark ? QubaColors.nightText : QubaColors.inkText),
        ),
        side: WidgetStateProperty.all(
          BorderSide(
            color: dark ? QubaColors.nightBorder : QubaColors.creamBorder,
            width: 1,
          ),
        ),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        ),
      ),
    );

ChipThemeData _chip(bool dark, String font) => ChipThemeData(
  backgroundColor: dark ? const Color(0x1AFFFFFF) : const Color(0xB3FFFFFF),
  selectedColor: dark ? QubaColors.nightActive : QubaColors.mintActive,
  checkmarkColor: dark ? QubaColors.nightActiveText : QubaColors.mintActiveText,
  side: BorderSide(
    color: dark ? QubaColors.nightBorder : QubaColors.creamBorder,
    width: 1,
  ),
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
  labelStyle: TextStyle(
    fontFamily: font,
    fontSize: 13.5,
    fontWeight: FontWeight.w600,
    color: dark ? QubaColors.nightText : QubaColors.inkText,
  ),
  secondaryLabelStyle: TextStyle(
    fontFamily: font,
    color: dark ? QubaColors.nightActiveText : QubaColors.mintActiveText,
    fontWeight: FontWeight.w700,
  ),
);

ThemeData _qubaTheme(bool dark, {bool rtlUi = false}) {
  final bodyFont = rtlUi ? QubaFonts.naskh : QubaFonts.sans;
  final headingFont = rtlUi ? QubaFonts.naskh : QubaFonts.serif;
  final ink = dark ? QubaColors.nightText : QubaColors.inkText;
  final muted = dark ? QubaColors.nightMuted : QubaColors.inkMuted;
  final surface = dark ? QubaColors.nightSecondary : QubaColors.creamSecondary;
  final border = dark ? QubaColors.nightBorder : QubaColors.creamBorder;
  final primary = dark ? QubaColors.emeraldBright : QubaColors.emerald;
  final base = ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: QubaColors.emerald,
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: primary,
      secondary: QubaColors.gold,
      tertiary: QubaColors.gold,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: border,
      outlineVariant: border,
      onPrimary: Colors.white,
    ),
    scaffoldBackgroundColor: dark ? QubaColors.nightBg : QubaColors.creamBg,
    fontFamily: bodyFont,
    fontFamilyFallback: rtlUi ? const [QubaFonts.sans] : null,
    splashFactory: InkSparkle.splashFactory,
    visualDensity: VisualDensity.standard,
  );
  final gold = dark ? QubaColors.goldLight : QubaColors.emerald;
  return base.copyWith(
    pageTransitionsTheme: _pageTransitions,
    cardTheme: CardThemeData(
      color: dark ? QubaColors.nightCard : QubaColors.creamCard,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QubaRadius.lg),
        side: BorderSide(color: border, width: 1),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: headingFont,
        fontSize: rtlUi ? 20 : 22,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    dividerColor: border,
    dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: ink, size: 24),
    textTheme: _qubaTextTheme(
      base.textTheme.apply(bodyColor: ink, displayColor: ink),
      ink,
      muted,
      body: bodyFont,
      heading: headingFont,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: gold,
      textColor: ink,
      contentPadding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QubaRadius.md),
      ),
    ),
    filledButtonTheme: _filledButton(dark, bodyFont),
    elevatedButtonTheme: _elevatedButton(dark),
    outlinedButtonTheme: _outlinedButton(dark),
    textButtonTheme: _textButton(dark, bodyFont),
    segmentedButtonTheme: _segmentedButton(dark),
    chipTheme: _chip(dark, bodyFont),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: QubaColors.gold,
      linearTrackColor: dark
          ? const Color(0x1FFFFFFF)
          : const Color(0xFFEADFCB),
      circularTrackColor: dark
          ? const Color(0x1FFFFFFF)
          : const Color(0xFFEADFCB),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: dark ? QubaColors.gold : QubaColors.emerald,
      thumbColor: dark ? QubaColors.goldLight : QubaColors.emerald,
      inactiveTrackColor: dark
          ? const Color(0x33FFFFFF)
          : const Color(0xFFE5D8BF),
      overlayColor: QubaColors.gold.withValues(alpha: 0.16),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? (dark ? QubaColors.goldLight : QubaColors.emerald)
            : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? (dark ? QubaColors.gold : QubaColors.emeraldBright).withValues(
                alpha: 0.35,
              )
            : null,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF123A2D) : QubaColors.emerald,
      contentTextStyle: TextStyle(
        fontFamily: bodyFont,
        color: Colors.white,
        fontSize: 14,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QubaRadius.md),
        side: BorderSide(color: QubaColors.gold.withValues(alpha: 0.35)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(QubaRadius.md),
        side: BorderSide(color: border),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: false,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: border, width: 1),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(28)),
        side: BorderSide(color: border, width: 1),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF123A2D) : QubaColors.inkText,
        borderRadius: BorderRadius.circular(10),
      ),
      textStyle: TextStyle(
        fontFamily: bodyFont,
        color: Colors.white,
        fontSize: 12.5,
      ),
    ),
  );
}

/// [rtlUi]: Pashto/Dari/Urdu/Arabic interface — UI text (body and
/// headings) uses Noto Naskh Arabic. Otherwise body text stays sans
/// and headings use Cormorant Garamond.
ThemeData qubaLightTheme({bool rtlUi = false}) =>
    _qubaTheme(false, rtlUi: rtlUi);

ThemeData qubaDarkTheme({bool rtlUi = false}) => _qubaTheme(true, rtlUi: rtlUi);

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
