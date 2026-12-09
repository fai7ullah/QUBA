import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'i18n.dart';
import 'quba_ornaments.dart';
import 'theme.dart';
import 'widgets.dart';

/// "Feel" layer (2026-12-08): reduce-motion aware helpers, a palette
/// shimmer skeleton for loading states, a gentle one-shot fade-in, and
/// the reusable gold line-art [EmptyState].
///
/// Kept in its own file (instead of widgets.dart) so parallel design
/// work on the shared widgets file merges cleanly.

/// True when the user asked the OS to reduce motion / remove animations.
bool qubaReduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Haptic for toggles, bookmarks and segment/tab changes.
void qubaToggleHaptic() {
  HapticFeedback.selectionClick();
}

/// Slightly firmer haptic for "saving" actions (bookmark added etc.).
void qubaConfirmHaptic() {
  HapticFeedback.lightImpact();
}

// ---------------------------------------------------------------------------
// Fade-in
// ---------------------------------------------------------------------------

/// One-shot gentle fade + 8px rise when content first appears (e.g. the
/// verse list once the Quran has loaded). Instant under reduce motion.
class QubaFadeIn extends StatefulWidget {
  const QubaFadeIn({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 320),
    this.rise = 8,
  });
  final Widget child;
  final Duration duration;
  final double rise;

  @override
  State<QubaFadeIn> createState() => _QubaFadeInState();
}

class _QubaFadeInState extends State<QubaFadeIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _a = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (qubaReduceMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _a,
      child: AnimatedBuilder(
        animation: _a,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, (1 - _a.value) * widget.rise),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Cross-fades from a [skeleton] to the real [child] once [loading]
/// turns false (~280ms). Under reduce motion it swaps instantly.
class QubaLoadSwitcher extends StatelessWidget {
  const QubaLoadSwitcher({
    super.key,
    required this.loading,
    required this.skeleton,
    required this.child,
  });
  final bool loading;
  final Widget skeleton;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: qubaReduceMotion(context)
          ? Duration.zero
          : const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      child: KeyedSubtree(
        key: ValueKey<bool>(loading),
        child: loading ? skeleton : child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shimmer skeleton
// ---------------------------------------------------------------------------

/// Sweeps a soft champagne highlight across its [child]'s skeleton
/// shapes. One controller per shimmer group; static under reduce motion.
class QubaShimmer extends StatefulWidget {
  const QubaShimmer({super.key, required this.child});
  final Widget child;

  @override
  State<QubaShimmer> createState() => _QubaShimmerState();
}

class _QubaShimmerState extends State<QubaShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (qubaReduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    if (qubaReduceMotion(context)) return widget.child;
    final highlight = p.dark
        ? p.gold.withValues(alpha: 0.22)
        : Colors.white.withValues(alpha: 0.85);
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        // Slide a band from beyond the left edge to beyond the right.
        final t = Curves.easeInOutSine.transform(_c.value);
        final x = -1.6 + t * 3.2;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment(x - 0.6, -0.3),
            end: Alignment(x + 0.6, 0.3),
            colors: [
              highlight.withValues(alpha: 0),
              highlight,
              highlight.withValues(alpha: 0),
            ],
            stops: const [0.15, 0.5, 0.85],
          ).createShader(rect),
          child: child,
        );
      },
    );
  }
}

/// A single rounded placeholder bar in the palette's skeleton tone.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
    this.circle = false,
  });
  final double? width;
  final double height;
  final double radius;
  final bool circle;

  static Color tone(QubaPalette p) => p.dark
      ? Colors.white.withValues(alpha: 0.07)
      : p.gold.withValues(alpha: 0.14);

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Container(
      width: circle ? height : width,
      height: height,
      decoration: BoxDecoration(
        color: tone(p),
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
      ),
    );
  }
}

/// Which content a [QubaSkeleton] imitates.
enum SkeletonKind {
  /// Leading medallion + two text lines (surah / hadith / list rows).
  row,

