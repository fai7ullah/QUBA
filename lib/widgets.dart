import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'i18n.dart';
import 'prayer_service.dart';
import 'theme.dart';

/// Shared QUBA widgets — the liquid-glass design system.
/// Every screen is built from these so light/dark stay consistent.

/// Full-screen v4 background: a visible QUBA sunburst behind the
/// glass. Light mode uses mint/white rays with emerald/gold accent
/// rays; dark mode uses black/deep rays with emerald/white accents.
/// The eight-point star pattern gives the clear glass structure to
/// sit over in Flutter's BackdropFilter approximation.
class QubaBackground extends StatelessWidget {
  const QubaBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: p.dark
              ? const [Color(0xFF050505), Color(0xFF0A140E)]
              : const [Color(0xFFFDFEFD), Color(0xFFEAF7EF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: IgnorePointer(
                child: CustomPaint(painter: _V4SunburstPainter(dark: p.dark)),
              ),
            ),
          ),
          Positioned.fill(
            child: RepaintBoundary(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _V4StarPatternPainter(
                    color: p.dark
                        ? Colors.white.withValues(alpha: 0.35)
                        : QubaColors.emerald.withValues(alpha: 0.40),
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _V4SunburstPainter extends CustomPainter {
  const _V4SunburstPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, -size.height * 0.107);
    final radius = math.max(size.width, size.height) * 3.0;
    const rays = 36;
    final step = 2 * math.pi / rays;
    final paint = Paint()..style = PaintingStyle.fill;

    Path wedge(double a0, double a1) => Path()
      ..moveTo(center.dx, center.dy)
      ..lineTo(
        center.dx + radius * math.cos(a0),
        center.dy + radius * math.sin(a0),
      )
      ..lineTo(
        center.dx + radius * math.cos(a1),
        center.dy + radius * math.sin(a1),
      )
      ..close();

    for (var i = 0; i < rays; i++) {
      paint.color = dark
          ? (i.isEven ? const Color(0xFF050505) : const Color(0xFF0C2A1B))
          : (i.isEven ? const Color(0xFFC4EDD6) : const Color(0xFFF6FFF9));
      canvas.drawPath(wedge(i * step, (i + 1) * step), paint);
    }

    for (var i = 0; i < rays; i++) {
      if (i % 3 != 0 && i % 5 != 0) continue;
      final mid = i * step + step * 0.5;
      final half = step * (i % 3 == 0 ? 0.07 : 0.03);
      paint.color = i % 3 == 0
          ? (dark ? const Color(0xCC12B76A) : const Color(0xB30B5F3B))
          : (dark ? const Color(0x80FFFFFF) : const Color(0xCCD9B44A));
      canvas.drawPath(wedge(mid - half, mid + half), paint);
    }

    final glow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              (dark ? const Color(0x660B5F3B) : const Color(0x4D12B76A)),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.85, size.height * 0.39),
              radius: size.width * 0.67,
            ),
          );
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.39),
      size.width * 0.67,
      glow,
    );
    final glow2 = Paint()
      ..shader =
          RadialGradient(
            colors: [
              (dark ? const Color(0x660B5F3B) : const Color(0x4D12B76A)),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.10, size.height * 0.76),
              radius: size.width * 0.67,
            ),
          );
    canvas.drawCircle(
      Offset(size.width * 0.10, size.height * 0.76),
      size.width * 0.67,
      glow2,
    );
  }

  @override
  bool shouldRepaint(covariant _V4SunburstPainter oldDelegate) =>
      oldDelegate.dark != dark;
}

