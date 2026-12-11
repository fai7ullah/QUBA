import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quba/app_state.dart';
import 'package:quba/data.dart';
import 'package:quba/main.dart';
import 'package:quba/mushaf_data.dart';
import 'package:quba/notifications.dart';
import 'package:quba/screens/extras_screen.dart';
import 'package:quba/screens/settings_screen.dart';
import 'package:quba/translation_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// vc32 (2026-12-11): the owner's phone video showed Settings moving
/// a little around Verse of the Day / Features / Backup, then
/// sticking and snapping back (build-38, Home ticker already paused).
///
/// Measured on the pre-fix code at 360x804 in the real Shell: the
/// 17-child ListView (47px headings beside 600px+ cards, default
/// 250px cache) ESTIMATED maxScrollExtent from the average height of
/// the mounted children — 3861..5178 against a true 4129 while
/// scrolling — disposed cards outside the cache, and could recreate
/// the async notification card at its waiting height (exact-alarm +
/// open-settings buttons) and shrink it when the platform answered,
/// at the cache boundary just above Daily reading. The assertions
/// below (exact constant extent, every section always mounted) fail
/// on that code and pass now: the finite page is cached whole and
/// the notification card restarts from its last-known state.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await appState.load();
    await QuranRepository.instance.load();
    await TranslationRepository.instance.load();
    await MushafData.instance.load();
    appState.onboardingDone = true;
    // A schedule result exists on a real phone; pin one so the card's
    // count row is present from the first frame.
    NotificationService.instance.lastResult = const ScheduleResult(
      scheduled: 30,
      failed: 0,
      exactAlarms: true,
    );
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

  Future<void> pumpFrames(WidgetTester tester, {int count = 12}) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpShell(WidgetTester tester) async {
    suppressListTileErrors();
    // The owner's video is 720x1608: 360x804 logical.
    tester.view.physicalSize = const Size(360, 804);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const QubaApp());
    await pumpFrames(tester, count: 15);
  }

  ScrollPosition positionOf(WidgetTester tester, Type screen) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(screen),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  const sections = [
    'Appearance',
    'Calculation',
    'Location',
    'Prayer reminders',
    'Notification permission',
    'Daily reading',
    'Features',
    'Backup & restore',
    'About QUBA',
  ];

  void expectAllMounted(WidgetTester tester, String when) {
    for (final s in sections) {
      expect(
        find.descendant(
          of: find.byType(SettingsScreen),
          matching: find.text(s, skipOffstage: false),
          skipOffstage: false,
        ),
        findsWidgets,
        reason: '"$s" must stay mounted $when (no cache disposal)',
      );
    }
  }

  testWidgets('Settings: exact extent, no disposal, full down/up, '
      'no snap-back at Features/Backup', (tester) async {
    await pumpShell(tester);
    await tester.tap(find.text('Settings').last);
    await pumpFrames(tester);
    final list = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(ListView),
    );
    // Re-fetched every time: an appState rebuild hands MaterialApp a
    // new ThemeData, so Scrollable recreates its ScrollPosition
    // (absorb() carries pixels/activity over) and a cached one is
    // stale.
    ScrollPosition pos() => positionOf(tester, SettingsScreen);
    final max = pos().maxScrollExtent;
    expect(max, greaterThan(2000));
    expect(pos().pixels, 0);
    expectAllMounted(tester, 'at the top');

    // Full top -> bottom in finger-sized drags: every drag advances,
    // the extent never changes (pre-fix it swung by 1300px+).
    var last = pos().pixels;
    for (var i = 0; i < 40 && pos().pixels < max; i++) {
      await tester.drag(list, const Offset(0, -250));
      await tester.pump();
      expect(pos().maxScrollExtent, max, reason: 'extent changed going down');
      expect(
        pos().pixels,
        greaterThan(last),
        reason: 'drag $i did not advance',
      );
      last = pos().pixels;
    }
    expect(pos().pixels, max, reason: 'must reach the real bottom');
    expectAllMounted(tester, 'at the bottom');

    // The video's area: Features/Backup. Repeated drags and flings
    // across the old cache boundary must keep moving in the dragged
    // direction and stay put afterwards.
    pos().jumpTo(max * 0.72);
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      final before = pos().pixels;
      await tester.dragFrom(const Offset(180, 350), const Offset(0, 180));
      await tester.pump();
      expect(pos().pixels, lessThan(before), reason: 'up drag $i stuck');
      final afterUp = pos().pixels;
      await pumpFrames(tester, count: 5);
      expect(pos().pixels, afterUp, reason: 'snapped back after up drag $i');

      await tester.dragFrom(const Offset(180, 350), const Offset(0, -180));
      await tester.pump();
      expect(pos().pixels, greaterThan(afterUp), reason: 'down drag $i stuck');
      final afterDown = pos().pixels;
      // Timer ticks + a whole-app rebuild + a notification re-query
      // (new schedule result) must not move the list.
      NotificationService.instance.lastResult = const ScheduleResult(
        scheduled: 30,
        failed: 0,
        exactAlarms: true,
      );
      appState.update(() {});
      await pumpFrames(tester, count: 10);
      expect(pos().pixels, afterDown, reason: 'rebuild/re-query moved list');
      expect(pos().maxScrollExtent, max);
    }
    final beforeFling = pos().pixels;
    await tester.flingFrom(const Offset(180, 350), const Offset(0, -300), 1200);
    await pumpFrames(tester, count: 25);
    expect(pos().pixels, greaterThan(beforeFling), reason: 'fling down stuck');
    final afterFling = pos().pixels;
    await pumpFrames(tester, count: 10);
    expect(pos().pixels, afterFling, reason: 'snapped back after fling');
    await tester.flingFrom(const Offset(180, 350), const Offset(0, 300), 1200);
    await pumpFrames(tester, count: 25);
    expect(pos().pixels, lessThan(afterFling), reason: 'fling up stuck');
    expect(pos().maxScrollExtent, max);
    expectAllMounted(tester, 'after flings');

    // Full bottom -> top.
    pos().jumpTo(max);
    await tester.pump();
    last = pos().pixels;
    for (var i = 0; i < 40 && pos().pixels > 0; i++) {
      await tester.drag(list, const Offset(0, 250));
      await tester.pump();
      expect(pos().maxScrollExtent, max, reason: 'extent changed going up');
      expect(
        pos().pixels,
        lessThan(last),
        reason: 'up drag $i did not advance',
      );
      last = pos().pixels;
    }
    expect(pos().pixels, 0, reason: 'must reach the real top');
    expectAllMounted(tester, 'back at the top');
  });

  testWidgets('Extras: same finite page, exact constant extent', (
    tester,
  ) async {
    await pumpShell(tester);
    await tester.tap(find.text('Extras').last);
    await pumpFrames(tester);
    final list = find.descendant(
      of: find.byType(ExtrasScreen),
      matching: find.byType(ListView),
    );
    ScrollPosition pos() => positionOf(tester, ExtrasScreen);
    final max = pos().maxScrollExtent;
    expect(max, greaterThan(0));
    for (var i = 0; i < 12 && pos().pixels < max; i++) {
      final last = pos().pixels;
      await tester.drag(list, const Offset(0, -250));
      await tester.pump();
      expect(pos().maxScrollExtent, max);
      expect(pos().pixels, greaterThan(last));
    }
    expect(pos().pixels, max);
    for (var i = 0; i < 12 && pos().pixels > 0; i++) {
      final last = pos().pixels;
      await tester.drag(list, const Offset(0, 250));
      await tester.pump();
      expect(pos().maxScrollExtent, max);
      expect(pos().pixels, lessThan(last));
    }
    expect(pos().pixels, 0);
  });
}