  /// Right-aligned Arabic lines over a translation (verse cards).
  verse,

  /// A few paragraph lines (tafsir, article bodies).
  text,
}

/// A shimmering stack of skeleton cards shaped like the content that is
/// loading. Announced to screen readers as [label] (defaults to
/// "Loading…").
class QubaSkeleton extends StatelessWidget {
  const QubaSkeleton({
    super.key,
    this.kind = SkeletonKind.row,
    this.count = 4,
    this.label,
    this.padding = EdgeInsets.zero,
    this.scrollable = false,
  });
  final SkeletonKind kind;
  final int count;
  final String? label;
  final EdgeInsetsGeometry padding;

  /// Use when the skeleton fills an unbounded/Expanded area.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final cards = [
      for (var i = 0; i < count; i++) ...[
        if (i > 0) const SizedBox(height: 12),
        _card(i),
      ],
    ];
    final column = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: cards,
      ),
    );
    return Semantics(
      label: label ?? tr('feel_loading'),
      liveRegion: true,
      child: ExcludeSemantics(
        child: QubaShimmer(
          child: scrollable
              ? SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: column,
                )
              : column,
        ),
      ),
    );
  }

  Widget _card(int i) {
    // Vary line widths a little so the stack doesn't look stamped.
    final f = [0.92, 0.74, 0.84, 0.66][i % 4];
    switch (kind) {
      case SkeletonKind.row:
        return GlassCard(
          radius: 18,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const SkeletonBox(height: 40, circle: true),
              const SizedBox(width: 14),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: c.maxWidth * f * 0.7, height: 13),
                      const SizedBox(height: 9),
                      SkeletonBox(width: c.maxWidth * f * 0.45, height: 10),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      case SkeletonKind.verse:
        return GlassCard(
          radius: 20,
          padding: const EdgeInsets.all(18),
          child: LayoutBuilder(
            builder: (context, c) => Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SkeletonBox(width: c.maxWidth * f, height: 18),
                const SizedBox(height: 12),
                SkeletonBox(width: c.maxWidth * f * 0.62, height: 18),
                const SizedBox(height: 18),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SkeletonBox(width: c.maxWidth * 0.88, height: 10),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SkeletonBox(width: c.maxWidth * f * 0.6, height: 10),
                ),
              ],
            ),
          ),
        );
      case SkeletonKind.text:
        return GlassCard(
          radius: 20,
          padding: const EdgeInsets.all(18),
          child: LayoutBuilder(
            builder: (context, c) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: c.maxWidth * 0.4, height: 14),
                const SizedBox(height: 14),
                for (final w in [1.0, 0.96, f, 0.5]) ...[
                  SkeletonBox(width: c.maxWidth * w, height: 10),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        );
    }
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------