class _V4StarPatternPainter extends CustomPainter {
  const _V4StarPatternPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    const step = 58.0;
    for (double y = 36; y < size.height + step; y += step) {
      for (double x = 28; x < size.width + step; x += step) {
        final path = Path();
        for (var i = 0; i < 16; i++) {
          final a = math.pi * i / 8;
          final r = i.isEven ? 7.0 : 3.15;
          final px = x + math.cos(a) * r;
          final py = y + math.sin(a) * r;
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

  @override
  bool shouldRepaint(covariant _V4StarPatternPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _GlassRimPainter extends CustomPainter {
  const _GlassRimPainter({required this.radius, required this.dark});
  final double radius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final hairline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = dark ? const Color(0x59000000) : const Color(0x330B5F3B);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(radius)),
      hairline,
    );
    final rimRect = rect.deflate(1.4);
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xF2FFFFFF),
          Color(0x40FFFFFF),
          Color(0x40FFFFFF),
          Color(0xA6FFFFFF),
        ],
        stops: [0, 0.35, 0.65, 1],
      ).createShader(rimRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rimRect,
        Radius.circular(math.max(0, radius - 1.4)),
      ),
      rim,
    );
  }

  @override
  bool shouldRepaint(covariant _GlassRimPainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.dark != dark;
}

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.onTap,
    this.blur = 0,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    // v4 glass is clear, not frosted: major surfaces keep only a
    // whisper of backdrop smoothing so the sunburst stays sharp.
    final effectiveBlur = blur > 0 ? math.min(blur, 3.0) : 0.0;
    final glass = Stack(
      children: [
        // Clear v4 fill: only a few percent tint over the backdrop.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.white.withValues(alpha: p.dark ? 0.08 : 0.18),
                  p.cardFill,
                  Colors.white.withValues(alpha: p.dark ? 0.04 : 0.10),
                ],
                stops: const [0.0, 0.5, 1.0],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(radius),
            ),
          ),
        ),
        // Bright gradient rim, strongest top-left and bottom-right.
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _GlassRimPainter(radius: radius, dark: p.dark),
            ),
          ),
        ),
        // Diagonal sheen sweeping from the top-left corner.
        Positioned(
          top: 0,
          left: 0,
          width: 150,
          height: 90,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.topLeft,
                  radius: 1.1,
                  colors: [
                    Colors.white.withValues(alpha: p.dark ? 0.09 : 0.15),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Inner specular highlight along the top edge.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 40,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withValues(alpha: p.dark ? 0.09 : 0.15),
                    Colors.white.withValues(alpha: 0),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
        ),
        // Soft green reflection rising from the bottom edge.
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          height: 26,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF2E9E7B).withValues(alpha: 0),
                    const Color(0xFF2E9E7B)
                        .withValues(alpha: p.dark ? 0.05 : 0.04),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
        ),
        // Very light readability scrim behind the content only.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: p.dark
                      ? [
                          Colors.black.withValues(alpha: 0.12),
                          Colors.black.withValues(alpha: 0.04),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.12),
                          Colors.white.withValues(alpha: 0.04),
                        ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(radius),
              ),
            ),
          ),
        ),
        Padding(padding: padding, child: child),
      ],
    );
    final card = RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [
            BoxShadow(
              color: p.dark
                  ? p.shadow
                  : const Color(0xFF0B5F3B).withValues(alpha: 0.10),
              // List cards (no backdrop blur) get a cheaper shadow
              // so long scrolling lists stay smooth; major blurred
              // surfaces keep the deeper liquid-glass shadow.
              blurRadius: effectiveBlur > 0 ? 24 : 16,
              offset: Offset(0, effectiveBlur > 0 ? 12 : 5),
            ),
            const BoxShadow(
              color: Color(0x1A2E9E7B),
              blurRadius: 30,
              spreadRadius: -6,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: effectiveBlur > 0
              ? BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: effectiveBlur,
                    sigmaY: effectiveBlur,
                  ),
                  child: glass,
                )
              : glass,
        ),
      ),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: card,
      ),
    );
  }
}

/// Emerald gradient stops for glossy icon painting: bright at the
/// top, through the palette emerald, into the deep emerald — the
/// same green ramp the Next Prayer pill uses, lifted in dark mode so
/// icons stay luminous on the night surfaces.
List<Color> glossyGreen(QubaPalette p) => [
  p.dark ? const Color(0xFF8FE8B4) : const Color(0xFF3CCB76),
  p.emerald,
  p.dark ? QubaColors.emerald : p.emeraldDeep,
];

/// An icon painted with a vertical colour gradient (bright top,
/// deep bottom) instead of a flat tint — the glossy look of the
/// reference's glass bubbles. A single ShaderMask keeps the glyph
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

/// Small circular glass bubble for icon buttons: translucent fill,
/// fine bright border and a soft shadow, matching [GlassCard]
/// without any backdrop blur (cheap enough for rows of bubbles).
/// With [glow] it also casts a soft emerald halo.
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
        gradient: LinearGradient(
          colors: p.dark
              ? [
                  Colors.white.withValues(alpha: 0.10),
                  Colors.white.withValues(alpha: 0.04),
                ]
              : [
                  Colors.white.withValues(alpha: 0.22),
                  Colors.white.withValues(alpha: 0.08),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: p.dark
              ? Colors.white.withValues(alpha: 0.45)
              : Colors.white.withValues(alpha: 0.95),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
          if (glow)
            BoxShadow(
              color: p.emerald.withValues(alpha: p.dark ? 0.30 : 0.22),
              blurRadius: 16,
              spreadRadius: 1,
            ),
        ],
      ),
      child: Center(child: child),
    );
  }
}

