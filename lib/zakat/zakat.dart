import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:shared_preferences/shared_preferences.dart';

/// One currency the Zakat calculator can work in. Amounts and metal
/// prices are typed by the user in this currency, so no exchange rates
/// are used for the calculation itself. [usdRate] (units per 1 USD,
/// ExchangeRate-API open snapshot of 2026-12-07) is used ONLY to
/// pre-fill an approximate default metal price for a currency the user
/// has not priced yet; the screen asks the user to replace it with the
/// day's local price.
class ZakatCurrency {
  const ZakatCurrency(
    this.code,
    this.symbol, {
    required this.decimals,
    required this.symbolAfter,
    required this.usdRate,
    required this.countries,
  });

  /// ISO 4217 code ("USD").
  final String code;

  /// Display symbol ("$", "؋", "ر.س").
  final String symbol;

  /// Digits shown after the decimal point (0 for currencies whose
  /// minor unit is not used in practice, 3 for the Gulf dinars).
  final int decimals;

  /// True when the symbol follows the number ("1,250 ؋", "100 kr").
  final bool symbolAfter;

  /// Units per 1 USD in the bundled snapshot (defaults only).
  final double usdRate;

  /// ISO 3166 country codes that use this currency (locale default).
  final List<String> countries;

  /// i18n key of the currency's name.
  String get nameKey => 'cur_$code';
}

