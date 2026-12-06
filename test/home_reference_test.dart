import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quba/app_state.dart';
import 'package:quba/data.dart';
import 'package:quba/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Layout checks for the liquid-glass Home redesign: settings button,
/// Next Prayer card, prayer pills, Continue Reading, shortcuts and the
/// fixed bottom bar, with no overflow at 390px or 360x640.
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

  // Keys the redesigned (liquid-glass) Home exposes. No QUBA header
  // block any more, so only the content sections are checked.
  const homeKeys = [
    'home-settings-button',
    'home-next-prayer-card',
    'home-prayer-pills',
    'home-continue-reading',
    'home-shortcuts',
  ];

  testWidgets('Home shows the redesigned sections at 390px', (tester) async {
    await pumpHome(tester, const Size(390, 844));
    for (final k in homeKeys) {
      expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
    }
    expect(find.byKey(const ValueKey('quba-golden-arch-header')), findsNothing);
    expect(find.byKey(const ValueKey('quba-fixed-bottom-bar')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home fits a small 360x640 phone', (tester) async {
    await pumpHome(tester, const Size(360, 640));
    expect(find.byKey(const ValueKey('home-next-prayer-card')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
