import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quba/app_state.dart';
import 'package:quba/data.dart';
import 'package:quba/main.dart';
import 'package:quba/mushaf_data.dart';
import 'package:quba/translation_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Android back button inside the Shell (2026-12-11): back used to
/// close the app from any tab because the Shell (an IndexedStack of
/// tabs on one route) had nothing to pop and no PopScope.
///
/// Required: back pops a pushed page; inside a tab's in-place sub-view
/// it returns to the previous view; on a non-Home tab it goes to Home;
/// only Home's root exits the app (SystemNavigator.pop).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await appState.load();
    await QuranRepository.instance.load();
    await TranslationRepository.instance.load();
    await MushafData.instance.load();
    appState.onboardingDone = true;
  });

  void suppressListTileErrors() {
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('ListTile background')) {
        return;
      }
      previousOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = previousOnError);
  }

  Future<void> pumpFrames(WidgetTester tester, {int count = 10}) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  int shellTab(WidgetTester tester) => tester
      .widget<IndexedStack>(
        find
            .descendant(
              of: find.byType(Shell),
              matching: find.byType(IndexedStack),
            )
            .first,
      )
      .index!;

  /// Counts SystemNavigator.pop calls (= the app would exit).
  int exits = 0;
  void watchExit(WidgetTester tester) {
    exits = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') exits++;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  Future<void> pressBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await pumpFrames(tester, count: 6);
  }

  testWidgets('back on a non-Home tab goes to Home; Home root exits', (
    tester,
  ) async {
    suppressListTileErrors();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    watchExit(tester);

    await tester.pumpWidget(const QubaApp());
    await pumpFrames(tester);
    expect(shellTab(tester), 0);

    await tester.tap(find.text('Hadith').last);
    await pumpFrames(tester);
    expect(shellTab(tester), 2);

    await pressBack(tester);
    expect(shellTab(tester), 0, reason: 'back from Hadith -> Home');
    expect(exits, 0, reason: 'must not exit from a non-Home tab');

    await tester.tap(find.text('Extras'));
    await pumpFrames(tester);
    expect(shellTab(tester), 3);
    await pressBack(tester);
    expect(shellTab(tester), 0, reason: 'back from Extras -> Home');
    expect(exits, 0);

    await pressBack(tester);
    expect(exits, 1, reason: 'Home root: back exits the app');
  });

  testWidgets('back pops a pushed page and keeps the tab', (tester) async {
    suppressListTileErrors();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    watchExit(tester);

    await tester.pumpWidget(const QubaApp());
    await pumpFrames(tester);
    await tester.tap(find.text('Extras'));
    await pumpFrames(tester);

    QubaApp.navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('pushed-page')),
      ),
    );
    await pumpFrames(tester);
    expect(find.text('pushed-page'), findsOneWidget);

    await pressBack(tester);
    expect(find.text('pushed-page'), findsNothing);
    expect(shellTab(tester), 3, reason: 'pop the page, stay on Extras');
    expect(exits, 0);
  });

  testWidgets('Quran tab: back on the Juz list returns to Surahs first', (
    tester,
  ) async {
    suppressListTileErrors();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    watchExit(tester);

    await tester.pumpWidget(const QubaApp());
    await pumpFrames(tester);
    await tester.tap(find.text('Quran'));
    await pumpFrames(tester);
    expect(shellTab(tester), 1);

    await tester.tap(find.text('JUZ'));
    await pumpFrames(tester);

    await pressBack(tester);
    expect(shellTab(tester), 1, reason: 'Juz list -> Surah list');
    await pressBack(tester);
    expect(shellTab(tester), 0, reason: 'then Quran -> Home');
    expect(exits, 0);
  });
}
