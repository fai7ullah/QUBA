import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

/// One mosque from OpenStreetMap.
class Mosque {
  const Mosque({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    required this.distanceM,
  });

  /// OSM id ("node/123"); stable list key.
  final String id;

  /// The best name for [lang], or null when OSM has none (the screen
  /// then shows a translated "Mosque").
  final String? name;
  final double lat;
  final double lng;

  /// Straight-line distance from the search point, in metres.
  final double distanceM;
}

/// Why a search failed, for the screen to show the right message.
enum MosqueSearchError { offline, server }

class MosqueSearchException implements Exception {
  const MosqueSearchException(this.kind);
  final MosqueSearchError kind;
  @override
  String toString() => 'MosqueSearchException($kind)';
}

/// Finds mosques near a point with the OpenStreetMap Overpass API
/// (amenity=place_of_worship + religion=muslim). Data © OpenStreetMap
/// contributors, ODbL — the screen shows that credit.
class MosqueFinder {
  MosqueFinder({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  /// Main server first, then a public mirror if it fails.
  static const endpoints = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];

  static const int radiusMeters = 5000;
  static const int maxResults = 60;

  static String query(double lat, double lng, int radius) =>
      '[out:json][timeout:25];'
      'nwr["amenity"="place_of_worship"]["religion"="muslim"]'
      '(around:$radius,${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)});'
      'out center tags;';

  /// Search around [lat],[lng]. Throws [MosqueSearchException].
  Future<List<Mosque>> search(
    double lat,
    double lng, {
    String lang = 'en',
    int radius = radiusMeters,
  }) async {
    var sawNetworkError = false;
    for (final url in endpoints) {
      try {
        final res = await _client
            .post(
              Uri.parse(url),
              headers: const {
                'User-Agent': 'QUBA-Islamic-Companion/1.1 (Android)',
                'Content-Type': 'application/x-www-form-urlencoded',
              },
              body: {'data': query(lat, lng, radius)},
            )
            .timeout(const Duration(seconds: 30));
        if (res.statusCode != 200) continue;
        final body = utf8.decode(res.bodyBytes);
        final list = parse(body, lat, lng, lang: lang);
        if (list != null) return list;
      } on SocketException {
        sawNetworkError = true;
      } on TimeoutException {
        sawNetworkError = true;
      } on http.ClientException {
        sawNetworkError = true;
      } catch (_) {
        // Try the next endpoint.
      }
    }
    throw MosqueSearchException(
      sawNetworkError ? MosqueSearchError.offline : MosqueSearchError.server,
    );
  }

  /// Parse an Overpass JSON response; null when it is not valid JSON
  /// (Overpass answers some errors with an HTML page and status 200).
  /// Results are sorted by distance, de-duplicated, capped.
  static List<Mosque>? parse(
    String body,
    double lat,
    double lng, {
    String lang = 'en',
  }) {
    Object? json;
    try {
      json = jsonDecode(body);
    } catch (_) {
      return null;
    }
    if (json is! Map || json['elements'] is! List) return null;
    final out = <Mosque>[];
    for (final e in json['elements'] as List) {
      if (e is! Map) continue;
      double? la;
      double? lo;
      if (e['lat'] is num && e['lon'] is num) {
        la = (e['lat'] as num).toDouble();
        lo = (e['lon'] as num).toDouble();
      } else if (e['center'] is Map) {
        final c = e['center'] as Map;
        if (c['lat'] is num && c['lon'] is num) {
          la = (c['lat'] as num).toDouble();
          lo = (c['lon'] as num).toDouble();
        }
      }
      if (la == null || lo == null) continue;
      final tags = e['tags'] is Map ? e['tags'] as Map : const {};
      String? pick(String k) {
        final v = tags[k];
        return v is String && v.trim().isNotEmpty ? v.trim() : null;
      }

      final name = pick('name:$lang') ?? pick('name') ?? pick('name:en');
      out.add(
        Mosque(
          id: '${e['type']}/${e['id']}',
          name: name,
          lat: la,
          lng: lo,
          distanceM: distanceMeters(lat, lng, la, lo),
        ),
      );
    }
    out.sort((a, b) => a.distanceM.compareTo(b.distanceM));
    // A mosque mapped both as a building and as a point shows up twice:
    // drop a same-named entry within 60 m of one already kept.
    final kept = <Mosque>[];
    for (final m in out) {
      final dup = kept.any(
        (k) =>
            k.name == m.name && distanceMeters(k.lat, k.lng, m.lat, m.lng) < 60,
      );
      if (!dup) kept.add(m);
      if (kept.length >= maxResults) break;
    }
    return kept;
  }

  /// Haversine distance in metres.
  static double distanceMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const r = 6371000.0;
    final p1 = lat1 * math.pi / 180;
    final p2 = lat2 * math.pi / 180;
    final dp = (lat2 - lat1) * math.pi / 180;
    final dl = (lng2 - lng1) * math.pi / 180;
    final a =
        math.sin(dp / 2) * math.sin(dp / 2) +
        math.cos(p1) * math.cos(p2) * math.sin(dl / 2) * math.sin(dl / 2);
    return 2 * r * math.asin(math.min(1, math.sqrt(a)));
  }

  /// Google Maps directions link (opens the Maps app when installed).
  static Uri directionsUri(double lat, double lng) => Uri.parse(
    'https://www.google.com/maps/dir/?api=1'
    '&destination=${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}'
    '&travelmode=walking',
  );

  /// geo: fallback for any installed maps app.
  static Uri geoUri(double lat, double lng, String label) => Uri.parse(
    'geo:${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}'
    '?q=${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}'
    '(${Uri.encodeComponent(label)})',
  );
}