/// Frosted-glass toggle switch (Umar's reference): a clear glossy
/// glass track with a bright rim; the thumb is a glass sphere with a
/// specular highlight, ringed in vibrant emerald with a soft glow
/// when on. Same tap target and semantics as a Material switch.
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
        onTap: enabled ? () => onChanged!(!value) : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: SizedBox(
            width: 56,
            height: 34,
            child: Stack(
              children: [
                // Glass track.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(17),
                      gradient: LinearGradient(
                        colors: value
                            ? [
                                p.emerald.withValues(alpha: 0.55),
                                p.emeraldDeep.withValues(alpha: 0.75),
                              ]
                            : [
                                Colors.white.withValues(
                                  alpha: p.dark ? 0.14 : 0.55,
                                ),
                                Colors.white.withValues(
                                  alpha: p.dark ? 0.05 : 0.30,
                                ),
                              ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(
                        color: value
                            ? p.emerald.withValues(alpha: 0.9)
                            : Colors.white.withValues(
                                alpha: p.dark ? 0.35 : 0.85,
                              ),
                        width: 1.2,
                      ),
                      boxShadow: [
                        if (value)
                          BoxShadow(
                            color: p.emerald.withValues(alpha: 0.45),
                            blurRadius: 12,
                            spreadRadius: 1,
                          ),
                      ],
                    ),
                  ),
                ),
                // Track specular sheen.
                Positioned(
                  top: 1,
                  left: 6,
                  right: 6,
                  height: 12,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.35),
                            Colors.white.withValues(alpha: 0),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                ),
                // Glass thumb sphere.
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
                        gradient: RadialGradient(
                          center: const Alignment(-0.35, -0.45),
                          colors: [
                            Colors.white.withValues(alpha: 0.95),
                            Colors.white.withValues(alpha: 0.55),
                            value
                                ? p.emerald.withValues(alpha: 0.65)
                                : Colors.white.withValues(alpha: 0.25),
                          ],
                          stops: const [0.0, 0.55, 1.0],
                        ),
                        border: Border.all(
                          color: value
                              ? p.emerald
                              : Colors.white.withValues(alpha: 0.8),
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
                      child: Align(
                        alignment: const Alignment(-0.35, -0.5),
                        child: Container(
                          width: 9,
                          height: 6,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            color: Colors.white.withValues(alpha: 0.85),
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
      ),
    );
  }
}

/// Brown paper background for the Quran reading pages — a subtle
/// printed-Juz-book feel: warm brown gradient with fine paper
/// speckles. Dark theme gets a deep brown page; light theme a cream
/// page. Text stays fully readable in both.
/// One segment in a [GlassSegmentedControl].
class GlassSegment<T> {
  const GlassSegment({required this.value, required this.label, this.icon});
  final T value;
  final String label;
  final IconData? icon;
}