/// The currencies offered in the picker.
const List<ZakatCurrency> zakatCurrencies = [
  ZakatCurrency(
    'AFN',
    '؋',
    decimals: 2,
    symbolAfter: true,
    usdRate: 66.092335,
    countries: ['AF'],
  ),
  ZakatCurrency(
    'USD',
    '\$',
    decimals: 2,
    symbolAfter: false,
    usdRate: 1,
    countries: [
      'US',
      'EC',
      'SV',
      'PA',
      'PR',
      'GU',
      'AS',
      'VI',
      'TL',
      'FM',
      'MH',
      'PW',
      'ZW',
    ],
  ),
  ZakatCurrency(
    'EUR',
    '€',
    decimals: 2,
    symbolAfter: false,
    usdRate: 0.924166,
    countries: [
      'DE',
      'FR',
      'IT',
      'ES',
      'PT',
      'NL',
      'BE',
      'LU',
      'IE',
      'AT',
      'FI',
      'GR',
      'SK',
      'SI',
      'EE',
      'LV',
      'LT',
      'MT',
      'CY',
      'HR',
      'AD',
      'MC',
      'SM',
      'VA',
      'ME',
      'XK',
    ],
  ),
  ZakatCurrency(
    'GBP',
    '£',
    decimals: 2,
    symbolAfter: false,
    usdRate: 0.770316,
    countries: ['GB', 'IM', 'JE', 'GG'],
  ),
  ZakatCurrency(
    'SAR',
    'ر.س',
    decimals: 2,
    symbolAfter: true,
    usdRate: 3.75,
    countries: ['SA'],
  ),
  ZakatCurrency(
    'AED',
    'د.إ',
    decimals: 2,
    symbolAfter: true,
    usdRate: 3.6725,
    countries: ['AE'],
  ),
  ZakatCurrency(
    'PKR',
    'Rs',
    decimals: 2,
    symbolAfter: false,
    usdRate: 276.412969,
    countries: ['PK'],
  ),
  ZakatCurrency(
    'INR',
    '₹',
    decimals: 2,
    symbolAfter: false,
    usdRate: 93.155299,
    countries: ['IN', 'BT'],
  ),
  ZakatCurrency(
    'BDT',
    '৳',
    decimals: 2,
    symbolAfter: false,
    usdRate: 124.950011,
    countries: ['BD'],
  ),
  ZakatCurrency(
    'IRR',
    '﷼',
    decimals: 0,
    symbolAfter: true,
    usdRate: 1730631.889956,
    countries: ['IR'],
  ),
  ZakatCurrency(
    'TRY',
    '₺',
    decimals: 2,
    symbolAfter: false,
    usdRate: 50.992069,
    countries: ['TR'],
  ),
  ZakatCurrency(
    'EGP',
    'E£',
    decimals: 2,
    symbolAfter: false,
    usdRate: 53.922479,
    countries: ['EG'],
  ),
  ZakatCurrency(
    'MYR',
    'RM',
    decimals: 2,
    symbolAfter: false,
    usdRate: 4.187822,
    countries: ['MY'],
  ),
  ZakatCurrency(
    'IDR',
    'Rp',
    decimals: 0,
    symbolAfter: false,
    usdRate: 18407.152006,
    countries: ['ID'],
  ),
  ZakatCurrency(
    'QAR',
    'ر.ق',
    decimals: 2,
    symbolAfter: true,
    usdRate: 3.64,
    countries: ['QA'],
  ),
  ZakatCurrency(
    'KWD',
    'د.ك',
    decimals: 3,
    symbolAfter: true,
    usdRate: 0.309415,
    countries: ['KW'],
  ),
  ZakatCurrency(
    'OMR',
    'ر.ع.',
    decimals: 3,
    symbolAfter: true,
    usdRate: 0.384497,
    countries: ['OM'],
  ),
  ZakatCurrency(
    'BHD',
    'د.ب',
    decimals: 3,
    symbolAfter: true,
    usdRate: 0.376,
    countries: ['BH'],
  ),
  ZakatCurrency(
    'JOD',
    'د.ا',
    decimals: 3,
    symbolAfter: true,
    usdRate: 0.709,
    countries: ['JO', 'PS'],
  ),
  ZakatCurrency(
    'MAD',
    'د.م.',
    decimals: 2,
    symbolAfter: true,
    usdRate: 10.179732,
    countries: ['MA', 'EH'],
  ),
  ZakatCurrency(
    'DZD',
    'د.ج',
    decimals: 2,
    symbolAfter: true,
    usdRate: 138.80198,
    countries: ['DZ'],
  ),
  ZakatCurrency(
    'TND',
    'د.ت',
    decimals: 3,
    symbolAfter: true,
    usdRate: 3.094867,
    countries: ['TN'],
  ),
  ZakatCurrency(
    'NGN',
    '₦',
    decimals: 2,
    symbolAfter: false,
    usdRate: 1363.642088,
    countries: ['NG'],
  ),
  ZakatCurrency(
    'KES',
    'KSh',
    decimals: 2,
    symbolAfter: false,
    usdRate: 130.202811,
    countries: ['KE'],
  ),
  ZakatCurrency(
    'ZAR',
    'R',
    decimals: 2,
    symbolAfter: false,
    usdRate: 17.426743,
    countries: ['ZA', 'LS', 'NA'],
  ),
  ZakatCurrency(
    'CAD',
    'CA\$',
    decimals: 2,
    symbolAfter: false,
    usdRate: 1.423113,
    countries: ['CA'],
  ),
  ZakatCurrency(
    'AUD',
    'A\$',
    decimals: 2,
    symbolAfter: false,
    usdRate: 1.519025,
    countries: ['AU', 'KI', 'NR', 'TV'],
  ),
  ZakatCurrency(
    'NZD',
    'NZ\$',
    decimals: 2,
    symbolAfter: false,
    usdRate: 1.859148,
    countries: ['NZ', 'CK', 'NU'],
  ),
  ZakatCurrency(
    'CHF',
    'CHF',
    decimals: 2,
    symbolAfter: false,
    usdRate: 0.852943,
    countries: ['CH', 'LI'],
  ),
  ZakatCurrency(
    'SEK',
    'kr',
    decimals: 2,
    symbolAfter: true,
    usdRate: 10.378019,
    countries: ['SE'],
  ),
  ZakatCurrency(
    'NOK',
    'kr',
    decimals: 2,
    symbolAfter: true,
    usdRate: 9.923325,
    countries: ['NO', 'SJ'],
  ),
  ZakatCurrency(
    'DKK',
    'kr',
    decimals: 2,
    symbolAfter: true,
    usdRate: 6.914342,
    countries: ['DK', 'GL', 'FO'],
  ),
  ZakatCurrency(
    'JPY',
    '¥',
    decimals: 0,
    symbolAfter: false,
    usdRate: 160.72343,
    countries: ['JP'],
  ),
  ZakatCurrency(
    'CNY',
    'CN¥',
    decimals: 2,
    symbolAfter: false,
    usdRate: 6.674023,
    countries: ['CN'],
  ),
  ZakatCurrency(
    'RUB',
    '₽',
    decimals: 2,
    symbolAfter: true,
    usdRate: 83.176102,
    countries: ['RU'],
  ),
  ZakatCurrency(
    'UZS',
    'soʻm',
    decimals: 0,
    symbolAfter: true,
    usdRate: 11954.901821,
    countries: ['UZ'],
  ),
  ZakatCurrency(
    'TJS',
    'SM',
    decimals: 2,
    symbolAfter: true,
    usdRate: 9.319579,
    countries: ['TJ'],
  ),
  ZakatCurrency(
    'KZT',
    '₸',
    decimals: 2,
    symbolAfter: true,
    usdRate: 457.913306,
    countries: ['KZ'],
  ),
  ZakatCurrency(
    'AZN',
    '₼',
    decimals: 2,
    symbolAfter: true,
    usdRate: 1.700607,
    countries: ['AZ'],
  ),
  ZakatCurrency(
    'SGD',
    'S\$',
    decimals: 2,
    symbolAfter: false,
    usdRate: 1.295633,
    countries: ['SG'],
  ),
  ZakatCurrency(
    'BND',
    'B\$',
    decimals: 2,
    symbolAfter: false,
    usdRate: 1.295631,
    countries: ['BN'],
  ),
  ZakatCurrency(
    'LKR',
    'Rs',
    decimals: 2,
    symbolAfter: false,
    usdRate: 332.590557,
    countries: ['LK'],
  ),
  ZakatCurrency(
    'NPR',
    'रु',
    decimals: 2,
    symbolAfter: false,
    usdRate: 149.051043,
    countries: ['NP'],
  ),
  ZakatCurrency(
    'MVR',
    'Rf',
    decimals: 2,
    symbolAfter: false,
    usdRate: 15.436798,
    countries: ['MV'],
  ),
  ZakatCurrency(
    'IQD',
    'ع.د',
    decimals: 0,
    symbolAfter: true,
    usdRate: 1516.969645,
    countries: ['IQ'],
  ),
  ZakatCurrency(
    'SYP',
    'ل.س',
    decimals: 0,
    symbolAfter: true,
    usdRate: 121.732745,
    countries: ['SY'],
  ),
  ZakatCurrency(
    'LBP',
    'ل.ل',
    decimals: 0,
    symbolAfter: true,
    usdRate: 89500,
    countries: ['LB'],
  ),
  ZakatCurrency(
    'YER',
    'ر.ي',
    decimals: 0,
    symbolAfter: true,
    usdRate: 236.653952,
    countries: ['YE'],
  ),
  ZakatCurrency(
    'SDG',
    'ج.س',
    decimals: 2,
    symbolAfter: true,
    usdRate: 458.943892,
    countries: ['SD'],
  ),
  ZakatCurrency(
    'SOS',
    'Sh',
    decimals: 0,
    symbolAfter: false,
    usdRate: 571.031789,
    countries: ['SO'],
  ),
  ZakatCurrency(
    'ETB',
    'Br',
    decimals: 2,
    symbolAfter: false,
    usdRate: 162.02558,
    countries: ['ET'],
  ),
];

