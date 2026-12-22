import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quba/screens/live_haramain_screen.dart';

void main() {
  group('2026-12-22 after build-42 round', () {
    test('live embed identifies the app (Error 153 fix)', () {
      for (final id in [
        LiveHaramainScreen.makkahChannelId,
        LiveHaramainScreen.madinahChannelId,
      ]) {
        final html = LiveHaramainScreen.embedHtml(id);
        expect(html, contains('youtube.com/embed/live_stream?channel=$id'));
        expect(html, contains('origin=https://com.quba.app'));
        expect(html, contains('<iframe'));
      }
      final src = File(
        'lib/screens/live_haramain_screen.dart',
      ).readAsStringSync();
      expect(src, contains('baseUrl: LiveHaramainScreen.embedOrigin'));
      expect(src, isNot(contains('loadRequest(Uri.parse')));
    });

    test('Extras is the center nav tab, Hadith kept', () {
      final src = File('lib/main.dart').readAsStringSync();
      final items = src.substring(src.indexOf('static const _items'));
      final order = [
        "'home'",
        "'quran'",
        "'extras'",
        "'hadith'",
        "'settings'",
      ].map(items.indexOf).toList();
      expect(order, orderedEquals([...order]..sort()));
      expect(src, contains("ValueKey('nav-extras-center')"));
      expect(src, contains('ExtrasScreen(onOpenFeature: _openFeatureKey)'));
      // Pages list: Extras before Hadith, Hadith back index 3.
      expect(
        src.indexOf('ExtrasScreen(onOpenFeature'),
        lessThan(src.indexOf('HadithScreen(backController: _tabBack[3])')),
      );
    });

    test('Haramain card sits below Verse of the Day on Home', () {
      final src = File('lib/screens/home_screen.dart').readAsStringSync();
      final sections = src.substring(src.indexOf('final sections'));
      expect(
        sections.indexOf('_verseOfDayCard'),
        lessThan(sections.indexOf('_liveHaramainCard')),
      );
      expect(
        sections.indexOf('_nextPrayerCard'),
        lessThan(sections.indexOf('_continueReadingCard')),
      );
      // Home Hadith shortcuts point at the new Hadith tab index.
      expect(src, contains('widget.onGoTab(3)'));
      expect(src, isNot(contains('widget.onGoTab(2)')));
    });
  });
}
