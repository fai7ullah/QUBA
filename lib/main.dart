import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'analytics.dart';
import 'app_state.dart';
import 'data.dart';
import 'hadith/hadith_screen.dart';
import 'homewidget/home_widget_service.dart';
import 'i18n.dart';
import 'mushaf_data.dart';
import 'notifications.dart';
import 'quba_fonts.dart';
import 'quba_icons.dart';
import 'tafsir/tafsir_screen.dart';
import 'translation_data.dart';
import 'wordbyword/wordbyword_screen.dart';
import 'screens/adhan_settings_screen.dart';
import 'screens/azkar_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/downloads_screen.dart';
import 'screens/duas_screen.dart';
import 'screens/events_screen.dart';
import 'screens/fasting_screen.dart';
import 'screens/extras_screen.dart';
import 'screens/home_screen.dart';
import 'screens/khatma_screen.dart';
import 'screens/live_haramain_screen.dart';
import 'screens/moon_weather_screen.dart';
import 'screens/mosques_screen.dart';
import 'screens/mushaf_screen.dart';
import 'screens/names_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/prayer_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/qaza_screen.dart';
import 'screens/qibla_screen.dart';
import 'screens/quran_screen.dart';
import 'screens/ramadan_screen.dart';
import 'screens/reader_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/tasbih_screen.dart';
import 'screens/test_mode_screen.dart';
import 'testmode/test_mode.dart';
import 'screens/widget_screen.dart';
import 'screens/zakat_screen.dart';
import 'security_check.dart';
import 'theme.dart';
import 'widgets.dart';
import 'widgets/global_player.dart';
import 'widgets/tab_back.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerQubaFontLicenses();
  await appState.load();
  await QuranRepository.instance.load();
  await MushafData.instance.load();
  // Translations are best-effort: if the asset load ever stalls, the
  // app must still open (translations just become unavailable).
  try {
    await TranslationRepository.instance.load().timeout(
      const Duration(seconds: 10),
    );
  } catch (_) {
    // Translation assets unavailable on this run; the app opens anyway.
  }
  // Verse-of-the-day / reading-goal notification taps open the reader.
  NotificationService.onOpenVerse = (surah, ayah) {
    if (!appState.onboardingDone) return;
    final repo = QuranRepository.instance;
    if (!repo.loaded || surah < 1 || surah > 114) return;
    final count = repo.surah(surah).ayahCount;
    QubaApp.navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(
          surahNumber: surah,
          initialAyah: ayah.clamp(1, count).toInt(),
        ),
      ),
    );
  };
  Analytics.instance.installErrorHandlers();
  runApp(const QubaApp());
  unawaited(Analytics.instance.log('app_open'));
  // Tamper self-check: warn (never block) if this copy was modified
  // and re-signed by someone else.
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    if (await SecurityCheck.signatureMatches()) return;
    final ctx = QubaApp.navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    await showDialog<void>(
      context: ctx,
      builder: (dctx) => AlertDialog(
        title: Text(tr('tamper_title')),
        content: Text(tr('tamper_body')),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dctx).pop(),
            child: Text(tr('close')),
          ),
        ],
      ),
    );
  });
  // Register prayer alerts after the first frame so startup stays instant.
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    await NotificationService.instance.init();
    await NotificationService.instance.scheduleAll(appState);
    // Push fresh data to the home-screen widget (best-effort; the
    // widget also refreshes at most every 30 minutes on its own).
    await HomeWidgetService.update(appState);
  });
}

class QubaApp extends StatelessWidget {
  const QubaApp({super.key});

