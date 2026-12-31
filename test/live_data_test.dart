import 'package:flutter_test/flutter_test.dart';
import 'package:quba/live_data.dart';
import 'package:quba/zakat/zakat.dart';

void main() {
  group('MoonPhase (offline)', () {
    test('known new moon 2000-01-06 is phase 0, dark', () {
      final m = MoonPhase.at(DateTime.utc(2000, 1, 6, 18, 14));
      expect(m.phaseIndex, 0);
      expect(m.illumination, closeTo(0, 0.01));
      expect(m.ageDays, closeTo(0, 0.01));
    });
    test('half a synodic month later is full', () {
      final m = MoonPhase.at(
        DateTime.utc(2000, 1, 6, 18, 14)
            .add(const Duration(days: 14, hours: 18)),
      );
      expect(m.phaseIndex, 4);
      expect(m.illumination, greaterThan(0.98));
    });
    test('2026-12-30 evening is last quarter, half lit', () {
      final m = MoonPhase.at(DateTime.utc(2026, 12, 30, 19));
      expect(m.phaseIndex, 6);
      expect(m.illumination, closeTo(0.5, 0.05));
    });
  });

  group('MetalPrices', () {
    test('per-gram conversion uses live rate, falls back bundled', () {
      final p = MetalPrices(
        goldUsdPerGram: 100,
        silverUsdPerGram: 1,
        usdRates: {'AFN': 66.87},
        fetchedAt: _epoch,
      );
      expect(p.goldPerGram('AFN', 66.09), closeTo(6687, 0.01));
      expect(p.silverPerGram('AFN', 66.09), closeTo(66.87, 0.01));
      expect(p.goldPerGram('PKR', 276.41), closeTo(27641, 0.01));
    });
    test('JSON round trip', () {
      final p = MetalPrices(
        goldUsdPerGram: 113.4,
        silverUsdPerGram: 1.31,
        usdRates: {'AFN': 66.87},
        fetchedAt: _epoch,
      );
      final back = MetalPrices.fromJson(p.toJson())!;
      expect(back.goldUsdPerGram, 113.4);
      expect(back.usdRates['AFN'], 66.87);
    });
  });

  test('nisab is 85 g gold / 595 g silver, user chooses basis', () {
    expect(ZakatRules.nisabGoldGrams, 85);
    expect(ZakatRules.nisabSilverGrams, 595);
    final gold = ZakatInputs(currency: 'USD', cash: 9000, nisabBasis: 'gold')
      ..setPrices(gold: 100, silver: 1);
    expect(ZakatResult.compute(gold).nisab, 8500);
    final silver = ZakatInputs(currency: 'USD', cash: 9000)
      ..setPrices(gold: 100, silver: 1);
    expect(ZakatResult.compute(silver).nisab, 595);
  });

  test('weather code labels', () {
    expect(WeatherNow(tempC: 10, weatherCode: 0).labelKey,
        'weather_clear');
    expect(WeatherNow(tempC: 10, weatherCode: 61).labelKey,
        'weather_rain');
    expect(WeatherNow(tempC: 0, weatherCode: 71).labelKey,
        'weather_snow');
  });
}

final _epoch = DateTime.fromMillisecondsSinceEpoch(0);
