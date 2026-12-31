import 'package:flutter/material.dart';

import '../i18n.dart';
import '../quba_icons.dart';
import '../quba_ornaments.dart';
import '../theme.dart';
import '../widgets.dart';

/// Extras tab (Round 4, 2026-11-21): a bottom tab between Quran and
/// Settings. It holds every extra tool in one place — the six
/// everyday tools (Qibla, Tasbih, Duas, 99 Names, Khatma, Calendar) and
/// all Phase 2 features (Hadith, Tafsir, test mode, Ramadan, home
/// widget). Phase 2 features live here, never as their own bottom tabs.
///
/// LAYOUT (redesigned 2026-11-21, owner's words: "All the cards should
/// be one size and like in a list... It should be like a professional
/// good looking"): a clean vertical LIST of UNIFORM rows — every row
/// exactly the same height, same padding, same alignment. NO grid, NO
/// mixed sizes, NO featured rows. Each row: tinted icon in a fixed
/// 44x44 rounded square, title + one short description line, chevron.
/// Rows are grouped into sections (Everyday Tools / Study / More),
/// one GlassCard per section, thin dividers between rows.
///
/// Cloud sync was REMOVED (2026-11-21, owner's order) — there is no
/// sync tile anymore. Word-by-word is NOT listed: no licensed word
/// data exists to ship (phase 2, 2026-11-21 — see TRANSLATIONS.md).
/// Its screen, repository and i18n keys stay in the tree; restore the
/// row below (and the reader button) the moment a licensed
/// wordbyword.json lands.
///
/// Taps go through [onOpenFeature] with the same keys main.dart's
/// _featureScreen switch understands.
class ExtrasScreen extends StatelessWidget {
  const ExtrasScreen({super.key, required this.onOpenFeature});
  final void Function(String key) onOpenFeature;

  /// (icon, label key, description key, tint colour, feature key).
  /// One entry per row; every row renders identically.
  static const _rows = [
    // Everyday Tools
    (
      QubaGlyph.live,
      'live_haramain',
      'live_haramain_desc',
      Color(0xFFC9A45C),
      'live_haramain',
    ),
    (QubaGlyph.qibla, 'qibla', 'qibla_desc', Color(0xFF0B5F3B), 'qibla'),
    (QubaGlyph.tasbih, 'tasbih', 'tasbih_desc', Color(0xFFC9A45C), 'tasbih'),
    (QubaGlyph.duas, 'duas', 'duas_desc', Color(0xFFC9A45C), 'duas'),
    (QubaGlyph.names, 'names99', 'names99_desc', Color(0xFFC9A45C), 'names'),
    (QubaGlyph.khatma, 'khatma', 'khatma_desc', Color(0xFF064A32), 'khatma'),
    (
      QubaGlyph.calendar,
      'calendar',
      'calendar_desc',
      Color(0xFFC9A45C),
      'calendar',
    ),
    // Moon & Weather (2026-12-31): offline moon phase + live weather.
    (
      QubaGlyph.moon,
      'moon_weather',
      'moon_weather_desc',
      Color(0xFFC9A45C),
      'moon_weather',
    ),
    // Islamic events countdown (2026-12-11).
    (
      QubaGlyph.moon,
      'events_title',
      'events_desc',
      Color(0xFFC9A45C),
      'events',
    ),
    // Daily life (2026-12-07): fasting tracker, Zakat, nearby mosques.
    (
      QubaGlyph.fasting,
      'fasting',
      'fasting_desc',
      Color(0xFF064A32),
      'fasting',
    ),
    (QubaGlyph.zakat, 'zakat', 'zakat_desc', Color(0xFFC9A45C), 'zakat'),
    (
      QubaGlyph.mosques,
      'mosques',
      'mosques_desc',
      Color(0xFF0B5F3B),
      'mosques',
    ),
    (QubaGlyph.azkar, 'azkar', 'azkar_desc', Color(0xFF064A32), 'azkar'),
    (
      QubaGlyph.progress,
      'progress',
      'progress_desc',
      Color(0xFFC9A45C),
      'progress',
    ),
    (QubaGlyph.qaza, 'qaza', 'qaza_desc', Color(0xFF064A32), 'qaza'),
    // Study
    (QubaGlyph.hadith, 'hadith', 'hadith_desc', Color(0xFF064A32), 'hadith'),
    (QubaGlyph.tafsir, 'tafsir', 'tafsir_desc', Color(0xFF0B5F3B), 'tafsir'),
    // Word-by-word row hidden: no licensed word data (phase 2).
    // Restore when wordbyword.json ships:
    // (Icons.spellcheck_rounded, 'word_by_word', 'word_by_word_desc',
    //     Color(0xFF5D4037), 'wbw'),
    (
      QubaGlyph.testMode,
      'test_mode',
      'test_mode_desc',
      Color(0xFFC9A45C),
      'testmode',
    ),
    (QubaGlyph.hifz, 'hifz_mode', 'hifz_desc', Color(0xFF064A32), 'hifz'),
    // More
    (
      QubaGlyph.ramadan,
      'ramadan_mode',
      'ramadan_mode_desc',
      Color(0xFF064A32),
      'ramadan',
    ),
    (
      QubaGlyph.widget,
      'home_widget',
      'home_widget_desc',
      Color(0xFFC9A45C),
      'widget',
    ),
    (
      QubaGlyph.quran,
      'downloads_title',
      'downloads_desc',
      Color(0xFF0B5F3B),
      'downloads',
    ),
  ];

  /// Row index ranges per section (into [_rows]).
  static const _sections = [
    ('extras_everyday', 0, 15),
    ('extras_study', 15, 19),
    ('extras_more', 19, 22),
  ];

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return ListView(
      // NOT primary: see home_screen.dart — each tab owns its scroll
      // state instead of sharing the route's PrimaryScrollController.
      primary: false,
      // Same finite-page guard as Settings (vc32): a handful of
      // unequal children (one 13-row card beside 2-row ones) made
      // the sliver estimate maxScrollExtent at 2150 against a true
      // 952 at 360x804. Caching the whole static page keeps the
      // extent exact and nothing is disposed mid-scroll.
      cacheExtent: 20000,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        QubaPatternBackdrop(
          clip: false,
          bleed: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('extras'),
                style: TextStyle(
                  fontFamily: QubaFonts.heading(context),
                  fontSize: QubaFonts.isSerif(context) ? 31 : 27,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tr('extras_subtitle'),
                style: TextStyle(fontSize: 14, color: p.muted),
              ),
            ],
          ),
        ),
        for (final s in _sections) ...[
          const SizedBox(height: 22),
          SectionLabel(tr(s.$1)),
          const SizedBox(height: 8),
          GlassCard(
            radius: 22,
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
            child: Column(
              children: [
                for (var i = s.$2; i < s.$3; i++) ...[
                  if (i > s.$2)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: p.gold.withValues(alpha: 0.22),
                    ),
                  _row(context, _rows[i]),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// One uniform menu row: fixed 64px height, tinted 44x44 icon
  /// square, title + one-line description, chevron. Title and
  /// description ellipsize — long translations (e.g. Arabic) clip
  /// gracefully instead of overflowing or going vertical.
  Widget _row(
    BuildContext context,
    (QubaGlyph, String, String, Color, String) row,
  ) {
    final p = QubaPalette.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => onOpenFeature(row.$5),
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              GoldMedallionIcon(glyph: row.$1, size: 52, iconSize: 26),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(row.$2),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr(row.$3),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: p.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: p.muted),
            ],
          ),
        ),
      ),
    );
  }
}