/// Calm empty-list placeholder: a thin gold line-art mosque arch (with
/// an optional glyph inside), a title, a one-line hint and an optional
/// emerald action button. Fades in gently.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.hint,
    this.icon,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.compact = false,
  });
  final String title;
  final String? hint;

  /// Glyph drawn inside the arch (gold). Optional.
  final IconData? icon;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  /// Smaller art and spacing, for bottom sheets and cards.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final artH = compact ? 92.0 : 128.0;
    final artW = artH * 0.82;
    return QubaFadeIn(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 24,
          vertical: compact ? 12 : 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              excludeSemantics: true,
              // A faint girih field behind the arch, fading out from its
              // centre, ties empty states to the app's pattern language.
              child: QubaPatternBackdrop(
                clip: false,
                fadeFrom: AlignmentDirectional.center,
                radius: 0.62,
                cell: compact ? 22 : 28,
                bleed: EdgeInsets.symmetric(
                  horizontal: artW * 0.55,
                  vertical: artH * 0.12,
                ),
                child: SizedBox(
                  width: artW,
                  height: artH,
                  child: CustomPaint(
                    painter: EmptyArchPainter(
                      gold: p.gold,
                      glow: p.dark ? p.gold.withValues(alpha: 0.08) : p.glowA,
                    ),
                    child: icon == null
                        ? null
                        : Padding(
                            padding: EdgeInsets.only(top: artH * 0.30),
                            child: Align(
                              alignment: Alignment.center,
                              child: Icon(
                                icon,
                                size: artH * 0.24,
                                color: p.gold.withValues(alpha: 0.9),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
            SizedBox(height: compact ? 12 : 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 16 : 18,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
            ),
            if (hint != null && hint!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.5, color: p.muted),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: compact ? 14 : 20),
              QubaPressable(
                onTap: onAction,
                child: FilledButton.icon(
                  icon: Icon(actionIcon ?? Icons.arrow_forward_rounded),
                  label: Text(
                    actionLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.emerald,
                    foregroundColor: p.onEmerald,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                  ),
                  onPressed: onAction,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Thin gold line illustration: a pointed (ogee-topped) mosque arch with
/// an inner arch, a crescent finial, a soft glow, and a ground line with
/// small diamond ends. Purely decorative.
class EmptyArchPainter extends CustomPainter {
  EmptyArchPainter({required this.gold, required this.glow});
  final Color gold;
  final Color glow;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = math.max(1.2, w / 80);

    // Soft glow behind the arch.
    canvas.drawCircle(
      Offset(w / 2, h * 0.55),
      w * 0.48,
      Paint()
        ..shader = RadialGradient(colors: [glow, glow.withValues(alpha: 0)])
            .createShader(
              Rect.fromCircle(
                center: Offset(w / 2, h * 0.55),
                radius: w * 0.48,
              ),
            ),
    );

    final line = Paint()
      ..color = gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    Path arch(double inset, double top) {
      final l = w * 0.14 + inset;
      final r = w * 0.86 - inset;
      final base = h * 0.90;
      final shoulder = h * 0.48 + inset * 0.4;
      final cx = w / 2;
      return Path()
        ..moveTo(l, base)
        ..lineTo(l, shoulder)
        ..cubicTo(
          l,
          shoulder - h * 0.20,
          cx - w * 0.06,
          top + h * 0.07,
          cx,
          top,
        )
        ..cubicTo(
          cx + w * 0.06,
          top + h * 0.07,
          r,
          shoulder - h * 0.20,
          r,
          shoulder,
        )
        ..lineTo(r, base);
    }

    canvas.drawPath(arch(0, h * 0.14), line);
    canvas.drawPath(
      arch(w * 0.09, h * 0.25),
      Paint()
        ..color = gold.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke * 0.8
        ..strokeCap = StrokeCap.round,
    );

    // Finial: short stem + crescent.
    final cx = w / 2;
    canvas.drawLine(Offset(cx, h * 0.14), Offset(cx, h * 0.08), line);
    final moonC = Offset(cx, h * 0.05);
    final moonR = w * 0.045;
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: moonC, radius: moonR)),
      Path()..addOval(
        Rect.fromCircle(
          center: moonC.translate(moonR * 0.45, -moonR * 0.2),
          radius: moonR * 0.85,
        ),
      ),
    );
    canvas.drawPath(crescent, Paint()..color = gold);

    // Ground line with diamond ends.
    final gy = h * 0.90;
    canvas.drawLine(Offset(w * 0.02, gy), Offset(w * 0.98, gy), line);
    for (final x in [w * 0.02, w * 0.98]) {
      final d = stroke * 2.2;
      canvas.drawPath(
        Path()
          ..moveTo(x, gy - d)
          ..lineTo(x + d, gy)
          ..lineTo(x, gy + d)
          ..lineTo(x - d, gy)
          ..close(),
        Paint()..color = gold,
      );
    }
  }

  @override
  bool shouldRepaint(covariant EmptyArchPainter old) =>
      old.gold != gold || old.glow != glow;
}