ZakatCurrency? zakatCurrencyByCode(String code) {
  for (final c in zakatCurrencies) {
    if (c.code == code) return c;
  }
  return null;
}

/// The currency for a device country code, else USD.
ZakatCurrency zakatCurrencyForCountry(String? country) {
  final cc = (country ?? '').toUpperCase();
  if (cc.isNotEmpty) {
    for (final c in zakatCurrencies) {
      if (c.countries.contains(cc)) return c;
    }
  }
  return zakatCurrencyByCode('USD')!;
}

/// The default currency from the device locale(s), else USD.
ZakatCurrency zakatDefaultCurrency() {
  try {
    final locales = PlatformDispatcher.instance.locales;
    for (final l in locales) {
      final cc = l.countryCode;
      if (cc != null && cc.isNotEmpty) return zakatCurrencyForCountry(cc);
    }
  } catch (_) {}
  return zakatCurrencyByCode('USD')!;
}

/// Format [amount] in [c]: grouped thousands, the currency's decimals,
/// symbol before or after. Wrapped in a left-to-right isolate so the
/// number never reorders inside right-to-left text.
String formatMoney(double amount, ZakatCurrency c) {
  final body = formatAmount(amount, c.decimals);
  final s = c.symbolAfter ? '$body ${c.symbol}' : '${c.symbol}$body';
  return '\u2066$s\u2069';
}

