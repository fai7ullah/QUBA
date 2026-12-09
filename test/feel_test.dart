import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:quba/feel.dart';
import 'package:quba/i18n.dart';
import 'package:quba/theme.dart';

Widget _host(Widget child, {bool dark = false, bool reduceMotion = false}) {
  return MaterialApp(
    theme: dark ? qubaDarkTheme() : qubaLightTheme(),
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(390, 844),
        disableAnimations: reduceMotion,
      ),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  group('EmptyState', () {
    for (final dark in [false, true]) {
      testWidgets('renders title, hint and a working action (dark=$dark)', (
        tester,
      ) async {
        var tapped = 0;
        await tester.pumpWidget(
          _host(
            EmptyState(
              icon: Icons.bookmark_border_rounded,
              title: 'No bookmarks yet',
              hint: 'Tap the bookmark on any verse.',
              actionLabel: 'Open the Quran',
              onAction: () => tapped++,
            ),
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('No bookmarks yet'), findsOneWidget);
        expect(find.text('Tap the bookmark on any verse.'), findsOneWidget);
        await tester.tap(find.text('Open the Quran'));
        await tester.pumpAndSettle();
        expect(tapped, 1);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('no action button without onAction', (tester) async {
      await tester.pumpWidget(_host(const EmptyState(title: 'Empty')));
      await tester.pumpAndSettle();
      expect(find.byType(FilledButton), findsNothing);
    });
  });

  group('QubaSkeleton', () {
    for (final kind in SkeletonKind.values) {
      testWidgets('$kind lays out and shimmers without errors', (tester) async {
        await tester.pumpWidget(
          _host(
            SizedBox(
              height: 600,
              child: QubaSkeleton(kind: kind, count: 3, scrollable: true),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 700));
        expect(find.byType(SkeletonBox), findsWidgets);
        expect(tester.takeException(), isNull);
        // Unmount so the repeating shimmer controller is disposed.
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('static under reduce motion (settles)', (tester) async {
      await tester.pumpWidget(
        _host(const QubaSkeleton(count: 2), reduceMotion: true),
      );
      // pumpAndSettle would time out if the shimmer kept repeating.
      await tester.pumpAndSettle();
      expect(find.byType(SkeletonBox), findsWidgets);
    });
  });

  test('feel i18n keys exist in all five languages', () {
    for (final key in [
      'feel_loading',
      'empty_bookmarks_title',
      'empty_bookmarks_hint',
      'empty_notes_title',
      'empty_notes_hint',
      'empty_open_quran',
      'empty_qaza_title',
      'empty_clear_search',
    ]) {
      for (final lang in QubaStrings.langs) {
        expect(QubaStrings.all[key]?[lang], isNotNull, reason: '$key/$lang');
      }
    }
  });
}
