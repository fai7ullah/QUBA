import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quba/theme.dart';
import 'package:quba/widgets.dart';

Widget _app(Widget child, {bool dark = false, bool rtl = false}) => MaterialApp(
  theme: dark ? qubaDarkTheme() : qubaLightTheme(),
  home: Directionality(
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    child: Scaffold(body: child),
  ),
);

void main() {
  test('gold painter repaints only when its inputs change', () {
    const a = QubaGoldBorderPainter(dark: false, radius: 22);
    expect(
      a.shouldRepaint(const QubaGoldBorderPainter(dark: false, radius: 22)),
      isFalse,
    );
    expect(
      a.shouldRepaint(const QubaGoldBorderPainter(dark: true, radius: 22)),
      isTrue,
    );
    expect(
      a.shouldRepaint(const QubaGoldBorderPainter(dark: false, radius: 16)),
      isTrue,
    );
  });

  for (final dark in [false, true]) {
    testWidgets('GlassCard gold edge, same size, tap works (dark=$dark)', (
      t,
    ) async {
      var taps = 0;
      await t.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: GlassCard(
              onTap: () => taps++,
              child: const SizedBox(width: 200, height: 80),
            ),
          ),
          dark: dark,
        ),
      );
      expect(find.byType(QubaGoldBorder), findsOneWidget);
      // 200/80 content + default 16 padding: the border is painted
      // inside the bounds and adds no size at all.
      expect(t.getSize(find.byType(GlassCard)), const Size(232, 112));
      await t.tap(find.byType(GlassCard));
      expect(taps, 1);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('explicit borderColor keeps its solid selected line', (t) async {
    await t.pumpWidget(
      _app(
        const GlassCard(
          borderColor: Colors.red,
          child: SizedBox(width: 100, height: 40),
        ),
      ),
    );
    expect(find.byType(QubaGoldBorder), findsNothing);
  });

  testWidgets('RTL list of cards + segmented control, no overflow', (t) async {
    await t.pumpWidget(
      _app(
        ListView(
          children: [
            GlassSegmentedControl<int>(
              segments: const [
                GlassSegment(value: 0, label: 'One'),
                GlassSegment(value: 1, label: 'Two'),
              ],
              selected: 0,
              onChanged: (_) {},
            ),
            for (var i = 0; i < 30; i++)
              GlassCard(radius: 16, child: Text('Row $i')),
            // Tiny and pill surfaces must not crash the painter.
            const QubaGoldBorder(
              radius: 999,
              child: SizedBox(width: 60, height: 24),
            ),
            const QubaGoldBorder(
              radius: 22,
              child: SizedBox(width: 4, height: 4),
            ),
          ],
        ),
        rtl: true,
      ),
    );
    expect(find.byType(QubaGoldBorder), findsWidgets);
    expect(t.takeException(), isNull);
  });

  test('flat border tokens are gold in both themes', () {
    for (final p in [QubaPalette.lightPalette, QubaPalette.darkPalette]) {
      expect(p.cardBorder.r, greaterThan(p.cardBorder.b));
      expect(p.glassBorder.r, greaterThan(p.glassBorder.b));
    }
  });
}
