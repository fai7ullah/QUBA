import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:quba/app_state.dart';
import 'package:quba/i18n.dart';
import 'package:quba/mosques/mosque_finder.dart';
import 'package:quba/notifications.dart';
import 'package:quba/sync/backup_payload.dart';
import 'package:quba/sync/backup_service.dart';
import 'package:quba/zakat/zakat.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Daily-life features: Zakat calculation and money formatting, the
/// Overpass mosque parser, the make-up (qaza) fast counter, and the
/// fasting log through backup/restore and SharedPreferences.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  ZakatCurrency cur(String code) => zakatCurrencyByCode(code)!;

  // ------------------------------------------------------------------
  group('Zakat calculation', () {
    test('silver nisab met: 2.5% of net wealth', () {
      final i = ZakatInputs(currency: 'USD', cash: 10000, debts: 2000)
        ..setPrices(gold: 100, silver: 1);
      final r = ZakatResult.compute(i);
      expect(r.totalAssets, 10000);
      expect(r.netWealth, 8000);
      expect(r.nisab, closeTo(612.36, 1e-9));
      expect(r.meetsNisab, isTrue);
      expect(r.due, closeTo(200, 1e-9));
    });

    test('gold and silver holdings are valued at the entered prices', () {
      final i = ZakatInputs(
        currency: 'USD',
        goldGrams: 10,
        silverGrams: 100,
        business: 500,
        receivables: 250,
      )..setPrices(gold: 100, silver: 2);
      final r = ZakatResult.compute(i);
      expect(r.goldValue, 1000);
      expect(r.silverValue, 200);
      expect(r.totalAssets, 1950);
    });

    test('gold nisab: below threshold owes nothing', () {
      final i = ZakatInputs(currency: 'USD', cash: 8000, nisabBasis: 'gold')
        ..setPrices(gold: 100, silver: 1);
      final r = ZakatResult.compute(i);
      expect(r.nisab, closeTo(8748, 1e-9));
      expect(r.meetsNisab, isFalse);
      expect(r.due, 0);
    });

    test('exactly at the nisab is due', () {
      final i = ZakatInputs(currency: 'USD', cash: 612.36)
        ..setPrices(gold: 100, silver: 1);
      final r = ZakatResult.compute(i);
      expect(r.meetsNisab, isTrue);
      expect(r.due, closeTo(15.309, 1e-9));
    });

    test('debts larger than assets give negative net and nothing due', () {
      final i = ZakatInputs(currency: 'USD', cash: 100, debts: 500)
        ..setPrices(gold: 100, silver: 1);
      final r = ZakatResult.compute(i);
      expect(r.netWealth, -400);
      expect(r.due, 0);
    });

    test('zero metal price never meets the nisab', () {
      final i = ZakatInputs(currency: 'USD', cash: 1e9)
        ..setPrices(gold: 0, silver: 0);
      expect(ZakatResult.compute(i).meetsNisab, isFalse);
    });

    test('typed prices are kept per currency; others use the estimate', () {
      final i = ZakatInputs(currency: 'AFN');
      expect(i.pricesAreDefault, isTrue);
      expect(i.goldPrice, ZakatRules.defaultGoldPrice(cur('AFN')));
      i.setPrices(gold: 9000);
      expect(i.pricesAreDefault, isFalse);
      expect(i.goldPrice, 9000);
      // Silver kept the estimate it showed.
      expect(i.silverPrice, ZakatRules.defaultSilverPrice(cur('AFN')));
      i.currency = 'PKR';
      expect(i.pricesAreDefault, isTrue);
      i.currency = 'AFN';
      expect(i.goldPrice, 9000);
    });

    test('inputs JSON round trip, and bad values are sanitised', () {
      final i = ZakatInputs(
        currency: 'SAR',
        cash: 1234.5,
        goldGrams: 3,
        silverGrams: 4,
        business: 5,
        receivables: 6,
        debts: 7,
        nisabBasis: 'gold',
      )..setPrices(gold: 400, silver: 5);
      final back = ZakatInputs.fromJson(
        jsonDecode(jsonEncode(i.toJson())) as Map<String, dynamic>,
        cur('USD'),
      );
      expect(back.toJson(), i.toJson());

      final bad = ZakatInputs.fromJson({
        'currency': 'XXX',
        'cash': -5,
        'gold_g': 'ten',
        'nisab': 'platinum',
        'prices': {
          'ZZZ': [1, 2],
          'USD': [1],
        },
      }, cur('EUR'));
      expect(bad.currency, 'EUR');
      expect(bad.cash, 0);
      expect(bad.goldGrams, 0);
      expect(bad.nisabBasis, 'silver');
      expect(bad.prices, isEmpty);
    });
  });

  group('Zakat currencies and formatting', () {
    test('every currency code is unique and ISO-shaped', () {
      final codes = zakatCurrencies.map((c) => c.code).toList();
      expect(codes.toSet().length, codes.length);
      for (final c in codes) {
        expect(RegExp(r'^[A-Z]{3}$').hasMatch(c), isTrue, reason: c);
      }
      expect(codes.length, greaterThanOrEqualTo(50));
    });

    test('device country picks its currency, unknown falls back to USD', () {
      expect(zakatCurrencyForCountry('AF').code, 'AFN');
      expect(zakatCurrencyForCountry('de').code, 'EUR');
      expect(zakatCurrencyForCountry('PS').code, 'JOD');
      expect(zakatCurrencyForCountry('AQ').code, 'USD');
      expect(zakatCurrencyForCountry(null).code, 'USD');
      expect(zakatCurrencyForCountry('').code, 'USD');
    });

    test('formatAmount groups thousands and rounds to the decimals', () {
      expect(formatAmount(0, 2), '0.00');
      expect(formatAmount(999, 0), '999');
      expect(formatAmount(1000, 0), '1,000');
      expect(formatAmount(1234567.891, 2), '1,234,567.89');
      expect(formatAmount(1234.5678, 3), '1,234.568');
      expect(formatAmount(-1500.5, 2), '-1,500.50');
      expect(formatAmount(double.nan, 2), '0.00');
      expect(formatAmount(double.infinity, 0), '0');
    });

    test('formatMoney places the symbol and isolates the number', () {
      expect(formatMoney(1250, cur('USD')), '\u2066\$1,250.00\u2069');
      expect(formatMoney(1250, cur('AFN')), '\u20661,250.00 ؋\u2069');
      expect(formatMoney(1.5, cur('KWD')), '\u20661.500 د.ك\u2069');
      expect(formatMoney(15000.4, cur('IDR')), '\u2066Rp15,000\u2069');
    });

    test('default metal prices are positive for every currency', () {
      for (final c in zakatCurrencies) {
        expect(ZakatRules.defaultGoldPrice(c), greaterThan(0), reason: c.code);
        expect(
          ZakatRules.defaultSilverPrice(c),
          greaterThan(0),
          reason: c.code,
        );
      }
    });
  });

  // ------------------------------------------------------------------
  group('Mosque result parsing', () {
    const lat = 34.5553;
    const lng = 69.2075;

    String body(List<Map<String, Object?>> elements) =>
        jsonEncode({'elements': elements});

    test('nodes and ways (centre) parse, sorted by distance', () {
      final list = MosqueFinder.parse(
        body([
          {
            'type': 'way',
            'id': 2,
            'center': {'lat': 34.5653, 'lon': 69.2075},
            'tags': {'name': 'Far Masjid'},
          },
          {
            'type': 'node',
            'id': 1,
            'lat': 34.5563,
            'lon': 69.2075,
            'tags': {'name': 'Near Masjid'},
          },
        ]),
        lat,
        lng,
      )!;
      expect(list.map((m) => m.name), ['Near Masjid', 'Far Masjid']);
      expect(list.first.id, 'node/1');
      expect(list.last.id, 'way/2');
      expect(list.first.distanceM, closeTo(111, 2));
      expect(list.last.distanceM, closeTo(1112, 5));
    });

    test('localised name preferred, then name, then name:en, else null', () {
      final list = MosqueFinder.parse(
        body([
          {
            'type': 'node',
            'id': 1,
            'lat': lat,
            'lon': lng,
            'tags': {'name': 'Masjid A', 'name:ps': 'جومات الف'},
          },
          {
            'type': 'node',
            'id': 2,
            'lat': lat + 0.001,
            'lon': lng,
            'tags': {'name:en': 'English only'},
          },
          {
            'type': 'node',
            'id': 3,
            'lat': lat + 0.002,
            'lon': lng,
            'tags': {'name': '  '},
          },
        ]),
        lat,
        lng,
        lang: 'ps',
      )!;
      expect(list.map((m) => m.name), ['جومات الف', 'English only', null]);
    });

    test('same-named duplicates within 60 m collapse to one', () {
      final list = MosqueFinder.parse(
        body([
          {
            'type': 'node',
            'id': 1,
            'lat': lat,
            'lon': lng,
            'tags': {'name': 'Twin'},
          },
          {
            'type': 'way',
            'id': 9,
            'center': {'lat': lat + 0.0002, 'lon': lng},
            'tags': {'name': 'Twin'},
          },
          {
            'type': 'node',
            'id': 3,
            'lat': lat + 0.0002,
            'lon': lng,
            'tags': {'name': 'Other'},
          },
        ]),
        lat,
        lng,
      )!;
      expect(list.map((m) => m.id), ['node/1', 'node/3']);
    });

    test('elements without coordinates are skipped; results are capped', () {
      final els = <Map<String, Object?>>[
        {'type': 'relation', 'id': 1, 'tags': {}},
        {'type': 'node', 'id': 2, 'lat': 'x', 'lon': 1},
        for (var i = 0; i < 80; i++)
          {
            'type': 'node',
            'id': 100 + i,
            'lat': lat + i * 0.001,
            'lon': lng,
            'tags': {'name': 'M$i'},
          },
      ];
      final list = MosqueFinder.parse(body(els), lat, lng)!;
      expect(list.length, MosqueFinder.maxResults);
      expect(list.first.name, 'M0');
    });

    test('HTML error pages and wrong shapes return null; empty is []', () {
      expect(MosqueFinder.parse('<html>busy</html>', lat, lng), isNull);
      expect(MosqueFinder.parse('[1,2]', lat, lng), isNull);
      expect(MosqueFinder.parse('{"remark":"x"}', lat, lng), isNull);
      expect(MosqueFinder.parse('{"elements":[]}', lat, lng), isEmpty);
    });

    test('query and links are well formed', () {
      final q = MosqueFinder.query(lat, lng, 5000);
      expect(q, contains('"amenity"="place_of_worship"'));
      expect(q, contains('"religion"="muslim"'));
      expect(q, contains('around:5000,34.555300,69.207500'));
      expect(
        MosqueFinder.directionsUri(lat, lng).toString(),
        'https://www.google.com/maps/dir/?api=1'
        '&destination=34.555300,69.207500&travelmode=walking',
      );
      final geo = MosqueFinder.geoUri(lat, lng, 'Masjid (Old) & Co');
      expect(geo.scheme, 'geo');
      expect(geo.toString(), contains('Masjid%20(Old)%20%26%20Co'));
    });

    test('haversine distance is symmetric and zero at a point', () {
      expect(MosqueFinder.distanceMeters(lat, lng, lat, lng), 0);
      final a = MosqueFinder.distanceMeters(lat, lng, 21.4225, 39.8262);
      final b = MosqueFinder.distanceMeters(21.4225, 39.8262, lat, lng);
      expect(a, closeTo(b, 1e-6));
      // One degree of latitude on a 6371 km sphere is 111.195 km.
      expect(MosqueFinder.distanceMeters(0, 0, 1, 0), closeTo(111194.9, 0.5));
    });
  });

  // ------------------------------------------------------------------
  group('Make-up (qaza) counter', () {
    test('+/- moves remaining by one and never goes below zero', () {
      final s = AppState();
      expect(s.qazaRemaining, 0);
      s.adjustQazaRemaining(-1);
      expect(s.qazaRemaining, 0);
      expect(s.qazaOwedTotal, 0);
      s.adjustQazaRemaining(1);
      s.adjustQazaRemaining(1);
      s.adjustQazaRemaining(1);
      expect(s.qazaRemaining, 3);
      s.adjustQazaRemaining(-1);
      expect(s.qazaRemaining, 2);
    });

    test('logging a make-up fast takes one off; clearing puts it back', () {
      final s = AppState();
      s.adjustQazaRemaining(3);
      s.setFast(DateTime(2026, 12, 1), 'qaza');
      expect(s.qazaMadeUp, 1);
      expect(s.qazaRemaining, 2);
      s.setFast(DateTime(2026, 12, 2), 'qaza');
      expect(s.qazaRemaining, 1);
      // Changing a day to another type undoes its make-up.
      s.setFast(DateTime(2026, 12, 2), 'sunnah');
      expect(s.qazaRemaining, 2);
      s.setFast(DateTime(2026, 12, 1), null);
      expect(s.qazaMadeUp, 0);
      expect(s.qazaRemaining, 3);
    });

    test('more make-ups than owed clamp remaining at zero', () {
      final s = AppState();
      s.adjustQazaRemaining(1);
      s.setFast(DateTime(2026, 12, 1), 'qaza');
      s.setFast(DateTime(2026, 12, 2), 'qaza');
      expect(s.qazaRemaining, 0);
      // The counter re-bases on what was made up.
      s.adjustQazaRemaining(1);
      expect(s.qazaRemaining, 1);
      expect(s.qazaOwedTotal, 3);
    });

    test('unknown fast types are ignored', () {
      final s = AppState();
      s.setFast(DateTime(2026, 12, 1), 'bogus');
      expect(s.fastLog, isEmpty);
    });

    test('counts by month, year and type', () {
      final s = AppState();
      s.setFast(DateTime(2026, 3, 1), 'ramadan');
      s.setFast(DateTime(2026, 3, 2), 'ramadan');
      s.setFast(DateTime(2026, 12, 7), 'sunnah');
      s.setFast(DateTime(2025, 12, 7), 'qaza');
      expect(s.fastOn(DateTime(2026, 3, 2)), 'ramadan');
      expect(s.fastOn(DateTime(2026, 3, 3)), isNull);
      expect(s.fastCount(year: 2026, month: 3), 2);
      expect(s.fastCount(year: 2026, month: 3, type: 'sunnah'), 0);
      expect(s.fastCount(year: 2026), 3);
      expect(s.fastCount(year: 2025, type: 'qaza'), 1);
      expect(s.fastTotal(), 4);
      expect(s.fastTotal('ramadan'), 2);
    });
  });

  // ------------------------------------------------------------------
  group('Fasting log persistence and backup', () {
    AppState fastingState() {
      final s = AppState();
      s.fastLog = {
        '2026-03-01': 'ramadan',
        '2026-12-07': 'sunnah',
        '2026-12-08': 'qaza',
      };
      s.qazaOwedTotal = 5;
      return s;
    }

    test('backup JSON round trip restores the log and make-up total', () {
      final json = BackupService.buildBackupJson(fastingState());
      final data =
          (jsonDecode(json) as Map<String, dynamic>)['data']
              as Map<String, dynamic>;
      expect(data['fast_log'], {
        '2026-03-01': 'ramadan',
        '2026-12-07': 'sunnah',
        '2026-12-08': 'qaza',
      });
      expect(data['qaza_owed_total'], 5);

      final restored = AppState();
      expect(BackupService.restoreFromJson(json, restored).ok, isTrue);
      expect(restored.fastLog, fastingState().fastLog);
      expect(restored.qazaOwedTotal, 5);
      expect(restored.qazaRemaining, 4);
    });

    test('bad entries are dropped; negative totals are ignored', () {
      final target = AppState()..qazaOwedTotal = 2;
      final ok = BackupPayload.apply(target, {
        'fast_log': {
          '2026-12-07': 'sunnah',
          '2026-12-08': 'feast',
          'yesterday': 'ramadan',
          '2026-12-09': 3,
        },
        'qaza_owed_total': -4,
      });
      expect(ok, isTrue);
      expect(target.fastLog, {'2026-12-07': 'sunnah'});
      expect(target.qazaOwedTotal, 2);
    });

    test('an older backup without fasting keys leaves the log alone', () {
      final target = fastingState();
      final ok = BackupPayload.apply(target, {
        'bookmarks': ['1:1'],
      });
      expect(ok, isTrue);
      expect(target.fastLog, fastingState().fastLog);
      expect(target.qazaOwedTotal, 5);
    });

    test('SharedPreferences save -> load keeps the fasting data', () async {
      final s = AppState();
      await s.load();
      s.setFast(DateTime(2026, 12, 7), 'sunnah');
      s.setFast(DateTime(2026, 12, 8), 'qaza');
      s.adjustQazaRemaining(2);
      s.update(() => s.fastReminder = true);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final again = AppState();
      await again.load();
      expect(again.fastLog, {'2026-12-07': 'sunnah', '2026-12-08': 'qaza'});
      expect(again.qazaOwedTotal, 3);
      expect(again.qazaRemaining, 2);
      expect(again.fastReminder, isTrue);
    });
  });

  // ------------------------------------------------------------------
  group('Daily-life strings', () {
    test('keys built at runtime all exist (no raw keys on screen)', () {
      final keys = <String>[
        for (final c in zakatCurrencies) c.nameKey,
        for (final t in AppState.fastTypes) ...[
          'fast_type_$t',
          'fast_type_${t}_desc',
        ],
        'fast_reason_arafah',
        'fast_reason_ashura',
        'fast_reason_white_days',
        'fast_reason_monday',
        'fast_reason_thursday',
        'fast_notif_mon_title',
        'fast_notif_thu_title',
        'mosques_turn_on',
        'mosques_retry',
        'mosques_use_saved',
      ];
      for (final k in keys) {
        expect(QubaStrings.all.containsKey(k), isTrue, reason: k);
        for (final lang in QubaStrings.langs) {
          expect(QubaStrings.get(lang, k), isNot(k), reason: '$k/$lang');
        }
      }
    });
  });

  // ------------------------------------------------------------------
  group('Fasting reminder timing', () {
    test('20 min after Isha, capped at 22:30, never before Maghrib', () {
      final d = DateTime(2026, 12, 6);
      DateTime t(int h, int m) => d.add(Duration(hours: h, minutes: m));
      expect(
        NotificationService.fastingReminderTime(t(17, 0), t(18, 30)),
        t(18, 50),
      );
      expect(
        NotificationService.fastingReminderTime(t(21, 0), t(22, 25)),
        t(22, 30),
      );
      // Isha late enough to roll past midnight is pulled back to 22:30.
      expect(
        NotificationService.fastingReminderTime(t(21, 30), t(23, 50)),
        t(22, 30),
      );
    });

    test('reminder ids stay in the 4000 block', () {
      expect(NotificationService.fastingId(0), 4000);
      expect(
        NotificationService.fastingId(NotificationService.fastingDays - 1),
        4013,
      );
    });
  });
}
