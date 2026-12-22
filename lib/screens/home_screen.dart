import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../hadith/hadith_repo.dart';
import '../i18n.dart';
import '../islamic_events.dart';
import '../prayer_calc.dart';
import '../prayer_service.dart';
import '../quba_icons.dart';
import '../quba_ornaments.dart';
import '../rate_service.dart';
import '../theme.dart';
import '../translation_data.dart';
import '../verse_of_day.dart';
import '../widgets.dart';
import '../widgets/verse_share_sheet.dart';
import 'events_screen.dart';

/// Home — QUBA header, Next Prayer card, gold divider, prayer
/// schedule, Continue Reading. Feature chips and the daily card follow
/// below the fold.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onGoTab,
    required this.onOpenReader,
    required this.onOpenFeature,
    required this.onOpenPrayer,
    this.isActive = true,
  });
  final void Function(int tab) onGoTab;
  final void Function(int surah, int ayah) onOpenReader;
  final void Function(String key) onOpenFeature;

  /// Opens the full Prayer screen (the Next Prayer card and the
  /// Prayer Times "View All" both lead there; Prayer has no tab in
  /// the four-tab bar).
  final VoidCallback onOpenPrayer;

  /// Whether Home is the visible tab. The one-second clock ticker only
  /// runs while it is: rebuilding this subtree behind another tab made
  /// scrolling there stutter (Settings lag, 2026-12-11).
  final bool isActive;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _ticker;
  Timer? _ratingTimer;
  Future<void>? _hadithFuture;
  String? _hadithFutureLang;

  @override
  void initState() {
    super.initState();
    _syncTicker();
    // After a real achievement (7-day streak) ask once, politely, for a
    // rating — a few seconds after launch, never over the first frame.
    _ratingTimer = Timer(const Duration(seconds: 4), _maybeAskRating);
  }

  @override
  void didUpdateWidget(HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) _syncTicker();
  }

  /// Start the clock ticker only while Home is the visible tab.
  void _syncTicker() {
    if (widget.isActive) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
        setState(() {});
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<void> _maybeAskRating() async {
    if (!mounted || !appState.shouldAskForRating) return;
    appState.noteRatingAsked();
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('rate_title')),
        content: Text(tr('rate_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('rate_later')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('rate_now')),
          ),
        ],
      ),
    );
    if (yes == true) {
      appState.noteRated();
      await RateService.requestReview();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _ratingTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final now = DateTime.now();
        final next = PrayerService.nextPrayer(now, appState);
        final today = PrayerService.dayList(now, appState);
        final isTodayNext =
            next.time.day == now.day &&
            next.time.month == now.month &&
            next.time.year == now.year;
        final bottomInset = MediaQuery.of(context).padding.bottom;
        final sections = <Widget>[
          _greeting(context, now),
          _nextPrayerCard(context, next, now, today),
          _prayerPills(context, today, isTodayNext ? next.name : null),
          _continueReadingCard(context),
          _dailyGoalCard(context),
          _verseOfDayCard(context, now),
          // Owner 2026-12-22: big card, but a little down the page —
          // after Continue Reading / Daily Goal / Verse of the Day,
          // not directly below the prayer card.
          _liveHaramainCard(context),
          _eventsCard(context, now),
          _shortcuts(context),
          _hadithCategories(context),
        ];
        return ListView(
          // NOT primary: all tab ListViews live in one IndexedStack in
          // the Shell; each tab owns its scroll state (2026-11-21 fix).
          primary: false,
          padding: EdgeInsetsDirectional.fromSTEB(
            QubaSpace.page,
            QubaSpace.lg,
            QubaSpace.page,
            QubaSpace.xxl + bottomInset,
          ),
          children: [
            for (var i = 0; i < sections.length; i++) ...[
              if (i > 0) SizedBox(height: i == 1 ? QubaSpace.lg : QubaSpace.xl),
              QubaEntrance(index: i, child: sections[i]),
            ],
          ],
        );
      },
    );
  }

  /// Greeting + Hijri date line, with a small round settings action.
  /// (No QUBA header block — removed at the owner's order.)
  Widget _greeting(BuildContext context, DateTime now) {
    final p = QubaPalette.of(context);
    final loc = MaterialLocalizations.of(context);
    final gregorian = loc.formatMediumDate(now);
    final heading = QubaFonts.heading(context);
    final serif = heading == QubaFonts.serif;
    return QubaPatternBackdrop(
      clip: false,
      bleed: const EdgeInsets.fromLTRB(
        QubaSpace.page,
        QubaSpace.lg,
        QubaSpace.page,
        QubaSpace.sm,
      ),
      child: _greetingRow(context, p, now, gregorian, heading, serif),
    );
  }

  Widget _greetingRow(
    BuildContext context,
    QubaPalette p,
    DateTime now,
    String gregorian,
    String? heading,
    bool serif,
  ) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('greeting'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: heading,
                  fontSize: serif ? 30 : 26,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: serif ? 0 : -0.3,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: QubaSpace.xs),
              Row(
                children: [
                  QubaIcon(QubaGlyph.moon, size: 16, color: p.gold),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '${PrayerService.hijriString(now)}  ·  $gregorian',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: p.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: QubaSpace.md),
        GlassCard(
          key: const ValueKey('home-settings-button'),
          radius: 22,
          padding: const EdgeInsets.all(10),
          onTap: () => widget.onGoTab(4),
          child: QubaIcon(QubaGlyph.settings, size: 22, color: p.accent),
        ),
      ],
    );
  }

  /// Fraction of the current prayer interval already elapsed (0..1),
  /// for the gold progress arc on the Next Prayer card.
  double _intervalProgress(
    PrayerEntry next,
    DateTime now,
    List<PrayerEntry> today,
  ) {
    DateTime? prev;
    for (final e in today) {
      if (!e.time.isAfter(now)) prev = e.time;
    }
    prev ??= PrayerService.dayList(
      now.subtract(const Duration(days: 1)),
      appState,
    ).last.time;
    final total = next.time.difference(prev).inSeconds;
    if (total <= 0) return 0;
    return (now.difference(prev).inSeconds / total).clamp(0.0, 1.0).toDouble();
  }

  Widget _nextPrayerCard(
    BuildContext context,
    PrayerEntry next,
    DateTime now,
    List<PrayerEntry> today,
  ) {
    final p = QubaPalette.of(context);
    var countdown = next.time.difference(now);
    if (countdown.isNegative) countdown = Duration.zero;
    final progress = _intervalProgress(next, now, today);
    const goldLight = QubaColors.goldLight;
    final r = BorderRadius.circular(QubaRadius.xl);
    return QubaPressable(
      onTap: widget.onOpenPrayer,
      haptic: false,
      child: Container(
        key: const ValueKey('home-next-prayer-card'),
        decoration: BoxDecoration(
          borderRadius: r,
          boxShadow: [
            BoxShadow(
              color: p.dark
                  ? Colors.black.withValues(alpha: 0.5)
                  : QubaColors.emerald.withValues(alpha: 0.28),
              blurRadius: 30,
              spreadRadius: -6,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: r,
          child: Material(
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: r,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: p.dark
                      ? const [Color(0xFF0F3D2E), Color(0xFF082219)]
                      : const [Color(0xFF0A6E51), Color(0xFF05432F)],
                ),
              ),
              child: InkWell(
                borderRadius: r,
                splashColor: goldLight.withValues(alpha: 0.12),
                onTap: () {
                  qubaHaptic();
                  widget.onOpenPrayer();
                },
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          foregroundPainter: QubaGoldBorderPainter(
                            dark: p.dark,
                            radius: QubaRadius.xl,
                          ),
                        ),
                      ),
                    ),
                    // Faint 8-point-star pattern + soft top highlight.
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: GeometricPatternPainter(
                            color: goldLight.withValues(alpha: 0.08),
                            step: 46,
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: const Alignment(0.9, -1.1),
                              radius: 1.1,
                              colors: [
                                goldLight.withValues(alpha: 0.22),
                                goldLight.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        QubaSpace.xl,
                        QubaSpace.xl,
                        QubaSpace.lg,
                        QubaSpace.xl,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('next_prayer').toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.8,
                                    color: goldLight,
                                  ),
                                ),
                                const SizedBox(height: QubaSpace.sm),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    trPrayer(next.name),
                                    maxLines: 1,
                                    style: const TextStyle(
                                      fontSize: 34,
                                      height: 1.05,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.5,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: QubaSpace.xs),
                                Text(
                                  PrayerService.formatTime(next.time),
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.78),
                                  ),
                                ),
                                const SizedBox(height: QubaSpace.lg),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    '${tr('in')} ${PrayerService.formatCountdownLong(countdown)}',
                                    maxLines: 1,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w600,
                                      color: goldLight,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: QubaSpace.md),
                          SizedBox(
                            width: 104,
                            height: 104,
                            child: CustomPaint(
                              painter: _ProgressArcPainter(
                                progress: progress,
                                track: Colors.white.withValues(alpha: 0.14),
                                color: goldLight,
                              ),
                              child: Center(
                                child: Container(
                                  width: 70,
                                  height: 70,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.08),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.16,
                                      ),
                                    ),
                                  ),
                                  child: Icon(
                                    prayerIcon(next.name),
                                    size: 30,
                                    color: goldLight,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Five prayer pills (Fajr, Dhuhr, Asr, Maghrib, Isha); the next one
  /// is highlighted. Tapping any pill opens the full Prayer screen.
  Widget _prayerPills(
    BuildContext context,
    List<PrayerEntry> today,
    String? nextName,
  ) {
    final p = QubaPalette.of(context);
    final five = today.where((e) => e.name != 'Sunrise').toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          context,
          tr('prayer_times'),
          action: tr('view_all'),
          onAction: widget.onOpenPrayer,
        ),
        const SizedBox(height: QubaSpace.md),
        GlassCard(
          key: const ValueKey('home-prayer-pills'),
          radius: QubaRadius.lg,
          padding: const EdgeInsets.all(6),
          onTap: widget.onOpenPrayer,
          child: Row(
            children: [
              for (final e in five)
                Expanded(child: _pill(p, e, e.name == nextName)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pill(QubaPalette p, PrayerEntry e, bool active) {
    final fg = active ? Colors.white : p.ink;
    return AnimatedContainer(
      duration: QubaMotion.medium,
      curve: QubaMotion.curve,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: QubaSpace.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(QubaRadius.md),
        gradient: active
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: p.dark
                    ? const [Color(0xFF1C5A44), Color(0xFF0F3A2C)]
                    : const [Color(0xFF0A6E51), Color(0xFF075B43)],
              )
            : null,
        border: active
            ? Border.all(color: p.gold.withValues(alpha: 0.6))
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            prayerIcon(e.name),
            size: 18,
            color: active ? QubaColors.goldLight : p.gold,
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              trPrayer(e.name),
              maxLines: 1,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                color: fg,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              PrayerService.formatTime(e.time),
              maxLines: 1,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: active ? Colors.white.withValues(alpha: 0.85) : p.muted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(
    BuildContext context,
    String title, {
    String? action,
    VoidCallback? onAction,
  }) {
    final p = QubaPalette.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: QubaFonts.heading(context),
              fontSize: QubaFonts.isSerif(context) ? 21 : 18,
              fontWeight: FontWeight.w700,
              letterSpacing: QubaFonts.isSerif(context) ? 0 : -0.1,
              color: p.ink,
            ),
          ),
        ),
        if (action != null)
          InkWell(
            borderRadius: BorderRadius.circular(QubaRadius.sm),
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: QubaSpace.sm,
                vertical: QubaSpace.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    action,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: p.accent,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.chevron_right_rounded, size: 20, color: p.accent),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _continueReadingCard(BuildContext context) {
    final p = QubaPalette.of(context);
    final repo = QuranRepository.instance;
    final hasPlace =
        appState.lastReadSurah >= 1 && appState.lastReadSurah <= 114;
    final surah = repo.loaded && hasPlace
        ? repo.surah(appState.lastReadSurah)
        : null;
    final progress = surah == null
        ? 0.0
        : (appState.lastReadAyah / surah.ayahCount).clamp(0.0, 1.0).toDouble();
    final pct = (progress * 100).round();
    final verseLine = surah == null
        ? null
        : trf('verse_of', {
            'n': appState.lastReadAyah,
            'total': surah.ayahCount,
          });
    void open() => widget.onOpenReader(
      hasPlace ? appState.lastReadSurah : 1,
      hasPlace ? appState.lastReadAyah : 1,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(context, tr('continue_reading')),
        const SizedBox(height: QubaSpace.md),
        GlassCard(
          key: const ValueKey('home-continue-reading'),
          radius: QubaRadius.lg,
          padding: const EdgeInsets.all(QubaSpace.lg),
          onTap: open,
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(QubaRadius.md),
                  color: p.activeFill,
                  border: Border.all(color: p.gold.withValues(alpha: 0.4)),
                ),
                child: Center(
                  child: QubaIcon(QubaGlyph.quran, size: 28, color: p.accent),
                ),
              ),
              const SizedBox(width: QubaSpace.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      surah?.nameEnglish ?? tr('start_fatihah'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                    if (verseLine != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        verseLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: p.muted),
                      ),
                    ],
                    const SizedBox(height: QubaSpace.md),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 5,
                              backgroundColor: p.dark
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : const Color(0xFFEADFCB),
                              color: p.gold,
                            ),
                          ),
                        ),
                        const SizedBox(width: QubaSpace.sm),
                        Text(
                          surah == null
                              ? '$pct%'
                              : '${appState.lastReadAyah} / ${surah.ayahCount} • $pct%',
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: p.muted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: QubaSpace.md),
              Semantics(
                button: true,
                label: tr('continue'),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF0A6E51), Color(0xFF05432F)],
                    ),
                    border: Border.all(color: p.gold.withValues(alpha: 0.6)),
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    size: 24,
                    color: QubaColors.goldLight,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Daily reading goal: today's verses vs the goal on a small gold
  /// ring, plus the current goal streak. Opens Progress (goal, streaks,
  /// memorisation).
  Widget _dailyGoalCard(BuildContext context) {
    final p = QubaPalette.of(context);
    final read = appState.ayahsReadTodayCount;
    final goal = appState.dailyGoalAyahs;
    final met = appState.goalMetToday;
    final streak = appState.goalStreak;
    return GlassCard(
      key: const ValueKey('home-daily-goal'),
      radius: QubaRadius.lg,
      padding: const EdgeInsets.all(QubaSpace.lg),
      onTap: () => widget.onOpenFeature('progress'),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: CustomPaint(
              painter: _ProgressArcPainter(
                progress: appState.goalProgressToday,
                track: p.dark
                    ? Colors.white.withValues(alpha: 0.12)
                    : const Color(0xFFEADFCB),
                color: p.gold,
              ),
              child: Center(
                child: met
                    ? Icon(Icons.check_rounded, size: 24, color: p.accent)
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            '$read',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: p.ink,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(width: QubaSpace.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('daily_goal'),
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
                  met
                      ? tr('goal_met_today')
                      : trf('goal_progress', {'read': read, 'goal': goal}),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: p.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: QubaSpace.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: QubaSpace.md,
              vertical: QubaSpace.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(QubaRadius.pill),
              color: p.activeFill,
              border: Border.all(color: p.gold.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  size: 17,
                  color: streak > 0 ? p.gold : p.muted,
                ),
                const SizedBox(width: 4),
                Text(
                  '$streak',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Verse of the day: one short, well-known ayah per day (see
  /// [VerseOfDay]). Arabic in the active Mushaf style, translation in
  /// the chosen translation. Tap opens it in the reader; the share
  /// button offers the image card or plain text.
  /// Next Islamic event, cached per calendar day + Hijri correction
  /// (Home rebuilds every second for the prayer countdown).
  IslamicEvent? _nextEvent;
  String? _nextEventStamp;

  IslamicEvent? _nextEventFor(DateTime now) {
    final stamp = '${now.year}-${now.month}-${now.day}/${HijriDate.dayOffset}';
    if (stamp != _nextEventStamp) {
      _nextEventStamp = stamp;
      _nextEvent = nextIslamicEvent(now);
    }
    return _nextEvent;
  }

  /// Islamic events countdown: the next notable day with days left,
  /// its Hijri + Gregorian date; tap opens the full upcoming list.
  Widget _eventsCard(BuildContext context, DateTime now) {
    final event = _nextEventFor(now);
    if (event == null) return const SizedBox.shrink();
    final p = QubaPalette.of(context);
    void open() => widget.onOpenFeature('events');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          context,
          tr('events_title'),
          action: tr('events_view_all'),
          onAction: open,
        ),
        const SizedBox(height: QubaSpace.md),
        GlassCard(
          key: const ValueKey('home-events'),
          radius: QubaRadius.lg,
          padding: const EdgeInsets.all(QubaSpace.lg),
          onTap: open,
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.activeFill,
                  border: Border.all(color: p.gold.withValues(alpha: 0.45)),
                ),
                child: QubaIcon(QubaGlyph.moon, size: 22, color: p.gold),
              ),
              const SizedBox(width: QubaSpace.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${tr(event.key)} · ${eventCountdownText(event.daysLeft)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: QubaSpace.xs),
                    Text(
                      '${event.hijri.localizedString()} · '
                      '${eventGregorianText(event.date)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: p.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.muted),
            ],
          ),
        ),
      ],
    );
  }

  Widget _verseOfDayCard(BuildContext context, DateTime now) {
    final p = QubaPalette.of(context);
    final repo = QuranRepository.instance;
    if (!repo.loaded) return const SizedBox.shrink();
    final ref = VerseOfDay.forDate(now);
    final arabic = VerseOfDay.arabic(ref);
    final translation = VerseOfDay.translation(ref, appState);
    final rtlTranslation = TranslationRepository.instance.isRtl(
      appState.translationId,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(context, tr('votd_title')),
        const SizedBox(height: QubaSpace.md),
        GlassCard(
          key: const ValueKey('home-verse-of-day'),
          radius: QubaRadius.lg,
          padding: const EdgeInsetsDirectional.fromSTEB(
            QubaSpace.lg,
            QubaSpace.sm,
            QubaSpace.xs,
            QubaSpace.lg,
          ),
          onTap: () => widget.onOpenReader(ref.$1, ref.$2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome_outlined, size: 16, color: p.gold),
                  const SizedBox(width: QubaSpace.sm),
                  Expanded(
                    child: Text(
                      VerseOfDay.reference(ref),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                        color: p.gold,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('home-verse-of-day-share'),
                    icon: const Icon(Icons.share_outlined),
                    iconSize: 21,
                    color: p.accent,
                    tooltip: tr('share_verse'),
                    onPressed: () =>
                        showVerseShareSheet(context, ref.$1, ref.$2),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: QubaSpace.md),
                child: Text(
                  arabic,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: repo.arabicFontFamily,
                    fontSize: 24,
                    height: 1.8,
                    color: p.ink,
                  ),
                ),
              ),
              if (translation != null) ...[
                const SizedBox(height: QubaSpace.sm),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: QubaSpace.md),
                  child: Text(
                    translation,
                    textAlign: TextAlign.center,
                    textDirection: rtlTranslation
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.5,
                      color: p.muted,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// BIG Live Haramain card (owner's order 2026-12-22): official
  /// Makkah + Madinah live broadcasts, one tap from Home.
  Widget _liveHaramainCard(BuildContext context) {
    final p = QubaPalette.of(context);
    return GlassCard(
      key: const ValueKey('home-live-haramain'),
      radius: QubaRadius.xl,
      borderColor: p.gold.withValues(alpha: 0.75),
      tint: p.activeFill.withValues(alpha: 0.45),
      padding: const EdgeInsets.all(18),
      onTap: () => widget.onOpenFeature('live_haramain'),
      child: Row(
        children: [
          GoldMedallionIcon(glyph: QubaGlyph.live, size: 64, iconSize: 34),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFD32F2F),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        tr('live_haramain'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: p.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  tr('live_haramain_desc'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, color: p.muted),
                ),
                const SizedBox(height: 8),
                Text(
                  tr('live_watch'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.emerald,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.muted),
        ],
      ),
    );
  }

  /// Four shortcut tiles: Quran, Qibla, Tasbih, Duas.
  Widget _shortcuts(BuildContext context) {
    final items = <(QubaGlyph, String, VoidCallback)>[
      (QubaGlyph.quran, tr('quran'), () => widget.onGoTab(1)),
      (QubaGlyph.qibla, tr('qibla'), () => widget.onOpenFeature('qibla')),
      (QubaGlyph.tasbih, tr('tasbih'), () => widget.onOpenFeature('tasbih')),
      (QubaGlyph.duas, tr('duas'), () => widget.onOpenFeature('duas')),
    ];
    return Row(
      key: const ValueKey('home-shortcuts'),
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: QubaSpace.md),
          Expanded(
            child: _shortcutTile(
              context,
              items[i].$1,
              items[i].$2,
              items[i].$3,
            ),
          ),
        ],
      ],
    );
  }

  Widget _shortcutTile(
    BuildContext context,
    QubaGlyph icon,
    String label,
    VoidCallback onTap,
  ) {
    final p = QubaPalette.of(context);
    return GlassCard(
      radius: QubaRadius.lg,
      padding: const EdgeInsets.symmetric(
        vertical: QubaSpace.lg,
        horizontal: QubaSpace.xs,
      ),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.activeFill,
              border: Border.all(color: p.gold.withValues(alpha: 0.35)),
            ),
            child: Center(child: QubaIcon(icon, size: 25)),
          ),
          const SizedBox(height: QubaSpace.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hadithCategories(BuildContext context) {
    final p = QubaPalette.of(context);
    final lang = HadithEncRepository.instance.defaultLanguageForApp(
      appState.lang,
    );
    if (_hadithFuture == null || _hadithFutureLang != lang) {
      _hadithFutureLang = lang;
      _hadithFuture = HadithEncRepository.instance.ensureLanguage(lang);
    }
    return FutureBuilder<void>(
      future: _hadithFuture,
      builder: (context, snapshot) {
        final repo = HadithEncRepository.instance;
        final lang = repo.defaultLanguageForApp(appState.lang);
        final roots = repo.rootCategories.take(4).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              context,
              tr('hadith_categories'),
              action: tr('view_all'),
              onAction: () => widget.onGoTab(3),
            ),
            const SizedBox(height: QubaSpace.md),
            if (roots.isEmpty)
              GlassCard(
                radius: 18,
                padding: const EdgeInsets.all(16),
                onTap: () => widget.onGoTab(3),
                child: Text(
                  tr('hadith_title'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < roots.length; i++) ...[
                    Expanded(
                      child: _hadithCategoryTile(
                        p,
                        _categoryIcon(i),
                        repo.categoryTitle(roots[i].id, lang),
                      ),
                    ),
                    if (i != roots.length - 1)
                      const SizedBox(width: QubaSpace.md),
                  ],
                ],
              ),
          ],
        );
      },
    );
  }

  QubaGlyph _categoryIcon(int index) => switch (index % 4) {
    0 => QubaGlyph.quran,
    1 => QubaGlyph.mosques,
    2 => QubaGlyph.duas,
    _ => QubaGlyph.names,
  };

  Widget _hadithCategoryTile(QubaPalette p, QubaGlyph icon, String title) {
    return GlassCard(
      radius: QubaRadius.lg,
      padding: const EdgeInsets.symmetric(
        horizontal: QubaSpace.sm,
        vertical: QubaSpace.md,
      ),
      onTap: () => widget.onGoTab(3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: p.gold.withValues(alpha: 0.55)),
              color: p.gold.withValues(alpha: p.dark ? 0.10 : 0.08),
            ),
            child: Center(child: QubaIcon(icon, size: 23)),
          ),
          const SizedBox(height: QubaSpace.sm),
          SizedBox(
            height: 30,
            child: Center(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: p.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thin gold progress arc (with a faint full-circle track) showing how
/// much of the current prayer interval has passed.
class _ProgressArcPainter extends CustomPainter {
  _ProgressArcPainter({
    required this.progress,
    required this.track,
    required this.color,
  });
  final double progress;
  final Color track;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 3.0;
    final rect = Rect.fromLTWH(
      stroke,
      stroke,
      size.width - stroke * 2,
      size.height - stroke * 2,
    );
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (progress <= 0) return;
    final sweep = math.pi * 2 * progress;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
    // Small glowing dot at the arc's head.
    final a = -math.pi / 2 + sweep;
    final c = rect.center;
    final head = Offset(
      c.dx + rect.width / 2 * math.cos(a),
      c.dy + rect.height / 2 * math.sin(a),
    );
    canvas.drawCircle(
      head,
      6,
      Paint()
        ..color = color.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(head, 3.2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ProgressArcPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}
