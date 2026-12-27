import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'i18n.dart';
import 'prayer_service.dart';
import 'quba_icons.dart';
import 'quba_ornaments.dart';
import 'theme.dart';

/// Shared QUBA widgets — the Golden Arch design system.
/// Every screen is built from these solid surfaces so light/dark
/// stay consistent. Class names keep their old internal names.

/// Full-screen app background: a soft vertical gradient (ivory in
/// light mode, emerald-black in dark mode) with two blurred ambient
/// glows and an extremely faint 8-point-star lattice. Painted once
/// behind a [RepaintBoundary]. Each background also opens a
/// [BackdropGroup] so every [GlassCard] on the page shares one
/// backdrop read (cheap real blur, even with many cards on screen).
class QubaBackground extends StatelessWidget {
  const QubaBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: IgnorePointer(
              child: CustomPaint(painter: _AmbientBackgroundPainter(p)),
            ),
          ),
        ),
        BackdropGroup(child: child),
      ],
    );
  }
}

class _AmbientBackgroundPainter extends CustomPainter {
  _AmbientBackgroundPainter(this.p);
  final QubaPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.bgTop, p.bg, p.bgBottom],
          stops: const [0, 0.45, 1],
        ).createShader(rect),
    );
    void glow(Offset c, double r, Color color) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    final w = size.width;
    final h = size.height;
    // Gold glow top-end, emerald/mint glow lower-start.
    glow(Offset(w * 0.92, h * 0.06), w * 0.85, p.glowA);
    glow(Offset(w * 0.02, h * 0.62), w * 0.9, p.glowB);
    // Extremely faint girih (eight-point star) lattice.
    GirihPatternPainter(
      color: p.pattern,
      cell: 72,
      strokeWidth: 0.7,
    ).paint(canvas, size);
  }

  @override
  bool shouldRepaint(covariant _AmbientBackgroundPainter old) =>
      old.p.dark != p.dark;
}

/// Wraps a tappable surface with a subtle press-scale (to 97%) and a
/// light haptic tick. Used by [GlassCard] and the Home tiles.
class QubaPressable extends StatefulWidget {
  const QubaPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.haptic = true,
    this.scale = 0.97,
  });
  final Widget child;
  final VoidCallback? onTap;
  final bool haptic;
  final double scale;

  @override
  State<QubaPressable> createState() => _QubaPressableState();
}

class _QubaPressableState extends State<QubaPressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    // Reduce motion: no press-scale at all.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return widget.child;
    }
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        // Quick press-in, soft spring back on release.
        duration: _down ? QubaMotion.fast : const Duration(milliseconds: 320),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Light haptic for key taps (navigation, primary actions).
void qubaHaptic() {
  HapticFeedback.selectionClick();
}

/// One-shot staggered entrance: fades in and rises 12px, ~300ms,
/// delayed by [index] × 60ms. Plays once per widget lifetime.
class QubaEntrance extends StatefulWidget {
  const QubaEntrance({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<QubaEntrance> createState() => _QubaEntranceState();
}

class _QubaEntranceState extends State<QubaEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  late final Animation<double> _a = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduce motion: show immediately, no stagger.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _delay?.cancel();
      _c.value = 1;
    }
  }

  @override
  void initState() {
    super.initState();
    // Short, capped stagger so long lists never wait to appear.
    _delay = Timer(Duration(milliseconds: 30 * widget.index.clamp(0, 6)), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // FadeTransition/SlideTransition animate on the compositor without
    // rebuilding or re-laying out the child each frame.
    return FadeTransition(
      opacity: _a,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(_a),
        child: widget.child,
      ),
    );
  }
}

