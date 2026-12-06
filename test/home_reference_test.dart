import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quba/app_state.dart';
import 'package:quba/data.dart';
import 'package:quba/main.dart';
import 'package:quba/prayer_service.dart';
import 'package:quba/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reference-layout checks for the Golden Arch Home: integrated
/// golden arch header, dark emerald Next Prayer card, compact
/// prayer rows with status, Continue Reading, Hadith categories,
/// and the fixed five-tab bottom bar.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final regular = File('/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf');
    final bold = File('/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf');
    if (regular.existsSync() && bold.existsSync()) {
      final roboto = FontLoader('Roboto')
        ..addFont(Future.value(ByteData.sublistView(regular.readAsBytesSync())))
        ..addFont(Future.value(ByteData.sublistView(bold.readAsBytesSync())));
      await roboto.load();
    }
    SharedPreferences.setMockInitialValues({});
    await appState.load();
    await QuranRepository.instance.load();
    appState.onboardingDone = true;
    appState.lang = 'en';
    appState.themeMode = ThemeMode.light;
    appState.lastReadSurah = 2;
    appState.lastReadAyah = 270;
  });

  Future<void> pumpHome(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const QubaApp());
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('Home matches the reference layout at 390px', (tester) async {
    await pumpHome(tester, const Size(390, 844));

    // Integrated golden arch header + settings action.
    expect(find.byKey(const ValueKey('quba-golden-arch-header')), findsOneWidget);
    expect(find.text('QUBA'), findsOneWidget);
    expect(find.text('Your Islamic Companion'), findsOneWidget);
    expect(find.byIcon(Icons.settings_rounded), findsNWidgets(2));

    // Dark emerald Next Prayer card like the sample (no ring).
    expect(find.byKey(const ValueKey('home-next-prayer-card')), findsOneWidget);
    expect(find.text('NEXT PRAYER'), findsOneWidget);

    // Six compact prayer rows with status text.
    for (final name in [
      'Fajr',
      'Sunrise',
      'Dhuhr',
      'Asr',
      'Maghrib',
      'Isha',
    ]) {
      expect(find.text(name), findsWidgets, reason: name);
    }
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.byType(PrayerMedallion), findsNothing);

    // Prayer times share one right edge.
    final today = PrayerService.dayList(DateTime.now(), appState);
    final rights = <double>[];
    for (final e in today) {
      final f = find.text(PrayerService.formatTime(e.time));
      expect(f, findsWidgets, reason: e.name);
      rights.add(tester.getRect(f.first).right);
    }
    for (final r in rights) {
      expect((r - rights.first).abs(), lessThan(1.5));
    }

    // Continue Reading shows the real place and a matching percent.
    expect(find.text('CONTINUE READING'), findsOneWidget);
    expect(find.text('Al-Baqara'), findsOneWidget);
    expect(find.text('verse 270 of 286'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    final pct = ((bar.value ?? 0) * 100).round();
    expect(find.text('270 / 286 • $pct%'), findsOneWidget);
    expect(find.text('CATEGORIES'), findsOneWidget);

    // Fixed five-tab bottom bar attached to the screen edge.
    expect(find.byKey(const ValueKey('quba-fixed-bottom-bar')), findsOneWidget);
    for (final label in ['Home', 'Quran', 'Hadith', 'Extras', 'Settings']) {
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('quba-fixed-bottom-bar')),
          matching: find.text(label),
        ),
        findsOneWidget,
        reason: label,
      );
    }
  });

  testWidgets('Home reference layout fits at 320px', (tester) async {
    await pumpHome(tester, const Size(320, 844));
    expect(find.text('QUBA'), findsOneWidget);
    expect(find.text('NEXT PRAYER'), findsOneWidget);
    expect(find.byType(PrayerMedallion), findsNothing);
    expect(find.text('CONTINUE READING'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
