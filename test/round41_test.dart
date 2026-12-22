import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quba/analytics.dart';
import 'package:quba/app_state.dart';
import 'package:quba/cities.dart';
import 'package:quba/i18n.dart';
import 'package:quba/screens/downloads_screen.dart';
import 'package:quba/screens/live_haramain_screen.dart';
import 'package:quba/screens/onboarding_screen.dart';
import 'package:quba/security_check.dart';
import 'package:quba/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('2026-12-22 round', () {
    test('new i18n keys exist in all five languages', () {
      for (final key in [
        'live_haramain',
        'downloads_title',
        'onboard_download_title',
        'privacy_body',
        'analytics_title',
        'tamper_body',
        'offline_not_downloaded_body',
      ]) {
        for (final lang in QubaStrings.langs) {
          expect(QubaStrings.get(lang, key), isNot(key), reason: '$key/$lang');
        }
      }
    });

    test('cities include Herat and Makkah with sane coordinates', () {
      final herat = qubaCities.firstWhere((c) => c.name == 'Herat');
      expect(herat.lat, closeTo(34.35, 0.1));
      expect(herat.lng, closeTo(62.20, 0.1));
      expect(qubaCities.any((c) => c.name == 'Makkah'), isTrue);
      expect(qubaCities.any((c) => c.name == 'Madinah'), isTrue);
    });

    test('dark palette is near-black, darker than build-40', () {
      // Build-40 nightBg was 0xFF071E16.
      expect(
        QubaPalette.darkPalette.bg.computeLuminance(),
        lessThan(const Color(0xFF071E16).computeLuminance()),
      );
      expect(
        QubaPalette.darkPalette.bgBottom.computeLuminance(),
        lessThan(const Color(0xFF0A2A20).computeLuminance()),
      );
      // Cream text still readable on it.
      expect(QubaPalette.darkPalette.ink.computeLuminance(), greaterThan(0.7));
    });

    test('Live Haramain uses official channel live embeds', () {
      expect(
        LiveHaramainScreen.embedUrl(LiveHaramainScreen.makkahChannelId),
        contains('youtube.com/embed/live_stream?channel=UCos52azQNBgW63_9uDJoPDA'),
      );
      expect(
        LiveHaramainScreen.watchUrl(LiveHaramainScreen.madinahChannelId),
        'https://www.youtube.com/channel/UCROKYPep-UuODNwyipe6JMw/live',
      );
    });

    test('formatBytes labels sizes honestly', () {
      expect(formatBytes(1789964739), '1.79 GB');
      expect(formatBytes(5000000), '5 MB');
      expect(formatBytes(0), '0 B');
    });

    test('tamper check expects the stable build-40 signer', () {
      expect(
        SecurityCheck.expectedSignerSha256,
        '90135b5875afd0cc162ad0ddc161bf72a4d0071926eed3a17a4af3eb0908a40e',
      );
    });

    test('fresh install is gated; existing user is not re-gated', () async {
      SharedPreferences.setMockInitialValues({});
      await appState.load();
      expect(appState.languageChosen, isFalse);
      expect(appState.locationChosen, isFalse);
      expect(appState.setupComplete, isFalse);

      SharedPreferences.setMockInitialValues({'onboarding_done': true});
      await appState.load();
      expect(appState.languageChosen, isTrue);
      expect(appState.locationChosen, isTrue);
      expect(appState.setupComplete, isTrue);
    });

    test('analytics queues anonymously and honours opt-out', () async {
      SharedPreferences.setMockInitialValues({'onboarding_done': true});
      await appState.load();
      appState.analyticsOptOut = false;
      await Analytics.instance.log('app_open');
      expect(await Analytics.instance.queuedCount(), greaterThan(0));
      final before = await Analytics.instance.queuedCount();
      appState.analyticsOptOut = true;
      await Analytics.instance.log('app_open');
      expect(await Analytics.instance.queuedCount(), before);
      appState.analyticsOptOut = false;
    });

    testWidgets('onboarding Next disabled until language chosen', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await appState.load();
      await tester.pumpWidget(
        MaterialApp(
          theme: qubaLightTheme(rtlUi: false),
          home: OnboardingScreen(onDone: () {}),
        ),
      );
      await tester.pump();
      final next = find.widgetWithText(FilledButton, tr('onboard_next'));
      expect(next, findsOneWidget);
      expect(tester.widget<FilledButton>(next).onPressed, isNull);
      // Choose Pashto: whole UI language switches + Next enables.
      await tester.tap(find.text('پښتو'));
      await tester.pump();
      expect(appState.lang, 'ps');
      expect(appState.languageChosen, isTrue);
      final next2 = find.byType(FilledButton).last;
      expect(tester.widget<FilledButton>(next2).onPressed, isNotNull);
    });
  });
}