/// The QUBA frosted-glass surface, used for every card in the app.
///
/// Layers: real backdrop blur (σ≈18, shared via [BackdropGroup]),
/// a translucent gradient fill, the subtle shiny gold foil border
/// ([QubaGoldBorder]; an explicit borderColor keeps its solid line),
/// a top-edge specular highlight and a
/// soft ambient shadow. Tappable cards get a ripple, press-scale and a
/// light haptic. Pass `blur: 0` for dense list rows.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(QubaSpace.lg),
    this.radius = QubaRadius.lg,
    this.onTap,
    this.blur = 18,
    this.tint,
    this.borderColor,
    this.haptic = true,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  /// Backdrop blur sigma; 0 disables the blur (fill stays glassy).
  final double blur;

  /// Optional overlay tint (e.g. a faint emerald wash).
  final Color? tint;
  final Color? borderColor;
  final bool haptic;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final r = BorderRadius.circular(radius);
    final content = Padding(padding: padding, child: child);
    Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.glassTop, p.glassBottom],
        ),
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: r,
          // Default edge is the shiny gold foil painted below; an
          // explicit [borderColor] (a selected state) keeps its exact
          // solid 1px line so the selection still reads clearly.
          border: borderColor == null
              ? null
              : Border.all(color: borderColor!, width: 1),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              p.glassHighlight.withValues(alpha: p.dark ? 0.10 : 0.35),
              p.glassHighlight.withValues(alpha: 0),
            ],
            stops: const [0, 0.28],
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: onTap == null
              ? content
              : InkWell(
                  borderRadius: r,
                  splashColor: p.gold.withValues(alpha: 0.12),
                  highlightColor: p.gold.withValues(alpha: 0.06),
                  onTap: () {
                    if (haptic) qubaHaptic();
                    onTap!();
                  },
                  child: content,
                ),
        ),
      ),
    );
    if (tint != null) {
      surface = DecoratedBox(
        decoration: BoxDecoration(borderRadius: r, color: tint),
        child: surface,
      );
    }
    // Performance (2026-12-07): a live backdrop blur behind every card
    // made scrolling and page changes lag on mid-range phones, so the
    // glass look now comes from the translucent fill alone. [blur] is
    // kept for API compatibility and ignored.
    // Liquid-glass specular layer over the fill (static paint,
    // same colours; content and taps are untouched underneath).
    surface = CustomPaint(
      foregroundPainter: QubaLiquidGlassPainter(
        dark: p.dark,
        radius: radius,
      ),
      child: surface,
    );
    if (borderColor == null) {
      surface = QubaGoldBorder(radius: radius, child: surface);
    }
    final clipped = ClipRRect(borderRadius: r, child: surface);
    return QubaPressable(
      onTap: onTap,
      haptic: false,
      scale: 0.985,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: r,
          boxShadow: [
            BoxShadow(
              color: p.shadow,
              blurRadius: 14,
              spreadRadius: -4,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: clipped,
      ),
    );
  }
}

/// Premium gold-plated medallion icon: a polished gold coin with an
/// inner ring and a raised glyph. Used for Extras tools and Hadith
/// categories so feature icons read as rich picture-style badges,
/// not plain flat glyphs.
class GoldMedallionIcon extends StatelessWidget {
  const GoldMedallionIcon({
    super.key,
    this.icon,
    this.glyph,
    this.size = 52,
    this.iconSize = 26,
  }) : assert(icon != null || glyph != null);

  /// Material fallback glyph (used when [glyph] is null).
  final IconData? icon;

  /// QUBA thin-line glyph; preferred over [icon] when set.
  final QubaGlyph? glyph;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    // v1.1: a crisp vector medallion — thin gold ring, soft tinted
    // centre and a line glyph — instead of the glossy gold coin.
    return Container(
      key: const ValueKey('gold-medallion-icon'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // 3D sphere shading (owner 2026-12-27): radial light from
        // the top-start, same emerald/gold colours, soft shadow.
        gradient: RadialGradient(
          center: const Alignment(-0.45, -0.5),
          radius: 1.15,
          colors: p.dark
              ? [
                  p.gold.withValues(alpha: 0.34),
                  p.gold.withValues(alpha: 0.14),
                  p.gold.withValues(alpha: 0.04),
                ]
              : const [
                  Color(0xFFFFFFFF),
                  QubaColors.mintActive,
                  Color(0xFFEAD9B8),
                ],
          stops: const [0, 0.55, 1],
        ),
        border: Border.all(
          color: p.gold.withValues(alpha: p.dark ? 0.65 : 0.7),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: size * 0.10,
            left: size * 0.16,
            child: Container(
              width: size * 0.34,
              height: size * 0.16,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size),
                color: Colors.white.withValues(alpha: p.dark ? 0.22 : 0.75),
              ),
            ),
          ),
          Center(
            child: glyph != null
                ? QubaIcon(glyph!, size: iconSize, color: p.accent)
                : Icon(icon, size: iconSize * 0.92, color: p.accent),
          ),
        ],
      ),
    );
  }
}

/// Emerald gradient stops for icon painting: bright at the top,
/// through the palette emerald, into the deep emerald.
List<Color> glossyGreen(QubaPalette p) => [
  p.dark ? const Color(0xFFBFE8CF) : const Color(0xFF2E9E63),
  p.emerald,
  p.emeraldDeep,
];

