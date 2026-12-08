import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../data.dart';
import '../i18n.dart';
import '../theme.dart';
import '../translation_data.dart';
import '../widgets.dart';

/// The three looks of a shareable verse card.
enum VerseCardStyle { light, emerald, dark }

/// Colours of one [VerseCardStyle]. Kept apart from [QubaPalette] on
/// purpose: the card is an exported image, so its look must NOT follow
/// the app's light/dark theme — the user picks it in the preview.
class _CardColors {
  const _CardColors({
    required this.bgTop,
    required this.bgBottom,
    required this.arabic,
    required this.body,
    required this.gold,
    required this.brand,
    required this.pattern,
    required this.refFill,
  });
  final Color bgTop;
  final Color bgBottom;
  final Color arabic;
  final Color body;
  final Color gold;
  final Color brand;
  final Color pattern;
  final Color refFill;

  static _CardColors of(VerseCardStyle s) {
    switch (s) {
      case VerseCardStyle.light:
        return const _CardColors(
          bgTop: Color(0xFFFFFDF8),
          bgBottom: Color(0xFFF3E7D3),
          arabic: QubaColors.inkText,
          body: Color(0xFF4F5248),
          gold: QubaColors.gold,
          brand: QubaColors.emerald,
          pattern: Color(0x16C9A45C),
          refFill: Color(0x1F075B43),
        );
      case VerseCardStyle.emerald:
        return const _CardColors(
          bgTop: Color(0xFF0B6B4F),
          bgBottom: QubaColors.emeraldDeep,
          arabic: Color(0xFFFFF8E8),
          body: Color(0xFFE9DFC6),
          gold: QubaColors.goldLight,
          brand: Color(0xFFFFF8E8),
          pattern: Color(0x1CE6CB8E),
          refFill: Color(0x26E6CB8E),
        );
      case VerseCardStyle.dark:
        return const _CardColors(
          bgTop: QubaColors.nightBgBottom,
          bgBottom: QubaColors.nightBgTop,
          arabic: QubaColors.nightText,
          body: QubaColors.nightMuted,
          gold: QubaColors.gold,
          brand: QubaColors.goldLight,
          pattern: Color(0x14C9A45C),
          refFill: Color(0x26C9A45C),
        );
    }
  }
}

/// A designed 4:5 verse card: framed background, the verse in the
/// active Quran font, the translation, the surah:ayah reference and a
/// small QUBA mark. Laid out at a fixed logical size ([width] x
/// [height]) so the exported PNG is identical on every phone; the
/// preview scales it down with a FittedBox.
///
/// The Arabic and translation strings are passed in from the Quran
/// data (never typed by hand) — see [showVerseCardPreview].
class VerseCard extends StatelessWidget {
  const VerseCard({
    super.key,
    required this.arabic,
    required this.translation,
    required this.reference,
    required this.style,
    this.arabicFont = 'AmiriQuran',
    this.translationRtl = false,
  });

  static const double width = 360;
  static const double height = 450;

  /// Export scale: 360 x 450 logical -> 1080 x 1350 px (Instagram 4:5).
  static const double pixelRatio = 3;

  static const String logoAsset = 'assets/images/quba_logo_small.png';

  final String arabic;
  final String translation;
  final String reference;
  final VerseCardStyle style;
  final String arabicFont;
  final bool translationRtl;

  static const double _padH = 34;
  static const double _textWidth = width - 2 * _padH;

  TextStyle _arabicStyle(_CardColors c, double size) => TextStyle(
    fontFamily: arabicFont,
    fontSize: size,
    height: 1.85,
    color: c.arabic,
  );

  TextStyle _bodyStyle(_CardColors c, double size) => TextStyle(
    fontSize: size,
    height: 1.45,
    color: c.body,
    fontStyle: translationRtl ? FontStyle.normal : FontStyle.italic,
  );