/// "1234567.891" -> "1,234,567.89" with [decimals] digits.
String formatAmount(double amount, int decimals) {
  if (amount.isNaN || amount.isInfinite) amount = 0;
  final neg = amount < 0;
  final fixed = amount.abs().toStringAsFixed(decimals);
  final dot = fixed.indexOf('.');
  final intPart = dot < 0 ? fixed : fixed.substring(0, dot);
  final frac = dot < 0 ? '' : fixed.substring(dot);
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  return '${neg ? '-' : ''}$buf$frac';
}

/// Zakat rules used by the calculator.
class ZakatRules {
  /// Nisab: 85 g of gold or 595 g of silver (owner-confirmed
  /// 2026-12-31; user chooses gold or silver basis in the screen).
  static const double nisabGoldGrams = 85;
  static const double nisabSilverGrams = 595;

  /// Zakat rate: 2.5% (one fortieth).
  static const double rate = 0.025;

  /// Spot reference for defaults (gold-api.com, 2026-12-07):
  /// gold 3,755.23 USD/oz, silver 45.604 USD/oz; 1 oz = 31.1034768 g.
  static const double goldUsdPerGram = 120.73;
  static const double silverUsdPerGram = 1.466;

  /// Approximate default price per gram in [c] (rounded sensibly).
  static double defaultGoldPrice(ZakatCurrency c) =>
      _round(goldUsdPerGram * c.usdRate);
  static double defaultSilverPrice(ZakatCurrency c) =>
      _round(silverUsdPerGram * c.usdRate);

  static double _round(double v) {
    if (v >= 1000) return v.roundToDouble();
    if (v >= 10) return (v * 10).roundToDouble() / 10;
    return (v * 1000).roundToDouble() / 1000;
  }
}

/// What the user typed (amounts in [currency]).
class ZakatInputs {
  ZakatInputs({
    required this.currency,
    this.cash = 0,
    this.goldGrams = 0,
    this.silverGrams = 0,
    this.business = 0,
    this.receivables = 0,
    this.debts = 0,
    this.nisabBasis = 'silver',
    Map<String, List<double>>? prices,
  }) : prices = prices ?? {};

  String currency;
  double cash;
  double goldGrams;
  double silverGrams;
  double business;
  double receivables;
  double debts;

  /// 'gold' or 'silver'.
  String nisabBasis;

  /// Per-currency [goldPerGram, silverPerGram] the user entered, so
  /// switching currency never loses a typed price.
  final Map<String, List<double>> prices;

  ZakatCurrency get cur =>
      zakatCurrencyByCode(currency) ?? zakatCurrencyByCode('USD')!;