/// An icon painted with a vertical colour gradient (bright top,
/// deep bottom) instead of a flat tint — the glossy look of the
/// reference bubbles. A single ShaderMask keeps the glyph
/// crisp at small sizes.
class GlossyIcon extends StatelessWidget {
  const GlossyIcon(
    this.icon, {
    super.key,
    this.size = 24,
    required this.colors,
  });
  final IconData icon;
  final double size;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
        stops: colors.length == 3 ? const [0.0, 0.45, 1.0] : null,
      ).createShader(bounds),
      blendMode: BlendMode.srcIn,
      child: Icon(icon, size: size, color: Colors.white),
    );
  }
}

/// Small circular solid bubble for icon buttons: cream/emerald
/// surface, gold border and a soft shadow. With [glow] it also
/// casts a soft emerald halo.
class GlassBubble extends StatelessWidget {
  const GlassBubble({
    super.key,
    required this.width,
    required this.height,
    this.glow = false,
    required this.child,
  });
  final double width;
  final double height;
  final bool glow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2),
        color: p.dark ? p.gold.withValues(alpha: 0.10) : p.activeFill,
        border: Border.all(color: p.gold.withValues(alpha: 0.5), width: 1),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 10,
            spreadRadius: -2,
            offset: const Offset(0, 3),
          ),
          if (glow)
            BoxShadow(
              color: p.emerald.withValues(alpha: p.dark ? 0.30 : 0.18),
              blurRadius: 16,
              spreadRadius: 1,
            ),
        ],
      ),
      child: Center(child: child),
    );
  }
}

