import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Live data (2026-12-31, owner's picks): gold/silver spot prices for
/// Zakat nisab, currency rates, weather, IP city, and offline moon
/// phase. All endpoints are free with NO API key:
///  - gold-api.com        XAU/XAG spot, USD per troy ounce
///  - open.er-api.com     USD exchange rates
///  - api.open-meteo.com  weather forecast
///  - ipapi.co            approximate city from IP (fallback only)
/// Every fetch is best-effort: on any failure callers keep showing
/// cached/bundled values, so the app stays fully usable offline.
/// Moon phase needs no network at all (astronomy math below).

const double troyOunceGrams = 31.1034768;

// ---------------------------------------------------------------------
// Moon phase (offline)
// ---------------------------------------------------------------------

/// Moon phase computed locally from the synodic month. Accurate to
/// well under a day — plenty for "which phase tonight" and Hijri
/// month-end awareness. Not a moon-sighting ruling.
class MoonPhase {
  const MoonPhase({
    required this.ageDays,
    required this.illumination,
    required this.phaseIndex,
    required this.daysToNewMoon,
    required this.daysToFullMoon,
  });

  /// Days since the last new moon (0 .. 29.53).
  final double ageDays;

  /// Fraction of the disc lit (0 .. 1).
  final double illumination;

  /// 0 new, 1 waxing crescent, 2 first quarter, 3 waxing gibbous,
  /// 4 full, 5 waning gibbous, 6 last quarter, 7 waning crescent.
  final int phaseIndex;

  final double daysToNewMoon;
  final double daysToFullMoon;

  static const double synodicDays = 29.530588853;

  /// Known new moon: 6 Jan 2000, 18:14 UTC.
  static final DateTime _epochNewMoon = DateTime.utc(2000, 1, 6, 18, 14);

  static MoonPhase at(DateTime when) {
    final days =
        when.toUtc().difference(_epochNewMoon).inMinutes / (60 * 24);
    var age = days % synodicDays;
    if (age < 0) age += synodicDays;
    final illum = (1 - math.cos(2 * math.pi * age / synodicDays)) / 2;
    // Eight phases centred on new/quarter/full points.
    final idx = ((age / synodicDays * 8) + 0.5).floor() % 8;
    final toNew = synodicDays - age;
    var toFull = (synodicDays / 2 - age) % synodicDays;
    if (toFull < 0) toFull += synodicDays;
    return MoonPhase(
      ageDays: age,
      illumination: illum,
      phaseIndex: idx,
      daysToNewMoon: toNew,
      daysToFullMoon: toFull,
    );
  }
}

// ---------------------------------------------------------------------
// Metal prices + currency rates (Zakat)
// ---------------------------------------------------------------------

class MetalPrices {
  const MetalPrices({
    required this.goldUsdPerGram,
    required this.silverUsdPerGram,
    required this.usdRates,
    required this.fetchedAt,
  });

  final double goldUsdPerGram;
  final double silverUsdPerGram;

  /// Units per 1 USD by ISO code (may be empty if rates fetch failed;
  /// callers then fall back to the bundled snapshot rate).
  final Map<String, double> usdRates;
  final DateTime fetchedAt;

  /// Price per gram in [code], using the live rate when present and
  /// [fallbackRate] (bundled snapshot) otherwise.
  double goldPerGram(String code, double fallbackRate) =>
      goldUsdPerGram * (usdRates[code] ?? fallbackRate);
  double silverPerGram(String code, double fallbackRate) =>
      silverUsdPerGram * (usdRates[code] ?? fallbackRate);

  Map<String, dynamic> toJson() => {
    'gold_g': goldUsdPerGram,
    'silver_g': silverUsdPerGram,
    'rates': usdRates,
    'at': fetchedAt.millisecondsSinceEpoch,
  };

  static MetalPrices? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final g = raw['gold_g'], s = raw['silver_g'], at = raw['at'];
    if (g is! num || s is! num || at is! num) return null;
    if (g <= 0 || s <= 0) return null;
    final rates = <String, double>{};
    final r = raw['rates'];
    if (r is Map) {
      for (final e in r.entries) {
        if (e.key is String && e.value is num && (e.value as num) > 0) {
          rates[e.key as String] = (e.value as num).toDouble();
        }
      }
    }
    return MetalPrices(
      goldUsdPerGram: g.toDouble(),
      silverUsdPerGram: s.toDouble(),
      usdRates: rates,
      fetchedAt: DateTime.fromMillisecondsSinceEpoch(at.toInt()),
    );
  }
}

class LiveData {
  static const _metalCacheKey = 'live_metal_prices_v1';
  static const _timeout = Duration(seconds: 12);