  /// True when the price shown is still the bundled estimate.
  bool get pricesAreDefault => !prices.containsKey(currency);

  double get goldPrice =>
      prices[currency]?[0] ?? ZakatRules.defaultGoldPrice(cur);
  double get silverPrice =>
      prices[currency]?[1] ?? ZakatRules.defaultSilverPrice(cur);

  void setPrices({double? gold, double? silver}) {
    prices[currency] = [gold ?? goldPrice, silver ?? silverPrice];
  }

  Map<String, dynamic> toJson() => {
    'currency': currency,
    'cash': cash,
    'gold_g': goldGrams,
    'silver_g': silverGrams,
    'business': business,
    'receivables': receivables,
    'debts': debts,
    'nisab': nisabBasis,
    'prices': prices,
  };

  static ZakatInputs fromJson(Map<String, dynamic> j, ZakatCurrency fallback) {
    double d(Object? v) {
      if (v is num && v.isFinite && v >= 0) return v.toDouble();
      return 0;
    }

    final code = j['currency'];
    final prices = <String, List<double>>{};
    final raw = j['prices'];
    if (raw is Map) {
      for (final e in raw.entries) {
        final v = e.value;
        if (e.key is String &&
            zakatCurrencyByCode(e.key as String) != null &&
            v is List &&
            v.length == 2 &&
            v[0] is num &&
            v[1] is num) {
          prices[e.key as String] = [d(v[0]), d(v[1])];
        }
      }
    }
    return ZakatInputs(
      currency: code is String && zakatCurrencyByCode(code) != null
          ? code
          : fallback.code,
      cash: d(j['cash']),
      goldGrams: d(j['gold_g']),
      silverGrams: d(j['silver_g']),
      business: d(j['business']),
      receivables: d(j['receivables']),
      debts: d(j['debts']),
      nisabBasis: j['nisab'] == 'gold' ? 'gold' : 'silver',
      prices: prices,
    );
  }
}

/// The calculated result.
class ZakatResult {
  const ZakatResult({
    required this.goldValue,
    required this.silverValue,
    required this.totalAssets,
    required this.debts,
    required this.netWealth,
    required this.nisab,
    required this.meetsNisab,
    required this.due,
  });
  final double goldValue;
  final double silverValue;
  final double totalAssets;
  final double debts;
  final double netWealth;
  final double nisab;
  final bool meetsNisab;
  final double due;

  static ZakatResult compute(ZakatInputs i) {
    final goldValue = i.goldGrams * i.goldPrice;
    final silverValue = i.silverGrams * i.silverPrice;
    final total = i.cash + goldValue + silverValue + i.business + i.receivables;
    final net = total - i.debts;
    final nisab = i.nisabBasis == 'gold'
        ? ZakatRules.nisabGoldGrams * i.goldPrice
        : ZakatRules.nisabSilverGrams * i.silverPrice;
    final meets = nisab > 0 && net >= nisab;
    return ZakatResult(
      goldValue: goldValue,
      silverValue: silverValue,
      totalAssets: total,
      debts: i.debts,
      netWealth: net,
      nisab: nisab,
      meetsNisab: meets,
      due: meets ? net * ZakatRules.rate : 0,
    );
  }
}

/// Last inputs, persisted in SharedPreferences under a key this file
/// owns. Never throws.
class ZakatStore {
  static const prefsKey = 'zakat_inputs_v1';

  static Future<ZakatInputs> load() async {
    final fallback = zakatDefaultCurrency();
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final j = jsonDecode(raw);
        if (j is Map<String, dynamic>) return ZakatInputs.fromJson(j, fallback);
      }
    } catch (_) {}
    return ZakatInputs(currency: fallback.code);
  }

  static Future<void> save(ZakatInputs i) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(prefsKey, jsonEncode(i.toJson()));
    } catch (_) {}
  }
}