  double _measure(String text, TextStyle style, TextDirection dir) {
    if (text.isEmpty) return 0;
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: dir,
      textAlign: TextAlign.center,
    )..layout(maxWidth: _textWidth);
    final h = tp.height;
    tp.dispose();
    return h;
  }

  /// Gap between the Arabic and the translation (incl. the mini divider).
  static const double _gap = 26;
  static const double _minBody = 8.5;

  /// Picks (Arabic size, translation size, translation max lines) so the
  /// text block fits [maxHeight] at full width:
  /// 1. scale both down together;
  /// 2. for very long verses keep the Arabic COMPLETE and shorten only
  ///    the translation with an ellipsis (it stays in the text share);
  /// 3. as a last resort drop the translation (maxLines 0).
  /// The Quran text itself is never truncated; a FittedBox in [build]
  /// is the final guard.
  (double, double, int?) _fitSizes(_CardColors c, double maxHeight) {
    final bodyDir = translationRtl ? TextDirection.rtl : TextDirection.ltr;
    double arabicH(double size) =>
        _measure(arabic, _arabicStyle(c, size), TextDirection.rtl);
    for (var s = 1.3; s >= 0.5; s -= 0.04) {
      final a = 24 * s;
      final b = math.max(_minBody, 12.5 * math.min(1.0, s + 0.12));
      final total =
          arabicH(a) +
          (translation.isEmpty
              ? 0
              : _gap + _measure(translation, _bodyStyle(c, b), bodyDir));
      if (total <= maxHeight) return (a, b, null);
    }
    if (translation.isNotEmpty) {
      const line = _minBody * 1.45;
      for (var a = 12.0; a >= 8; a -= 0.5) {
        final room = maxHeight - arabicH(a) - _gap;
        final lines = (room / line).floor();
        if (lines >= 3) return (a, _minBody, lines);
      }
    }
    var a = 12.0;
    while (a > 6 && arabicH(a) > maxHeight) {
      a -= 0.5;
    }
    return (a, _minBody, 0);
  }

  @override
  Widget build(BuildContext context) {
    final c = _CardColors.of(style);
    return MediaQuery.withNoTextScaling(
      child: Directionality(
        textDirection: TextDirection.ltr,
        // Own text style so the card renders the same in any host (no
        // inherited theme fonts, no debug underline outside a Material).
        child: DefaultTextStyle(
          style: TextStyle(
            fontSize: 14,
            color: c.body,
            decoration: TextDecoration.none,
          ),
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              children: [
                // Background + faint 8-point-star lattice.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [c.bgTop, c.bgBottom],
                      ),
                    ),
                    child: CustomPaint(
                      painter: GeometricPatternPainter(
                        color: c.pattern,
                        step: 44,
                      ),
                    ),
                  ),
                ),
                // Soft centre glow so the text sits on a calmer field.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        radius: 0.75,
                        colors: [
                          c.bgTop.withValues(alpha: 0.85),
                          c.bgTop.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
                // Double gold frame.
                Positioned.fill(
                  left: 12,
                  top: 12,
                  right: 12,
                  bottom: 12,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.gold, width: 1.6),
                    ),
                  ),
                ),
                Positioned.fill(
                  left: 18,
                  top: 18,
                  right: 18,
                  bottom: 18,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: c.gold.withValues(alpha: 0.45),
                        width: 0.6,
                      ),
                    ),
                  ),
                ),
                for (final a in const [
                  Alignment.topLeft,
                  Alignment.topRight,
                  Alignment.bottomLeft,
                  Alignment.bottomRight,
                ])
                  Align(
                    alignment: a,
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: SizedBox(
                        width: 11,
                        height: 11,
                        child: CustomPaint(painter: Star8Painter(fill: c.gold)),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(_padH, 34, _padH, 30),
                  child: Column(
                    children: [
                      _ornament(c),
                      const SizedBox(height: 14),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final (aSize, bSize, bLines) = _fitSizes(
                              c,
                              box.maxHeight,
                            );
                            final showBody =
                                translation.isNotEmpty && bLines != 0;
                            return Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SizedBox(
                                  width: _textWidth,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        arabic,
                                        textAlign: TextAlign.center,
                                        textDirection: TextDirection.rtl,
                                        style: _arabicStyle(c, aSize),
                                      ),
                                      if (showBody) ...[
                                        const SizedBox(height: 10),
                                        _miniDivider(c),
                                        const SizedBox(height: 12),
                                        Text(
                                          translation,
                                          maxLines: bLines,
                                          overflow: bLines == null
                                              ? null
                                              : TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          textDirection: translationRtl
                                              ? TextDirection.rtl
                                              : TextDirection.ltr,
                                          style: _bodyStyle(c, bSize),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: c.refFill,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: c.gold.withValues(alpha: 0.6),
                            width: 0.7,
                          ),
                        ),
                        child: Text(
                          reference,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: c.brand,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: Image.asset(
                              logoAsset,
                              width: 20,
                              height: 20,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            'QUBA',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 3,
                              color: c.brand,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _ornament(_CardColors c) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(width: 60, height: 0.8, color: c.gold),
        const SizedBox(width: 8),
        SizedBox(
          width: 14,
          height: 14,
          child: CustomPaint(
            painter: Star8Painter(
              fill: c.gold.withValues(alpha: 0.25),
              stroke: c.gold,
              strokeWidth: 0.9,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(width: 60, height: 0.8, color: c.gold),
      ],
    );
  }

  Widget _miniDivider(_CardColors c) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(width: 26, height: 0.7, color: c.gold.withValues(alpha: 0.7)),
        const SizedBox(width: 5),
        Container(
          width: 4,
          height: 4,
          decoration: BoxDecoration(color: c.gold, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Container(width: 26, height: 0.7, color: c.gold.withValues(alpha: 0.7)),
      ],
    );
  }
}

/// Opens the "Share as image" preview for one verse: the designed card,
/// a choice of three styles and a Share button. Arabic comes from
/// [QuranRepository.arabicText] (active Mushaf style and font), the
/// translation from the user's chosen translation (the bundled English
/// when none is chosen).
Future<void> showVerseCardPreview(
  BuildContext context,
  int surah,
  int ayah,
) async {
  final repo = QuranRepository.instance;
  if (!repo.loaded) return;
  final s = repo.surah(surah);
  if (ayah < 1 || ayah > s.ayahs.length) return;
  final arabic = repo.arabicText(surah, ayah).trim();
  final shown = TranslationRepository.instance.textFor(
    appState.translationId,
    surah,
    ayah,
  );
  final english = s.ayahs[ayah - 1].english;
  final translation = (shown ?? english).trim();
  final rtl =
      shown != null &&
      TranslationRepository.instance.isRtl(appState.translationId);
  final reference = '${s.nameEnglish} · $surah:$ayah';
  final fallbackText =
      '$arabic\n\n"$translation"\n— ${s.nameEnglish} $surah:$ayah';
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _VerseCardSheet(
      arabic: arabic,
      translation: translation,
      reference: reference,
      fallbackText: fallbackText,
      arabicFont: repo.arabicFontFamily,
      translationRtl: rtl,
    ),
  );
}

class _VerseCardSheet extends StatefulWidget {
  const _VerseCardSheet({
    required this.arabic,
    required this.translation,
    required this.reference,
    required this.fallbackText,
    required this.arabicFont,
    required this.translationRtl,
  });
  final String arabic;
  final String translation;
  final String reference;
  final String fallbackText;
  final String arabicFont;
  final bool translationRtl;

  @override
  State<_VerseCardSheet> createState() => _VerseCardSheetState();
}

class _VerseCardSheetState extends State<_VerseCardSheet> {
  final GlobalKey _boundaryKey = GlobalKey();
  VerseCardStyle? _picked;
  bool _busy = false;

  /// Until the user picks one, the card follows the app theme.
  VerseCardStyle get _style =>
      _picked ??
      (QubaPalette.of(context).dark
          ? VerseCardStyle.dark
          : VerseCardStyle.light);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    unawaited(precacheImage(const AssetImage(VerseCard.logoAsset), context));
  }

  /// RepaintBoundary -> PNG bytes at [VerseCard.pixelRatio].
  Future<Uint8List?> _capture() async {
    try {
      await precacheImage(const AssetImage(VerseCard.logoAsset), context);
      await WidgetsBinding.instance.endOfFrame;
      final obj = _boundaryKey.currentContext?.findRenderObject();
      if (obj is! RenderRepaintBoundary) return null;
      if (obj.debugNeedsPaint) {
        await WidgetsBinding.instance.endOfFrame;
      }
      final image = await obj.toImage(pixelRatio: VerseCard.pixelRatio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    final bytes = await _capture();
    var shared = false;
    if (bytes != null) {
      try {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/quba_verse_${_style.name}.png');
        await file.writeAsBytes(bytes, flush: true);
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: 'image/png')],
            text: widget.fallbackText,
          ),
        );
        shared = true;
      } catch (_) {
        // fall through to the plain-text share
      }
    }
    if (!shared) {
      try {
        await SharePlus.instance.share(ShareParams(text: widget.fallbackText));
      } catch (_) {}
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final media = MediaQuery.of(context);
    final maxPreviewH = media.size.height * 0.52;
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: p.bgSecondary,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: p.cardBorder)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.muted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              tr('share_card_title'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxPreviewH),
              child: AspectRatio(
                aspectRatio: VerseCard.width / VerseCard.height,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: p.shadow,
                        blurRadius: 18,
                        spreadRadius: -4,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: FittedBox(
                      child: RepaintBoundary(
                        key: _boundaryKey,
                        child: VerseCard(
                          arabic: widget.arabic,
                          translation: widget.translation,
                          reference: widget.reference,
                          style: _style,
                          arabicFont: widget.arabicFont,
                          translationRtl: widget.translationRtl,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                for (final st in VerseCardStyle.values)
                  Expanded(child: _styleChip(p, st)),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : _share,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    )
                  : const Icon(Icons.ios_share_rounded),
              label: Text(
                tr('share_card_share'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _styleChip(QubaPalette p, VerseCardStyle st) {
    final c = _CardColors.of(st);
    final selected = st == _style;
    final label = switch (st) {
      VerseCardStyle.light => tr('share_style_light'),
      VerseCardStyle.emerald => tr('share_style_emerald'),
      VerseCardStyle.dark => tr('share_style_dark'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _busy
              ? null
              : () {
                  qubaHaptic();
                  setState(() => _picked = st);
                },
          child: AnimatedContainer(
            duration: QubaMotion.fast,
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
            decoration: BoxDecoration(
              color: selected ? p.activeFill : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? p.gold : p.cardBorder,
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [c.bgTop, c.bgBottom],
                    ),
                    border: Border.all(color: c.gold, width: 1.4),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? p.activeText : p.ink,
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