  static final QubaRouteObserver routeObserver = QubaRouteObserver();
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) => MaterialApp(
        title: 'QUBA',
        debugShowCheckedModeBanner: false,
        navigatorKey: navigatorKey,
        navigatorObservers: [routeObserver],
        // App-wide bottom player: floats above every route while a
        // recitation session is active (hidden under dialogs/sheets).
        builder: (context, child) => QubaPlayerOverlay(
          routeObserver: routeObserver,
          navigatorKey: navigatorKey,
          child: child ?? const SizedBox.shrink(),
        ),
        theme: qubaLightTheme(rtlUi: appState.isRtl),
        darkTheme: qubaDarkTheme(rtlUi: appState.isRtl),
        themeMode: appState.themeMode,
        locale: Locale(appState.lang),
        supportedLocales: const [
          Locale('en'),
          Locale('ps'),
          Locale('fa'),
          Locale('ur'),
          Locale('ar'),
          Locale('id'),
          Locale('tr'),
          Locale('bn'),
          Locale('fr'),
          Locale('ms'),
        ],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: appState.setupComplete
            ? const Shell()
            // First run (every fresh install): mandatory language →
            // mandatory location → download offer → Adhan/alerts.
            // completeOnboarding() notifies appState, so this rebuilds
            // into the Shell when the flow finishes.
            : OnboardingScreen(onDone: () {}),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  /// Per-tab back handlers (index = tab). Tabs that show an in-place
  /// sub-view close it on back before the Shell acts.
  final List<TabBackController> _tabBack = List.generate(
    5,
    (_) => TabBackController(),
  );

  /// Android back on the Shell route (pushed pages pop on their own,
  /// above this route): first the visible tab's own sub-view, then a
  /// non-Home tab returns to Home; only Home's root lets the app exit.
  void _onBack(bool didPop, Object? result) {
    if (didPop) return;
    if (_tabBack[_tab].handleBack()) return;
    if (_tab != 0) setState(() => _tab = 0);
  }

  void _openReader(int surah, int ayah) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(surahNumber: surah, initialAyah: ayah),
      ),
    );
  }

  /// Juz reading opens the mushaf-page reader at the juz's first page
  /// (Madani 604 or IndoPak 610, per the Mushaf style setting).
  void _openMushaf(int juz) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MushafScreen(initialPage: MushafData.instance.pageOfJuz(juz)),
      ),
    );
  }

  void _openFeature(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  /// The full Prayer screen. Prayer has no bottom tab in the
  /// four-tab bar; Home's Next Prayer
  /// card and Prayer Times "View All" open it as a pushed screen.
  void _openPrayer() {
    _openFeature(
      const Scaffold(
        body: QubaBackground(
          child: SafeArea(top: true, bottom: false, child: PrayerScreen()),
        ),
      ),
    );
  }

  Widget _featureScreen(String key) {
    switch (key) {
      case 'qibla':
        return const QiblaScreen();
      case 'calendar':
        return const CalendarScreen();
      case 'events':
        return const EventsScreen();
      case 'khatma':
        return KhatmaScreen(onOpenReader: _openReader);
      case 'duas':
        return const DuasScreen();
      case 'names':
        return const NamesScreen();
      case 'tasbih':
        return const TasbihScreen();
      case 'search':
        return SearchScreen(onOpenReader: _openReader, onOpenJuz: _openMushaf);
      // Phase 2 (round 4): all new features live in the Extras tab.
      case 'hadith':
        return const HadithScreen();
      case 'tafsir':
        return const TafsirScreen();
      case 'wbw':
        return const WordByWordScreen();
      case 'testmode':
        return const TestModeScreen();
      case 'hifz':
        // Hifz (memorisation) lives in the test screen; open it with the
        // Hifz mode chosen, on the surah being read.
        return TestModeScreen(
          initialSurah: appState.lastReadSurah.clamp(1, 114).toInt(),
          initialMode: TestMode.hifz,
        );
      case 'ramadan':
        return const RamadanScreen();
      case 'widget':
        return const WidgetScreen();
      case 'azkar':
        return const AzkarScreen();
      case 'progress':
        return const ProgressScreen();
      case 'fasting':
        return const FastingScreen();
      case 'zakat':
        return const ZakatScreen();
      case 'mosques':
        return const MosquesScreen();
      case 'qaza':
        return const QazaScreen();
      case 'adhan_settings':
        return const AdhanSettingsScreen();
      case 'live_haramain':
        return const LiveHaramainScreen();
      case 'moon_weather':
        return const MoonWeatherScreen();
      case 'downloads':
        return const DownloadsScreen();
      default:
        return const QiblaScreen();
    }
  }

  void _openFeatureKey(String key) => _openFeature(_featureScreen(key));

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
        onGoTab: (t) => setState(() => _tab = t),
        onOpenReader: _openReader,
        onOpenFeature: _openFeatureKey,
        onOpenPrayer: _openPrayer,
        // Pause Home's 1s clock ticker while another tab is visible:
        // rebuilding Home behind Settings made its scrolling stutter.
        isActive: _tab == 0,
      ),
      QuranScreen(
        onOpenSurah: (s) => _openReader(s, 1),
        onOpenSearch: () => _openFeatureKey('search'),
        onOpenReader: _openReader,
        onOpenJuz: _openMushaf,
        onOpenSettings: () => setState(() => _tab = 4),
        backController: _tabBack[1],
      ),
      // Owner 2026-12-22: Extras in the CENTER of the nav bar as
      // the eye-catching hook (all features live there).
      // Order: Home, Quran, EXTRAS, Hadith, Settings.
      ExtrasScreen(onOpenFeature: _openFeatureKey),
      HadithScreen(backController: _tabBack[3]),
      SettingsScreen(onOpenFeature: _openFeatureKey),
    ];
    // The ambient background wraps the whole Scaffold so the floating
    // glass nav bar sits on the same gradient as the page (no seam).
    // No AppBar anywhere; tab content sits in a top SafeArea so no page
    // touches the phone's notification bar.
    return PopScope(
      // Exit only from Home's root; elsewhere back is handled in-app
      // (see _onBack). Keeping canPop false off Home also tells Android
      // (predictive back, Android 13+/16) that Flutter handles back.
      canPop: _tab == 0,
      onPopInvokedWithResult: _onBack,
      child: QubaBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: false,
          body: SafeArea(
            top: true,
            bottom: false,
            child: IndexedStack(
              index: _tab,
              children: [
                for (var i = 0; i < pages.length; i++)
                  TickerMode(enabled: i == _tab, child: pages[i]),
              ],
            ),
          ),
          bottomNavigationBar: _GoldenNavBar(
            tab: _tab,
            onTab: (t) => setState(() => _tab = t),
          ),
        ),
      ),
    );
  }
}

