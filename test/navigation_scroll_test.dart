import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quba/app_state.dart';
import 'package:quba/data.dart';
import 'package:quba/main.dart';
import 'package:quba/mushaf_data.dart';
import 'package:quba/screens/settings_screen.dart';
import 'package:quba/translation_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Build-38 (2026-12-11): Android system back + Settings scroll.
///
/// Back: the five tabs are ONE root route (IndexedStack), and build-37
/// had no PopScope/WillPopScope anywhere, so the system back button
/// exited the app from every tab. Now back on a non-Home tab returns
/// Home, only Home lets the system exit, and pushed screens / dialogs
/// / sheets (separate routes) still pop first — proven here by
/// driving the real Shell through WidgetsBinding.handlePopRoute, the
/// same entry point the Android system back button uses.
///
/// Scroll: Settings scrolls down and back up, keeps its position
/// across tab switches, keeps the notification-status card alive
/// (no re-query / height jump when it scrolls back in), and a
/// text-size slider drag commits to appState once, not per drag event.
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

  // Same cosmetic-assertion filter as tab_scroll_test.dart.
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

  Future<void> pumpFrames(WidgetTester tester, {int count = 12}) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpShell(WidgetTester tester) async {
    suppressListTileErrors();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const QubaApp());
    await pumpFrames(tester);
  }

  // First IndexedStack in the tree is the Shell's (dropdowns have
  // their own, deeper ones).
  int tab(WidgetTester tester) =>
      tester.widget<IndexedStack>(find.byType(IndexedStack).first).index!;

  /// One Android system-back press. True when the app handled it;
  /// false means the system would exit the app.
  Future<bool> systemBack(WidgetTester tester) async {
    final handled = await tester.binding.handlePopRoute();
    await pumpFrames(tester);
    return handled;
  }

  ScrollableState settingsScrollable(WidgetTester tester) =>
      tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        ),
      );

  testWidgets('back on every non-Home tab returns Home, never exits', (
    tester,
  ) async {
    await pumpShell(tester);
    const labels = ['Quran', 'Hadith', 'Extras', 'Settings'];
    for (var i = 0; i < labels.length; i++) {
      await tester.tap(find.text(labels[i]));
      await pumpFrames(tester);
      expect(tab(tester), i + 1);
      expect(
        await systemBack(tester),
        isTrue,
        reason: 'back on ${labels[i]} must be handled, not exit',
      );
      expect(tab(tester), 0, reason: 'back on ${labels[i]} returns Home');
    }
  });

  testWidgets('back on Home is not handled: the system may exit', (
    tester,
  ) async {
    await pumpShell(tester);
    expect(tab(tester), 0);
    expect(await systemBack(tester), isFalse);
    expect(tab(tester), 0);
  });

  testWidgets('pushed screen over Settings pops first, tab kept', (
    tester,
  ) async {
    await pumpShell(tester);
    await tester.tap(find.text('Settings'));
    await pumpFrames(tester);
    // A real pushed route, exactly how readers/features are opened.
    Navigator.of(tester.element(find.byType(Shell))).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('pushed-screen')),
      ),
    );
    await pumpFrames(tester);
    expect(find.text('pushed-screen'), findsOneWidget);

    expect(await systemBack(tester), isTrue);
    expect(find.text('pushed-screen'), findsNothing);
    expect(tab(tester), 4, reason: 'popping a route must not change tab');

    expect(await systemBack(tester), isTrue);
    expect(tab(tester), 0, reason: 'next back returns Home');
  });

  testWidgets('dialog and sheet over a tab close first, tab kept', (
    tester,
  ) async {
    await pumpShell(tester);
    await tester.tap(find.text('Quran'));
    await pumpFrames(tester);
    final context = tester.element(find.byType(Shell));

    showDialog<void>(
      context: context,
      builder: (_) => const AlertDialog(content: Text('a-dialog')),
    );
    await pumpFrames(tester);
    expect(find.text('a-dialog'), findsOneWidget);
    expect(await systemBack(tester), isTrue);
    expect(find.text('a-dialog'), findsNothing);
    expect(tab(tester), 1);

    showModalBottomSheet<void>(
      context: tester.element(find.byType(Shell)),
      builder: (_) => const SizedBox(height: 120, child: Text('a-sheet')),
    );
    await pumpFrames(tester);
    expect(find.text('a-sheet'), findsOneWidget);
    expect(await systemBack(tester), isTrue);
    expect(find.text('a-sheet'), findsNothing);
    expect(tab(tester), 1);
  });

  testWidgets('Settings: down, up, position and status card kept', (
    tester,
  ) async {
    await pumpShell(tester);
    await tester.tap(find.text('Settings'));
    await pumpFrames(tester);
    final list = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(ListView),
    );
    // Scroll until the notification card has been built once.
    for (var i = 0; i < 12; i++) {
      await tester.drag(list, const Offset(0, -500));
      await tester.pump();
      if (find
          .text('Notification permission', skipOffstage: false)
          .evaluate()
          .isNotEmpty) {
        break;
      }
    }
    expect(
      find.text('Notification permission', skipOffstage: false),
      findsOneWidget,
    );
    // To the bottom, well past the card's cache extent.
    for (var i = 0; i < 12; i++) {
      await tester.drag(list, const Offset(0, -500));
      await tester.pump();
      if (settingsScrollable(tester).position.pixels >
          settingsScrollable(tester).position.maxScrollExtent * 0.9) {
        break;
      }
    }
    final atBottom = settingsScrollable(tester).position.pixels;
    expect(atBottom, greaterThan(0));
    // Kept alive: not disposed, so no permission re-query or height
    // jump when it scrolls back into view.
    expect(
      find.text('Notification permission', skipOffstage: false),
      findsOneWidget,
      reason: 'notification status card must stay alive at the bottom',
    );

    // Position survives a tab round-trip.
    await tester.tap(find.text('Home'));
    await pumpFrames(tester);
    await tester.tap(find.text('Settings'));
    await pumpFrames(tester);
    expect(settingsScrollable(tester).position.pixels, atBottom);

    // And it scrolls back up.
    for (var i = 0; i < 12; i++) {
      await tester.drag(list, const Offset(0, 500));
      await tester.pump();
      if (settingsScrollable(tester).position.pixels < atBottom * 0.5) break;
    }
    expect(
      settingsScrollable(tester).position.pixels,
      lessThan(atBottom * 0.5),
    );
  });

  testWidgets('text-size slider commits once per drag, not per event', (
    tester,
  ) async {
    await pumpShell(tester);
    await tester.tap(find.text('Settings'));
    await pumpFrames(tester);
    final slider = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(Slider),
    );
    await tester.ensureVisible(slider.first);
    await pumpFrames(tester);

    var notifications = 0;
    void count() => notifications++;
    appState.addListener(count);
    addTearDown(() => appState.removeListener(count));
    final before = appState.arabicFontSize;
    // A long drag sends many move events; before the fix every one
    // notified the whole app and rewrote every preference.
    await tester.timedDrag(
      slider.first,
      const Offset(80, 0),
      const Duration(milliseconds: 600),
    );
    await pumpFrames(tester);
    expect(appState.arabicFontSize, isNot(before));
    expect(
      notifications,
      lessThanOrEqualTo(1),
      reason: 'one commit on release, was $notifications notifications',
    );
    appState.update(() => appState.arabicFontSize = before);
  });
}