/// Solid Golden Arch toggle switch: emerald track when on, cream
/// track when off, with a solid thumb. Same tap target and
/// semantics as a Material switch.
class GlassSwitch extends StatelessWidget {
  const GlassSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final enabled = onChanged != null;
    return Semantics(
      toggled: value,
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                onChanged!(!value);
              }
            : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: SizedBox(
            width: 56,
            height: 34,
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(17),
                      color: value ? p.emerald : p.bgSecondary,
                      border: Border.all(
                        color: value ? p.gold : p.cardBorder,
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
                AnimatedAlign(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  alignment: value
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: value ? p.champagne : p.cardFill,
                        border: Border.all(
                          color: value ? p.gold : p.cardBorder,
                          width: 1.3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: p.shadow,
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One segment in a [GlassSegmentedControl].
class GlassSegment<T> {
  const GlassSegment({required this.value, required this.label, this.icon});
  final T value;
  final String label;
  final IconData? icon;
}

/// Solid segmented control for every tab-like selector: cream
/// track, emerald selected segment and gold border.
class GlassSegmentedControl<T> extends StatelessWidget {
  const GlassSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final List<GlassSegment<T>> segments;
  final T selected;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final enabled = onChanged != null;
    final selectedIndex = segments.indexWhere((s) => s.value == selected);
    final safeIndex = selectedIndex < 0 ? 0 : selectedIndex;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: QubaGoldBorder(
        radius: 23,
        child: Container(
          height: 46,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: p.dark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.white.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(23),
          ),
          child: Row(
            children: [
              for (var i = 0; i < segments.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == safeIndex,
                    enabled: enabled,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: enabled
                            ? () {
                                if (i != safeIndex) {
                                  HapticFeedback.selectionClick();
                                }
                                onChanged!(segments[i].value);
                              }
                            : null,
                        child: Container(
                          height: 40,
                          decoration: BoxDecoration(
                            color: i == safeIndex
                                ? p.activeFill
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                            border: i == safeIndex
                                ? Border.all(
                                    color: p.gold.withValues(alpha: 0.65),
                                  )
                                : null,
                          ),
                          child: Center(
                            child: _segmentContent(
                              segments[i],
                              active: i == safeIndex,
                              p: p,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _segmentContent(
    GlassSegment<T> segment, {
    required bool active,
    required QubaPalette p,
  }) {
    final color = active ? p.activeText : p.muted;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (segment.icon != null) ...[
              Icon(segment.icon, size: 18, color: color),
              const SizedBox(width: 6),
            ],
            Text(
              segment.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PaperBackground extends StatelessWidget {
  const PaperBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: p.dark
              ? const [Color(0xFF2A1E12), Color(0xFF211710), Color(0xFF2A1E12)]
              : const [Color(0xFFF8EEDA), Color(0xFFF3E5C8), Color(0xFFF8EEDA)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: IgnorePointer(
              child: CustomPaint(
                painter: PaperTexturePainter(dark: p.dark),
                size: Size.infinite,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Fine deterministic paper speckles + fibres, drawn once.
class PaperTexturePainter extends CustomPainter {
  const PaperTexturePainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    // Deterministic pseudo-random scatter (seeded LCG) so the texture
    // never shimmers between frames.
    var seed = 1234567;
    double next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    }

    final speckle = Paint()
      ..color = dark
          ? const Color(0xFFD9B98A).withValues(alpha: 0.05)
          : const Color(0xFF8A6A3B).withValues(alpha: 0.06);
    for (var i = 0; i < 260; i++) {
      final x = next() * size.width;
      final y = next() * size.height;
      canvas.drawCircle(Offset(x, y), 0.6 + next() * 1.1, speckle);
    }
    final fibre = Paint()
      ..color = dark
          ? const Color(0xFFD9B98A).withValues(alpha: 0.04)
          : const Color(0xFF8A6A3B).withValues(alpha: 0.045)
      ..strokeWidth = 0.7;
    for (var i = 0; i < 60; i++) {
      final x = next() * size.width;
      final y = next() * size.height;
      final len = 4 + next() * 9;
      canvas.drawLine(Offset(x, y), Offset(x + len, y + len * 0.25), fibre);
    }
  }

  @override
  bool shouldRepaint(covariant PaperTexturePainter oldDelegate) =>
      oldDelegate.dark != dark;
}

/// Gold line — 8-point star — gold line, as between the Next Prayer card
/// and the prayer schedule in the reference.
class GoldDivider extends StatelessWidget {
  const GoldDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Row(
      children: [
        Expanded(
          child: Container(height: 1, color: p.gold.withValues(alpha: 0.65)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: SizedBox(
            width: 24,
            height: 24,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(24, 24),
                  painter: Star8Painter(
                    fill: p.gold.withValues(alpha: 0.18),
                    stroke: p.gold,
                    strokeWidth: 1.2,
                  ),
                ),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.gold,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Container(height: 1, color: p.gold.withValues(alpha: 0.65)),
        ),
      ],
    );
  }
}

/// Material icon for each prayer, matching the reference medallions.
IconData prayerIcon(String name) {
  switch (name) {
    case 'Fajr':
      return Icons.wb_twilight_rounded;
    case 'Sunrise':
      return Icons.wb_sunny_outlined;
    case 'Dhuhr':
      return Icons.mosque_rounded;
    case 'Asr':
      return Icons.wb_sunny_rounded;
    case 'Maghrib':
      return Icons.brightness_4_rounded;
    case 'Isha':
      return Icons.nights_stay_rounded;
    default:
      return Icons.mosque_rounded;
  }
}

/// The green 8-point-star medallion with a gold border that holds a
/// prayer glyph in the reference design.
String prayerKind(String name) {
  switch (name) {
    case 'Fajr':
      return 'fajr';
    case 'Dhuhr':
      return 'mosque';
    default:
      return 'ring';
  }
}

/// Round solid medallion holding a coloured prayer icon (sun
/// glyphs in orange, night in green), as in the reference. Pass [kind]
/// (see [prayerKind]) for the prayer glyphs, or [icon] for any other icon.
class PrayerMedallion extends StatelessWidget {
  const PrayerMedallion({
    super.key,
    this.icon = Icons.mosque_rounded,
    this.kind,
    this.size = 44,
    this.prayer,
  });
  final IconData icon;
  final String? kind;
  final double size;

  /// Prayer name ('Fajr' ...): picks that prayer's icon and colour.
  final String? prayer;

  static const Color _sun = Color(0xFFF58A1F);
  static const Color _green = Color(0xFF0B5F3B);

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    IconData glyph = icon;
    Color color = p.dark ? p.activeText : _green;
    if (prayer != null) {
      glyph = prayerIcon(prayer!);
      switch (prayer) {
        case 'Fajr':
        case 'Isha':
          color = p.dark ? p.activeText : _green;
          break;
        default:
          color = _sun;
      }
    }
    if (prayer == null) {
      return SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size(size, size),
              painter: Star8Painter(
                fill: p.emeraldDeep,
                stroke: p.gold,
                strokeWidth: 1.5,
              ),
            ),
            Icon(
              glyph,
              size: size * 0.44,
              color: p.dark ? p.champagne : Colors.white,
            ),
          ],
        ),
      );
    }
    // Prayer rows use a wide solid oval; other uses (header,
    // settings) keep the round medallion.
    final oval = prayer != null;
    final width = oval ? size * 1.5 : size;
    final height = oval ? size * 0.95 : size;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2),
        color: p.dark ? p.bgSecondary : p.activeFill,
        border: Border.all(color: p.gold.withValues(alpha: 0.65), width: 1.2),
        boxShadow: [
          BoxShadow(color: p.shadow, blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Center(
        child: Icon(glyph, size: height * 0.58, color: color),
      ),
    );
  }
}

/// Reminder state icon: gold bell when on, grey bell in a red
/// "prohibited" sign when off — as in the reference.
class NotifyIcon extends StatelessWidget {
  const NotifyIcon({super.key, required this.on, this.size = 30});
  final bool on;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (on) {
      return Icon(
        Icons.notifications_rounded,
        size: size,
        color: const Color(0xFFF2B01E),
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.notifications_rounded,
            size: size * 0.66,
            color: const Color(0xFFB7B2A6),
          ),
          Icon(Icons.block_rounded, size: size, color: const Color(0xFFE5484D)),
        ],
      ),
    );
  }
}

/// Thin gold double-line rosette (8-point star) with a number in the
/// middle — the surah/juz medallion of the redesigned Quran tab, and the
/// mini-player badge in the reader.
class RosetteNumber extends StatelessWidget {
  const RosetteNumber({super.key, required this.number, this.size = 46});
  final int number;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: Star8Painter(
              fill: Colors.transparent,
              stroke: p.gold,
              strokeWidth: 1.2,
            ),
          ),
          CustomPaint(
            size: Size(size * 0.72, size * 0.72),
            painter: Star8Painter(
              fill: Colors.transparent,
              stroke: p.gold.withValues(alpha: 0.6),
              strokeWidth: 1.0,
            ),
          ),
          Text(
            '$number',
            style: TextStyle(
              fontSize: size * 0.36,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Small-caps letterspaced section label ("NEXT PRAYER",
/// "CONTINUE READING").
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.align = TextAlign.start});
  final String text;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Text(
      text.toUpperCase(),
      textAlign: align,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.8,
        color: p.dark ? p.gold : p.emerald,
      ),
    );
  }
}

/// One of the solid quick buttons on Home (Quran / Prayer / Settings).
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Expanded(
      child: GlassCard(
        radius: 20,
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
        onTap: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: p.emerald),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small solid pill used for the Home feature chips
/// (Qibla, Tasbih, Duas, 99 Names, Khatma, Calendar).
class FeatureChip extends StatelessWidget {
  const FeatureChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return GlassCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19, color: p.gold),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Slim sub-screen header: solid back button + title + subtitle.
/// No background, no QUBA header block (removed by the owner's order).
class TitleRow extends StatelessWidget {
  const TitleRow({super.key, required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final heading = QubaFonts.heading(context);
    final serif = heading == QubaFonts.serif;
    // A faint girih lattice fades in behind the header from its top end.
    return QubaPatternBackdrop(
      clip: false,
      bleed: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: _row(context, p, heading, serif),
    );
  }

  Widget _row(
    BuildContext context,
    QubaPalette p,
    String? heading,
    bool serif,
  ) {
    return Row(
      children: [
        GlassCard(
          radius: 21,
          padding: const EdgeInsets.all(11),
          onTap: () => Navigator.of(context).maybePop(),
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: p.accent,
          ),
        ),
        const SizedBox(width: QubaSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: heading,
                  fontSize: serif ? 25 : 22,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  letterSpacing: serif ? 0 : -0.2,
                  color: p.ink,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: p.muted),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Solid search field.
class QubaSearchField extends StatelessWidget {
  const QubaSearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
  });
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return GlassCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        style: TextStyle(color: p.ink, fontSize: 15.5),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: p.muted),
          prefixIcon: Icon(Icons.search_rounded, color: p.muted),
          border: InputBorder.none,
        ),
      ),
    );
  }
}

/// Pointed Islamic-arch clip, as around the mosque thumbnail in the
/// Next Prayer card.
class ArchClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path();
    path.moveTo(0, h);
    path.lineTo(0, h * 0.34);
    path.cubicTo(0, h * 0.10, w * 0.26, h * 0.12, w * 0.5, 0);
    path.cubicTo(w * 0.74, h * 0.12, w, h * 0.10, w, h * 0.34);
    path.lineTo(w, h);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _ArchFillPainter extends CustomPainter {
  _ArchFillPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(ArchClipper().getClip(size), Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ArchFillPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// The six-row prayer schedule card from the reference: star medallion,
/// name, thin gold divider, bell toggle, time. The next prayer row gets
/// the emerald highlight and a dot. Shared by Home and Prayer screens.
class PrayerScheduleCard extends StatelessWidget {
  const PrayerScheduleCard({
    super.key,
    required this.entries,
    required this.nextName,
    required this.onToggle,
    this.onViewAll,
  });
  final List<PrayerEntry> entries;
  final String? nextName;
  final Future<void> Function(String name, bool enabled) onToggle;

  /// When set, the card shows a "Prayer Times  View All →" header.
  final VoidCallback? onViewAll;

  static const double _rowHeight = 48;

  Widget _header(BuildContext context, QubaPalette p) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          Icon(Icons.calendar_month_rounded, size: 22, color: p.emeraldDeep),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tr('prayer_times').toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.3,
                color: p.emeraldDeep,
              ),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onViewAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tr('view_all'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: p.emerald,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    rtl
                        ? Icons.arrow_back_rounded
                        : Icons.arrow_forward_rounded,
                    size: 22,
                    color: p.emerald,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return GlassCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      child: Column(
        children: [
          if (onViewAll != null) ...[
            _header(context, p),
            Divider(
              height: 1,
              thickness: 1,
              indent: 14,
              endIndent: 14,
              color: p.gold.withValues(alpha: 0.22),
            ),
          ],
          for (var i = 0; i < entries.length; i++) ...[
            _row(context, entries[i], entries[i].name == nextName),
            if (i != entries.length - 1)
              // No divider next to the highlighted row, as in the reference.
              if (entries[i].name != nextName &&
                  entries[i + 1].name != nextName)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 14,
                  endIndent: 14,
                  color: p.gold.withValues(alpha: 0.22),
                )
              else
                const SizedBox(height: 1),
          ],
        ],
      ),
    );
  }

  IconData _prayerIcon(String name) => switch (name) {
    'Fajr' => Icons.wb_twilight_rounded,
    'Sunrise' => Icons.wb_sunny_rounded,
    'Dhuhr' => Icons.wb_sunny_rounded,
    'Asr' => Icons.wb_sunny_rounded,
    'Maghrib' => Icons.wb_twilight_rounded,
    'Isha' => Icons.nightlight_round,
    _ => Icons.schedule_rounded,
  };

  Widget _row(BuildContext context, PrayerEntry e, bool isNext) {
    final p = QubaPalette.of(context);
    final notify = appState.prayerNotify[e.name] ?? false;
    final now = DateTime.now();
    final status = isNext
        ? tr('prayer_upcoming')
        : e.time.isBefore(now)
        ? tr('prayer_completed')
        : '—';
    final statusColor = isNext ? p.gold : p.muted;
    final showBells = onViewAll == null;
    final row = Row(
      children: [
        const SizedBox(width: 10),
        Icon(_prayerIcon(e.name), size: 20, color: isNext ? p.gold : p.emerald),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            trPrayer(e.name),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: isNext ? FontWeight.w800 : FontWeight.w500,
              color: p.ink,
            ),
          ),
        ),
        if (isNext) ...[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: p.ink, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
        ],
        SizedBox(
          width: 78,
          child: Text(
            PrayerService.formatTime(e.time),
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: isNext ? FontWeight.w800 : FontWeight.w500,
              color: p.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 68,
          child: Text(
            status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
              color: statusColor,
            ),
          ),
        ),
        if (showBells) ...[
          const SizedBox(width: 2),
          SizedBox(
            width: 36,
            height: 36,
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: NotifyIcon(on: notify, size: 24),
              tooltip: notify ? tr('reminder_on') : tr('reminder_off'),
              onPressed: () => onToggle(e.name, !notify),
            ),
          ),
        ] else
          const SizedBox(width: 10),
      ],
    );
    return Container(
      height: _rowHeight,
      decoration: isNext
          ? BoxDecoration(
              color: p.dark ? p.activeFill : const Color(0xFFF5EAD2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.gold.withValues(alpha: 0.45)),
            )
          : null,
      child: row,
    );
  }
}

/// An image clipped into a gold-bordered Islamic arch.
class ArchImage extends StatelessWidget {
  const ArchImage({
    super.key,
    required this.image,
    required this.width,
    required this.height,
  });
  final Widget image;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _ArchFillPainter(p.gold)),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(2.5),
              child: ClipPath(clipper: ArchClipper(), child: image),
            ),
          ),
        ],
      ),
    );
  }
}