/// Floating bottom navigation: Home, Quran, EXTRAS (center,
/// raised gold-ring hook), Hadith, Settings. It sits in the Scaffold's bottom slot (so page
/// content is never covered) but is drawn as an inset glass capsule
/// with real backdrop blur, a hairline border and a soft shadow.
class _GoldenNavBar extends StatelessWidget {
  const _GoldenNavBar({required this.tab, required this.onTab});
  final int tab;
  final ValueChanged<int> onTab;

  static const _items = [
    (QubaGlyph.home, 'home'),
    (QubaGlyph.quran, 'quran'),
    (QubaGlyph.extras, 'extras'),
    (QubaGlyph.hadith, 'hadith'),
    (QubaGlyph.settings, 'settings'),
  ];
  static const _centerIndex = 2;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final r = BorderRadius.circular(30);
    return Container(
      key: const ValueKey('quba-fixed-bottom-bar'),
      color: Colors.transparent,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 14, 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: r,
              boxShadow: [
                BoxShadow(
                  color: p.shadow,
                  blurRadius: 24,
                  spreadRadius: -4,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              clipBehavior: Clip.none,
              borderRadius: r,
              child: RepaintBoundary(
                child: Container(
                  height: 64,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    borderRadius: r,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: p.dark
                          ? const [Color(0xF2123629), Color(0xF70A2219)]
                          : const [Color(0xF7FFFFFF), Color(0xF2FFFBF4)],
                    ),
                    border: Border.all(color: p.glassBorder, width: 1),
                  ),
                  child: Row(
                    children: [
                      for (var i = 0; i < _items.length; i++)
                        Expanded(
                          child: _NavItem(
                            glyph: _items[i].$1,
                            label: tr(_items[i].$2),
                            active: i == tab,
                            center: i == _GoldenNavBar._centerIndex,
                            onTap: () {
                              if (i != tab) qubaHaptic();
                              onTab(i);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.glyph,
    required this.label,
    required this.active,
    required this.onTap,
    this.center = false,
  });
  final QubaGlyph glyph;
  final String label;
  final bool active;
  final VoidCallback onTap;

  /// Center hook item (Extras): bigger raised 3D-style gold-ring
  /// button so the eye goes straight to where the features live.
  final bool center;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final color = active ? p.activeText : p.muted;
    if (center) {
      return Semantics(
        selected: active,
        button: true,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Transform.translate(
                  offset: const Offset(0, -12),
                  child: Container(
                    key: const ValueKey('nav-extras-center'),
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: active
                            ? const [Color(0xFF1B7A55), Color(0xFF0B4A33)]
                            : const [Color(0xFF14624A), Color(0xFF083D2B)],
                      ),
                      border: Border.all(
                        color: active
                            ? QubaColors.goldLight
                            : QubaColors.gold,
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                        BoxShadow(
                          color: QubaColors.gold.withValues(alpha: 0.35),
                          blurRadius: 14,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          top: 6,
                          left: 10,
                          child: Container(
                            width: 18,
                            height: 9,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                              color: Colors.white.withValues(alpha: 0.28),
                            ),
                          ),
                        ),
                        QubaIcon(
                          glyph,
                          size: 30,
                          color: QubaColors.goldLight,
                          weight: 1.25,
                        ),
                      ],
                    ),
                  ),
                ),
                Transform.translate(
                  offset: const Offset(0, -10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        color: p.dark
                            ? QubaColors.goldLight
                            : QubaColors.emeraldDeep,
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
    return Semantics(
      selected: active,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: AnimatedContainer(
            duration: QubaMotion.medium,
            curve: QubaMotion.curve,
            decoration: BoxDecoration(
              color: active ? p.activeFill : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: active
                    ? p.gold.withValues(alpha: p.dark ? 0.45 : 0.35)
                    : Colors.transparent,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Thin-line QUBA glyph: gold and a touch heavier when
                // active, muted otherwise.
                QubaIcon(
                  glyph,
                  size: 23,
                  color: active
                      ? (p.dark
                            ? QubaColors.goldLight
                            : QubaIcon.defaultColor(context))
                      : p.muted,
                  weight: active ? 1.2 : 1.0,
                ),
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.1,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: color,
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
