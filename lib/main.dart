import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_state.dart';
import 'data.dart';
import 'hadith/hadith_screen.dart';
import 'homewidget/home_widget_service.dart';
import 'i18n.dart';
import 'mushaf_data.dart';
import 'notifications.dart';
import 'tafsir/tafsir_screen.dart';
import 'translation_data.dart';
import 'wordbyword/wordbyword_screen.dart';
import 'screens/azkar_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/duas_screen.dart';
import 'screens/extras_screen.dart';
import 'screens/home_screen.dart';
import 'screens/khatma_screen.dart';
import 'screens/mushaf_screen.dart';
import 'screens/names_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/prayer_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/qibla_screen.dart';
import 'screens/quran_screen.dart';
import 'screens/ramadan_screen.dart';
import 'screens/reader_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/tasbih_screen.dart';
import 'screens/test_mode_screen.dart';
import 'screens/widget_screen.dart';
import 'theme.dart';
import 'widgets.dart';
import 'widgets/global_player.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  runApp(const QubaApp());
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
        theme: qubaLightTheme(),
        darkTheme: qubaDarkTheme(),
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
        home: appState.onboardingDone
            ? const Shell()
            // First run: language → location → calculation → Athan.
            // completeOnboarding() notifies appState, so this rebuilds
            // into the Shell when the flow finishes (or is skipped).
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
  /// four-tab bar (Umar's liquid-glass brief); Home's Next Prayer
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
      case 'ramadan':
        return const RamadanScreen();
      case 'widget':
        return const WidgetScreen();
      case 'azkar':
        return const AzkarScreen();
      case 'progress':
        return const ProgressScreen();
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
      ),
      QuranScreen(
        onOpenSurah: (s) => _openReader(s, 1),
        onOpenSearch: () => _openFeatureKey('search'),
        onOpenReader: _openReader,
        onOpenJuz: _openMushaf,
        onOpenSettings: () => setState(() => _tab = 3),
      ),
      ExtrasScreen(onOpenFeature: _openFeatureKey),
      SettingsScreen(onOpenFeature: _openFeatureKey),
    ];
    return Scaffold(
      // No AppBar anywhere. The tab content sits in a top SafeArea so
      // no page touches the phone's notification bar; the background
      // itself stays edge-to-edge behind the bar.
      extendBody: true,
      body: QubaBackground(
        child: SafeArea(
          top: true,
          bottom: false,
          child: IndexedStack(index: _tab, children: pages),
        ),
      ),
      bottomNavigationBar: _GlassNavBar(
        tab: _tab,
        onTab: (t) => setState(() => _tab = t),
      ),
    );
  }
}

/// Floating liquid-glass bottom navigation (Alidoost reference,
/// Umar 2026-11-28): four tabs — Home, Quran, Extras, Settings — in
/// one frosted pill; the selected tab sits under a large clear
/// convex lens bubble that extends beyond the bar's top and bottom
/// and magnifies the icon + label beneath it, gliding across tabs
/// on selection. (Prayer opens from Home; it has no tab.)
class _GlassNavBar extends StatelessWidget {
  const _GlassNavBar({required this.tab, required this.onTab});
  final int tab;
  final ValueChanged<int> onTab;

  static const _items = [
    (Icons.home_rounded, 'home'),
    (Icons.menu_book_rounded, 'quran'),
    (Icons.star_rounded, 'extras'),
    (Icons.settings_rounded, 'settings'),
  ];

  static const double _barHeight = 62;
  static const double _lensHeight = 88;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: SizedBox(
          height: _lensHeight + 4,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final itemW = constraints.maxWidth / _items.length;
              final isRtl = Directionality.of(context) == TextDirection.rtl;
              // In RTL the visual order mirrors: index 0 is on the right.
              final visualTab = isRtl ? _items.length - 1 - tab : tab;
              final lensW = itemW * 0.94;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // The frosted pill bar.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: (_lensHeight - _barHeight) / 2 + 2,
                    height: _barHeight,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(34),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                        child: Container(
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
                            borderRadius: BorderRadius.circular(34),
                            border: Border.all(
                              color: p.dark
                                  ? Colors.white.withValues(alpha: 0.45)
                                  : Colors.white.withValues(alpha: 0.95),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: p.dark
                                    ? p.shadow
                                    : const Color(0xFF146441)
                                          .withValues(alpha: 0.12),
                                blurRadius: 35,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              // Specular highlight along the top edge.
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                height: 22,
                                child: IgnorePointer(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.white.withValues(
                                            alpha: p.dark ? 0.09 : 0.15,
                                          ),
                                          Colors.white.withValues(alpha: 0),
                                        ],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  for (var i = 0; i < _items.length; i++)
                                    Expanded(
                                      child: _NavItem(
                                        icon: _items[i].$1,
                                        label: tr(_items[i].$2),
                                        active: i == tab,
                                        onTap: () => onTab(i),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // The magnifying lens over the selected tab. It
                  // renders the active icon + label enlarged inside a
                  // glossy convex bubble; the base row leaves that
                  // slot empty so nothing is drawn twice.
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 340),
                    curve: Curves.easeOutCubic,
                    left: visualTab * itemW + (itemW - lensW) / 2,
                    top: 2,
                    width: lensW,
                    height: _lensHeight,
                    child: IgnorePointer(
                      child: _NavLens(
                        icon: _items[tab].$1,
                        label: tr(_items[tab].$2),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The clear convex lens bubble: glossy rim, specular highlight,
/// emerald glow, and the tab's icon + label magnified inside it.
class _NavLens extends StatelessWidget {
  const _NavLens({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final activeColor = p.dark ? p.activeText : p.emerald;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(46),
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.45),
          radius: 1.05,
          colors: [
            Colors.white.withValues(alpha: p.dark ? 0.28 : 0.45),
            Colors.white.withValues(alpha: p.dark ? 0.08 : 0.14),
            p.emerald.withValues(alpha: p.dark ? 0.14 : 0.06),
          ],
          stops: const [0.0, 0.6, 1.0],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: p.dark ? 0.65 : 0.95),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: p.emerald.withValues(alpha: p.dark ? 0.35 : 0.22),
            blurRadius: 18,
            spreadRadius: 1,
          ),
          BoxShadow(
            color: p.shadow,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Specular highlight, upper-left of the lens.
          Positioned(
            top: 8,
            left: 12,
            width: 34,
            height: 16,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.75),
                      Colors.white.withValues(alpha: 0),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
          ),
          // Magnified tab content.
          Center(
            child: Transform.scale(
              scale: 1.22,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 24, color: activeColor),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: activeColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(31),
      onTap: onTap,
      child: SizedBox(
        height: _GlassNavBar._barHeight,
        // The active slot stays empty: the lens above it shows the
        // magnified icon + label.
        child: active
            ? const SizedBox.expand()
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 24,
                    color: p.dark ? p.muted : const Color(0xFF17211B),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.1,
                      fontWeight: FontWeight.w500,
                      color: p.dark ? p.muted : const Color(0xFF77786F),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
