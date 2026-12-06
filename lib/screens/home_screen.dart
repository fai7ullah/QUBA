import 'dart:async';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../hadith/hadith_repo.dart';
import '../decor.dart';
import '../i18n.dart';
import '../notifications.dart';
import '../prayer_service.dart';
import '../rate_service.dart';
import '../theme.dart';
import '../widgets.dart';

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
  });
  final void Function(int tab) onGoTab;
  final void Function(int surah, int ayah) onOpenReader;
  final void Function(String key) onOpenFeature;

  /// Opens the full Prayer screen (the Next Prayer card and the
  /// Prayer Times "View All" both lead there; Prayer has no tab in
  /// the four-tab bar).
  final VoidCallback onOpenPrayer;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _ticker;
  Timer? _ratingTimer;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    // After a real achievement (7-day streak) ask once, politely, for a
    // rating — a few seconds after launch, never over the first frame.
    _ratingTimer = Timer(const Duration(seconds: 4), _maybeAskRating);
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

  Future<void> _toggleNotify(String name, bool enabled) async {
    appState.update(() => appState.prayerNotify[name] = enabled);
    await NotificationService.instance.scheduleAll(appState);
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
        return ListView(
          // NOT primary: all four tab ListViews live in one
          // IndexedStack in the Shell, and primary ListViews all
          // attach to the route's single PrimaryScrollController.
          // Each tab owns its scroll state instead (2026-11-21:
          // Settings scrolled down and would not scroll back up
          // on the owner's phone — the shared controller is the
          // one structural anomaly in the scroll path, so every
          // tab gets its own controller now).
          primary: false,
          padding: EdgeInsets.zero,
          children: [
            QubaHeader(onSettings: () => widget.onGoTab(4)),
            Padding(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 28 + bottomInset),
              child: Column(
                children: [
                  _nextPrayerCard(context, next, now, today),
                  const SizedBox(height: 18),
                  PrayerScheduleCard(
                    entries: today,
                    nextName: isTodayNext ? next.name : null,
                    onToggle: _toggleNotify,
                    onViewAll: widget.onOpenPrayer,
                  ),
                  const SizedBox(height: 18),
                  _continueReadingCard(context),
                  const SizedBox(height: 18),
                  _hadithCategories(context),
                ],
              ),
            ),
          ],
        );
      },
    );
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
    final dateChip = '${tr('today')} • ${PrayerService.hijriString(next.time)}';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: widget.onOpenPrayer,
        child: Ink(
          key: const ValueKey('home-next-prayer-card'),
          padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0B5F3B), Color(0xFF043D27)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: p.gold.withValues(alpha: 0.75), width: 1.2),
            boxShadow: [
              BoxShadow(color: p.shadow, blurRadius: 18, offset: const Offset(0, 8)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                            color: Color(0xFFE3C27A),
                          ),
                        ),
                        const SizedBox(height: 8),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            '${trPrayer(next.name)} • ${PrayerService.formatTime(next.time)}',
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 31,
                              height: 1.05,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${tr('in')} ${PrayerService.formatCountdownLong(countdown)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFE3C27A),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFE3C27A), width: 1.4),
                    ),
                    child: const Icon(
                      Icons.schedule_rounded,
                      color: Color(0xFFE3C27A),
                      size: 24,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    dateChip,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(IconData icon, String title) {
    final p = QubaPalette.of(context);
    return Row(
      children: [
        Icon(icon, size: 22, color: p.emeraldDeep),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
              color: p.emeraldDeep,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(Icons.menu_book_rounded, tr('continue_reading')),
        const SizedBox(height: 10),
        GlassCard(
          radius: 18,
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          onTap: () => widget.onOpenReader(
            hasPlace ? appState.lastReadSurah : 1,
            hasPlace ? appState.lastReadAyah : 1,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                surah?.nameEnglish ?? tr('start_fatihah'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  color: p.ink,
                ),
              ),
              if (verseLine != null) ...[
                const SizedBox(height: 3),
                Text(
                  verseLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14.5, color: p.muted),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: p.dark
                            ? Colors.white.withValues(alpha: 0.14)
                            : const Color(0xFFE8D6B5),
                        color: p.gold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        surah == null ? '$pct%' : '${appState.lastReadAyah} / ${surah.ayahCount} • $pct%',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: p.muted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: p.gold,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      tr('continue'),
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _hadithCategories(BuildContext context) {
    final p = QubaPalette.of(context);
    return FutureBuilder<void>(
      future: HadithEncRepository.instance.ensureLanguage(
        HadithEncRepository.instance.defaultLanguageForApp(appState.lang),
      ),
      builder: (context, snapshot) {
        final repo = HadithEncRepository.instance;
        final lang = repo.defaultLanguageForApp(appState.lang);
        final roots = repo.rootCategories.take(4).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(Icons.auto_awesome_rounded, tr('hadith_categories')),
            const SizedBox(height: 10),
            if (roots.isEmpty)
              GlassCard(
                radius: 18,
                padding: const EdgeInsets.all(16),
                onTap: () => widget.onGoTab(2),
                child: Text(
                  tr('hadith_title'),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.ink),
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
                    if (i != roots.length - 1) const SizedBox(width: 10),
                  ],
                ],
              ),
          ],
        );
      },
    );
  }

  IconData _categoryIcon(int index) => switch (index % 4) {
    0 => Icons.menu_book_rounded,
    1 => Icons.mosque_rounded,
    2 => Icons.favorite_rounded,
    _ => Icons.spa_rounded,
  };

  Widget _hadithCategoryTile(QubaPalette p, IconData icon, String title) {
    return GlassCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      onTap: () => widget.onGoTab(2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GoldMedallionIcon(icon: icon, size: 46, iconSize: 23),
          const SizedBox(height: 7),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.15,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
        ],
      ),
    );
  }
}