  /// Last successfully fetched metal prices, if any.
  static Future<MetalPrices?> cachedMetalPrices() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_metalCacheKey);
      if (raw == null || raw.isEmpty) return null;
      return MetalPrices.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  /// Fetch live gold/silver spot (gold-api.com) and USD rates
  /// (open.er-api.com). Returns null when the metal prices cannot be
  /// fetched; a rates failure alone still returns prices (callers
  /// fall back to bundled rates). Successful result is cached.
  static Future<MetalPrices?> fetchMetalPrices() async {
    try {
      final results = await Future.wait([
        _getJson('https://api.gold-api.com/price/XAU'),
        _getJson('https://api.gold-api.com/price/XAG'),
        _getJson('https://open.er-api.com/v6/latest/USD'),
      ]);
      final goldOz = _num(results[0]?['price']);
      final silverOz = _num(results[1]?['price']);
      if (goldOz == null || silverOz == null || goldOz <= 0 || silverOz <= 0) {
        return null;
      }
      final rates = <String, double>{};
      final rawRates = results[2]?['rates'];
      if (rawRates is Map) {
        for (final e in rawRates.entries) {
          if (e.key is String && e.value is num && (e.value as num) > 0) {
            rates[e.key as String] = (e.value as num).toDouble();
          }
        }
      }
      final prices = MetalPrices(
        goldUsdPerGram: goldOz / troyOunceGrams,
        silverUsdPerGram: silverOz / troyOunceGrams,
        usdRates: rates,
        fetchedAt: DateTime.now(),
      );
      try {
        final p = await SharedPreferences.getInstance();
        await p.setString(_metalCacheKey, jsonEncode(prices.toJson()));
      } catch (_) {}
      return prices;
    } catch (_) {
      return null;
    }
  }

  /// Current weather for a place (Open-Meteo, no key).
  static Future<WeatherNow?> fetchWeather(double lat, double lng) async {
    final j = await _getJson(
      'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lng'
      '&current=temperature_2m,weather_code,wind_speed_10m'
      '&daily=temperature_2m_max,temperature_2m_min&forecast_days=1'
      '&timezone=auto',
    );
    if (j == null) return null;
    final cur = j['current'];
    if (cur is! Map) return null;
    final temp = _num(cur['temperature_2m']);
    final code = _num(cur['weather_code']);
    if (temp == null || code == null) return null;
    double? hi, lo;
    final daily = j['daily'];
    if (daily is Map) {
      hi = _firstNum(daily['temperature_2m_max']);
      lo = _firstNum(daily['temperature_2m_min']);
    }
    return WeatherNow(
      tempC: temp,
      weatherCode: code.toInt(),
      windKmh: _num(cur['wind_speed_10m']),
      highC: hi,
      lowC: lo,
    );
  }

  /// Approximate city from the device IP (ipapi.co). Fallback label
  /// only — prayer location stays whatever the user chose.
  static Future<IpCity?> fetchIpCity() async {
    final j = await _getJson('https://ipapi.co/json/');
    if (j == null) return null;
    final city = j['city'];
    final lat = _num(j['latitude']);
    final lng = _num(j['longitude']);
    if (city is! String || city.isEmpty || lat == null || lng == null) {
      return null;
    }
    return IpCity(city: city, lat: lat, lng: lng);
  }

  /// YouTube oEmbed title for a watch/live URL (no key). Used to show
  /// the official broadcast's own title on the Live Haramain screen.
  static Future<String?> fetchYouTubeTitle(String watchUrl) async {
    final j = await _getJson(
      'https://www.youtube.com/oembed?url=${Uri.encodeComponent(watchUrl)}'
      '&format=json',
    );
    final t = j?['title'];
    return t is String && t.isNotEmpty ? t : null;
  }

  static double? _num(Object? v) =>
      v is num && v.isFinite ? v.toDouble() : null;

  static double? _firstNum(Object? v) =>
      v is List && v.isNotEmpty ? _num(v.first) : null;

  static Future<Map<String, dynamic>?> _getJson(String url) async {
    try {
      final res = await http
          .get(Uri.parse(url), headers: const {'User-Agent': 'QUBA app'})
          .timeout(_timeout);
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}

class WeatherNow {
  const WeatherNow({
    required this.tempC,
    required this.weatherCode,
    this.windKmh,
    this.highC,
    this.lowC,
  });
  final double tempC;

  /// WMO weather code (Open-Meteo).
  final int weatherCode;
  final double? windKmh;
  final double? highC;
  final double? lowC;

  /// i18n key describing the WMO code.
  String get labelKey {
    switch (weatherCode) {
      case 0:
        return 'weather_clear';
      case 1:
      case 2:
        return 'weather_partly_cloudy';
      case 3:
        return 'weather_cloudy';
      case 45:
      case 48:
        return 'weather_fog';
      case 51:
      case 53:
      case 55:
      case 56:
      case 57:
        return 'weather_drizzle';
      case 61:
      case 63:
      case 65:
      case 66:
      case 67:
      case 80:
      case 81:
      case 82:
        return 'weather_rain';
      case 71:
      case 73:
      case 75:
      case 77:
      case 85:
      case 86:
        return 'weather_snow';
      case 95:
      case 96:
      case 99:
        return 'weather_thunder';
      default:
        return 'weather_cloudy';
    }
  }
}

class IpCity {
  const IpCity({required this.city, required this.lat, required this.lng});
  final String city;
  final double lat;
  final double lng;
}
