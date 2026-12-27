import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';

/// Tasbih counter: six phrases, a big circular tap area with a
/// progress ring, selectable targets (33 / 100 / custom), and
/// per-phrase lifetime totals kept in app state.
class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  /// (totals key, Arabic, transliteration)
  static const List<(String, String, String)> _phrases = [
    ('subhanallah', 'سُبْحَانَ اللهِ', 'SubhanAllah'),
    ('alhamdulillah', 'الْحَمْدُ لِلَّهِ', 'Alhamdulillah'),
    ('allahuakbar', 'اللهُ أَكْبَرُ', 'Allahu Akbar'),
    ('astaghfirullah', 'أَسْتَغْفِرُ اللهَ', 'Astaghfirullah'),
    ('lailahaillallah', 'لَا إِلَهَ إِلَّا اللهُ', 'La ilaha illallah'),
    (
      'subhanallahiwabihamdihi',
      'سُبْحَانَ اللهِ وَبِحَمْدِهِ',
      'SubhanAllahi wa bihamdihi',
    ),
  ];

  int _selected = 0;
  int _sessionCount = 0;
  bool _pressed = false;

  void _tap() {
    final target = appState.tasbihTarget;
    final next = _sessionCount + 1;
    if (next == target || next % 33 == 0) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    appState.addTasbihTotal(_phrases[_selected].$1, 1);
    setState(() => _sessionCount = next);
  }

  void _selectPhrase(int i) {
    if (i == _selected) return;
    setState(() {
      _selected = i;
      _sessionCount = 0;
    });
  }

  void _setTarget(int target) {
    appState.update(() => appState.tasbihTarget = target);
  }

  Future<void> _customTargetDialog() async {
    final p = QubaPalette.of(context);
    final controller = TextEditingController(text: '${appState.tasbihTarget}');
    final value = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bgSecondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(tr('custom_target')),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: tr('target_hint'),
            labelText: tr('count_label'),
          ),
          onSubmitted: (v) => Navigator.of(context).pop(int.tryParse(v.trim())),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(tr('cancel')),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(int.tryParse(controller.text.trim())),
            child: Text(tr('set')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null && value >= 1 && value <= 10000) {
      _setTarget(value);
    } else if (value != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('target_range_error'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);

    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: appState,
            builder: (context, _) {
              final target = appState.tasbihTarget;
              final progress = target > 0
                  ? (_sessionCount / target).clamp(0.0, 1.0)
                  : 0.0;
              final reached = _sessionCount >= target && target > 0;
              final phrase = _phrases[_selected];

              return SingleChildScrollView(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  QubaSpace.page,
                  QubaSpace.md,
                  QubaSpace.page,
                  QubaSpace.xxl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TitleRow(
                      title: tr('tasbih'),
                      subtitle: tr('dhikr_counter'),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _phrases.length; i++)
                          _chip(
                            p,
                            _phrases[i].$3,
                            i == _selected,
                            () => _selectPhrase(i),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // 3D bead ring: 33 polished beads, lit gold
                          // as the count advances (owner 2026-12-27).
                          SizedBox(
                            width: 276,
                            height: 276,
                            child: CustomPaint(
                              painter: _BeadRingPainter(
                                progress: progress,
                                reached: reached,
                                dark: p.dark,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: _tap,
                            onTapDown: (_) =>
                                setState(() => _pressed = true),
                            onTapUp: (_) =>
                                setState(() => _pressed = false),
                            onTapCancel: () =>
                                setState(() => _pressed = false),
                            child: AnimatedScale(
                              scale: _pressed ? 0.96 : 1,
                              duration: const Duration(milliseconds: 140),
                              curve: Curves.easeOutBack,
                              child: Container(
                              width: 232,
                              height: 232,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: p.cardFill,
                                border: Border.all(
                                  color: p.cardBorder,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: p.shadow,
                                    blurRadius: 18,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                    ),
                                    child: Text(
                                      phrase.$2,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily: 'AmiriQuran',
                                        fontSize: 27,
                                        height: 1.6,
                                        color: p.ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$_sessionCount',
                                    style: TextStyle(
                                      fontSize: 46,
                                      fontWeight: FontWeight.w800,
                                      color: p.accent,
                                    ),
                                  ),
                                  Text(
                                    reached
                                        ? tr('target_reached')
                                        : trf('of_target_tap', {'n': target}),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: reached ? p.gold : p.muted,
                                    ),
                                  ),
                                ],
                              ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _chip(p, '33', target == 33, () => _setTarget(33)),
                        const SizedBox(width: 8),
                        _chip(p, '100', target == 100, () => _setTarget(100)),
                        const SizedBox(width: 8),
                        _chip(
                          p,
                          target != 33 && target != 100
                              ? trf('custom_n', {'n': target})
                              : tr('custom'),
                          target != 33 && target != 100,
                          _customTargetDialog,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: TextButton.icon(
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                        label: Text(tr('reset_session')),
                        onPressed: _sessionCount == 0
                            ? null
                            : () => setState(() => _sessionCount = 0),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SectionLabel(tr('lifetime_totals')),
                    const SizedBox(height: 10),
                    GlassCard(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: [
                          for (var i = 0; i < _phrases.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                                color: p.gold.withValues(alpha: 0.25),
                              ),
                            ListTile(
                              leading: Icon(
                                Icons.fingerprint_rounded,
                                color: i == _selected ? p.accent : p.gold,
                              ),
                              title: Text(
                                _phrases[i].$3,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: p.ink,
                                ),
                              ),
                              subtitle: Text(
                                _phrases[i].$2,
                                textDirection: TextDirection.rtl,
                                style: const TextStyle(
                                  fontFamily: 'AmiriQuran',
                                  fontSize: 16,
                                ),
                              ),
                              trailing: Text(
                                '${appState.tasbihTotals[_phrases[i].$1] ?? 0}',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: p.accent,
                                ),
                              ),
                              onTap: () => _selectPhrase(i),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _chip(QubaPalette p, String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: selected ? p.activeFill : p.cardFill,
          border: Border.all(color: selected ? p.gold : p.cardBorder, width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: selected ? p.activeText : p.ink,
          ),
        ),
      ),
    );
  }
}

/// 33 polished 3D beads on a ring. Each bead is a radial-gradient
/// sphere with a specular highlight; beads light up gold as the
/// count advances toward the target. Static paint per count —
/// no animation loop, cheap on ordinary phones.
class _BeadRingPainter extends CustomPainter {
  const _BeadRingPainter({
    required this.progress,
    required this.reached,
    required this.dark,
  });
  final double progress;
  final bool reached;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    const beads = 33;
    final center = Offset(size.width / 2, size.height / 2);
    final ringR = size.width / 2 - 14;
    final lit = (progress * beads).round();
    for (var i = 0; i < beads; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / beads;
      final c = center + Offset(math.cos(a) * ringR, math.sin(a) * ringR);
      final isLit = reached || i < lit;
      final isNext = !reached && i == lit;
      final r = isNext ? 10.5 : 8.5;
      // Soft shadow under the bead.
      canvas.drawCircle(
        c + const Offset(0, 2.5),
        r,
        Paint()..color = Colors.black.withValues(alpha: dark ? 0.45 : 0.18),
      );
      // Sphere body.
      final body = isLit
          ? const [Color(0xFFF6E3B4), Color(0xFFC9A45C), Color(0xFF8F6E2E)]
          : dark
          ? const [Color(0xFF2A5A45), Color(0xFF123A2D), Color(0xFF081D15)]
          : const [Color(0xFFDCEFE4), Color(0xFF9CC8B2), Color(0xFF5E9478)];
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.45, -0.5),
            radius: 1.1,
            colors: body,
            stops: const [0, 0.55, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
      // Specular highlight.
      canvas.drawCircle(
        c + Offset(-r * 0.38, -r * 0.42),
        r * 0.30,
        Paint()..color = Colors.white.withValues(alpha: isLit ? 0.85 : 0.55),
      );
      if (isNext) {
        canvas.drawCircle(
          c,
          r + 2.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = QubaColors.gold.withValues(alpha: 0.9),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BeadRingPainter old) =>
      old.progress != progress || old.reached != reached || old.dark != dark;
}