/// v4 moving-lens segmented control for every tab-like selector.
/// Flutter cannot bend the backdrop like native AGSL, so this uses
/// the honest approximation: clear glass track, bright gradient rim,
/// a gliding lens bubble and magnified selected content.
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
      child: SizedBox(
        height: 46,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final itemW = constraints.maxWidth / segments.length;
            final isRtl = Directionality.of(context) == TextDirection.rtl;
            final visualIndex = isRtl
                ? segments.length - 1 - safeIndex
                : safeIndex;
            final lensW = itemW * 0.94;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(23),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: p.dark
                                ? [
                                    Colors.white.withValues(alpha: 0.06),
                                    Colors.white.withValues(alpha: 0.03),
                                  ]
                                : [
                                    Colors.white.withValues(alpha: 0.18),
                                    const Color(0xFFEAF7EF)
                                        .withValues(alpha: 0.12),
                                  ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(23),
                        ),
                        child: CustomPaint(
                          painter: _GlassRimPainter(radius: 23, dark: p.dark),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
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
                              borderRadius: BorderRadius.circular(23),
                              onTap: enabled
                                  ? () => onChanged!(segments[i].value)
                                  : null,
                              child: SizedBox(
                                height: 46,
                                child: i == safeIndex
                                    ? const SizedBox.expand()
                                    : Center(
                                        child: _segmentContent(
                                          segments[i],
                                          active: false,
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
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  left: visualIndex * itemW + (itemW - lensW) / 2,
                  top: -3,
                  width: lensW,
                  height: 52,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: RadialGradient(
                          center: const Alignment(-0.3, -0.45),
                          radius: 1.05,
                          colors: [
                            Colors.white.withValues(
                              alpha: p.dark ? 0.28 : 0.45,
                            ),
                            Colors.white.withValues(
                              alpha: p.dark ? 0.08 : 0.14,
                            ),
                            p.emerald.withValues(alpha: p.dark ? 0.14 : 0.06),
                          ],
                          stops: const [0, 0.6, 1],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(
                            alpha: p.dark ? 0.65 : 0.95,
                          ),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: p.emerald.withValues(
                              alpha: p.dark ? 0.30 : 0.18,
                            ),
                            blurRadius: 16,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Transform.scale(
                          scale: 1.08,
                          child: _segmentContent(
                            segments[safeIndex],
                            active: true,
                            p: p,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _segmentContent(
    GlassSegment<T> segment, {
    required bool active,
    required QubaPalette p,
  }) {
    final color = active ? (p.dark ? p.activeText : p.emerald) : p.muted;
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

/// Round frosted-glass medallion holding a coloured prayer icon (sun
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
  static const Color _green = Color(0xFF0B7A3B);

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
    // Prayer rows use the reference's wide oval glass bubble; other
    // uses (header, settings) keep the round medallion.
    final oval = prayer != null;
    final width = oval ? size * 1.5 : size;
    final height = oval ? size * 0.95 : size;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2),
        gradient: RadialGradient(
          center: const Alignment(-0.45, -0.55),
          colors: p.dark
              ? [const Color(0x4034D399), const Color(0x1A34D399)]
              : [Colors.white.withValues(alpha: 0.98), const Color(0xFFE2F2E8)],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: p.dark ? 0.3 : 0.95),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2E9E7B).withValues(alpha: 0.14),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(glyph, size: height * 0.58, color: color),
          // Glass specular dot.
          Positioned(
            top: height * 0.14,
            left: width * 0.2,
            child: IgnorePointer(
              child: Container(
                width: width * 0.2,
                height: height * 0.13,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: p.dark ? 0.25 : 0.75),
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
          ),
        ],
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
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 2.6,
        color: p.dark ? p.activeText : p.emerald,
      ),
    );
  }
}

/// One of the three glass quick buttons on Home (Quran / Prayer / Settings).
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

/// Small glass pill used for the Home feature chips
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

/// Slim sub-screen header: glass back button + title + subtitle.
/// No background, no QUBA header block (removed by the owner's order).
class TitleRow extends StatelessWidget {
  const TitleRow({super.key, required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Row(
      children: [
        GlassCard(
          radius: 20,
          padding: const EdgeInsets.all(8),
          onTap: () => Navigator.of(context).maybePop(),
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: p.emerald,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: TextStyle(fontSize: 13, color: p.muted)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Glass search field.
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
/// the mint-glass highlight and a dot. Shared by Home and Prayer screens.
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

  static const double _rowHeight = 58;

  Widget _header(BuildContext context, QubaPalette p) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          const PrayerMedallion(size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tr('prayer_times'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w600,
                color: p.emerald,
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
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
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
      radius: 34,
      blur: 20,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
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

  Widget _row(BuildContext context, PrayerEntry e, bool isNext) {
    final p = QubaPalette.of(context);
    final notify = appState.prayerNotify[e.name] ?? false;
    final textColor = isNext ? (p.dark ? p.activeText : p.emerald) : p.ink;
    // On Home (the reference layout) the panel shows only icon, name
    // and time; the reminder bells live on the full Prayer screen
    // (this same card without a View All header), so no reminder
    // control is lost — View All leads straight to them.
    final showBells = onViewAll == null;
    final row = Row(
      children: [
        const SizedBox(width: 12),
        PrayerMedallion(prayer: e.name, size: 44),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            trPrayer(e.name),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
              color: textColor,
            ),
          ),
        ),
        if (showBells) ...[
          Container(
            width: 1,
            height: 26,
            color: p.gold.withValues(alpha: 0.22),
          ),
          SizedBox(
            width: 58,
            height: 40,
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: NotifyIcon(on: notify, size: 28),
              tooltip: notify ? tr('reminder_on') : tr('reminder_off'),
              onPressed: () => onToggle(e.name, !notify),
            ),
          ),
        ],
        SizedBox(
          width: 92,
          child: Text(
            PrayerService.formatTime(e.time),
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17.5,
              fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
              color: textColor,
            ),
          ),
        ),
        const SizedBox(width: 16),
      ],
    );
    return Container(
      height: _rowHeight,
      decoration: isNext
          ? BoxDecoration(
              gradient: LinearGradient(
                colors: p.dark
                    ? [p.activeFill, p.activeFill]
                    : const [Color(0xFFDDF4E5), Color(0xFFCDEED8)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.circular(_rowHeight / 2),
              border: Border.all(
                color: p.dark
                    ? p.activeText.withValues(alpha: 0.4)
                    : Colors.white.withValues(alpha: 0.55),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2E9E7B).withValues(alpha: 0.12),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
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
