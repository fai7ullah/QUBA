import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../live_data.dart';
import '../theme.dart';
import '../widgets.dart';

/// Moon & Weather (2026-12-31): tonight's moon phase calculated on
/// the phone (offline, no NASA key needed) plus current weather for
/// the user's chosen prayer location from Open-Meteo (no key). If
/// weather cannot load, the moon card still works fully offline.
class MoonWeatherScreen extends StatefulWidget {
  const MoonWeatherScreen({super.key});

  @override
  State<MoonWeatherScreen> createState() => _MoonWeatherScreenState();
}

class _MoonWeatherScreenState extends State<MoonWeatherScreen> {
  WeatherNow? _weather;
  bool _weatherDone = false;
  String? _ipCity;

  @override
  void initState() {
    super.initState();
    unawaited(_loadWeather());
  }

  Future<void> _loadWeather() async {
    var w = await LiveData.fetchWeather(appState.lat, appState.lng);
    String? city;
    if (w == null) {
      // Fallback: approximate IP city, then its weather.
      final ip = await LiveData.fetchIpCity();
      if (ip != null) {
        city = ip.city;
        w = await LiveData.fetchWeather(ip.lat, ip.lng);
      }
    }
    if (!mounted) return;
    setState(() {
      _weather = w;
      _ipCity = w == null ? null : city;
      _weatherDone = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final moon = MoonPhase.at(DateTime.now());
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TitleRow(
                  title: tr('moon_weather'),
                  subtitle: tr('moon_weather_desc'),
                ),
                const SizedBox(height: 20),
                SectionLabel(tr('moon_tonight')),
                const SizedBox(height: 8),
                GlassCard(child: _moonCard(p, moon)),
                const SizedBox(height: 20),
                SectionLabel(tr('weather_now')),
                const SizedBox(height: 8),
                GlassCard(child: _weatherCard(p)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _moonCard(QubaPalette p, MoonPhase moon) {
    final pct = (moon.illumination * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CustomPaint(
              size: const Size(84, 84),
              painter: _MoonPainter(
                illumination: moon.illumination,
                waxing: moon.ageDays < MoonPhase.synodicDays / 2,
                lit: p.gold,
                dark: p.dark
                    ? Colors.white.withValues(alpha: 0.10)
                    : p.ink.withValues(alpha: 0.10),
                ring: p.gold.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('moon_phase_${moon.phaseIndex}'),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    trf('moon_illuminated', {'pct': pct}),
                    style: TextStyle(fontSize: 14, color: p.muted),
                  ),
                  Text(
                    trf('moon_age', {
                      'days': moon.ageDays.toStringAsFixed(1),
                    }),
                    style: TextStyle(fontSize: 14, color: p.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        Divider(height: 24, color: p.gold.withValues(alpha: 0.25)),
        _row(
          p,
          Icons.nightlight_round,
          trf('moon_next_new', {
            'days': moon.daysToNewMoon.toStringAsFixed(1),
          }),
        ),
        _row(
          p,
          Icons.brightness_3_rounded,
          trf('moon_next_full', {
            'days': moon.daysToFullMoon.toStringAsFixed(1),
          }),
        ),
        const SizedBox(height: 8),
        Text(
          tr('moon_note'),
          style: TextStyle(fontSize: 12.5, height: 1.4, color: p.muted),
        ),
      ],
    );
  }

  Widget _weatherCard(QubaPalette p) {
    final w = _weather;
    if (!_weatherDone) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Center(child: CircularProgressIndicator(color: p.gold)),
      );
    }
    if (w == null) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.wifi_off_rounded, size: 22, color: p.gold),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tr('weather_offline'),
              style: TextStyle(fontSize: 14, height: 1.4, color: p.muted),
            ),
          ),
        ],
      );
    }
    final place = _ipCity ?? trLocation(appState.locationName);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(_weatherIcon(w.weatherCode), size: 44, color: p.gold),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${w.tempC.round()}°C',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: p.ink,
                    ),
                  ),
                  Text(
                    '${tr(w.labelKey)} · $place',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, color: p.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (w.highC != null && w.lowC != null) ...[
          const SizedBox(height: 10),
          _row(
            p,
            Icons.thermostat_rounded,
            trf('weather_high_low', {
              'hi': w.highC!.round(),
              'lo': w.lowC!.round(),
            }),
          ),
        ],
        if (w.windKmh != null)
          _row(
            p,
            Icons.air_rounded,
            trf('weather_wind', {'kmh': w.windKmh!.round()}),
          ),
      ],
    );
  }

  Widget _row(QubaPalette p, IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: p.gold),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 14, color: p.ink),
            ),
          ),
        ],
      ),
    );
  }

  IconData _weatherIcon(int code) {
    if (code == 0) return Icons.wb_sunny_rounded;
    if (code == 1 || code == 2) return Icons.wb_cloudy_rounded;
    if (code == 45 || code == 48) return Icons.foggy;
    if (code >= 71 && code <= 77 || code == 85 || code == 86) {
      return Icons.ac_unit_rounded;
    }
    if (code >= 95) return Icons.thunderstorm_rounded;
    if (code >= 51) return Icons.umbrella_rounded;
    return Icons.cloud_rounded;
  }
}

/// Draws the moon disc with the lit fraction shaded. Northern
/// hemisphere view: waxing moons light from the right.
class _MoonPainter extends CustomPainter {
  const _MoonPainter({
    required this.illumination,
    required this.waxing,
    required this.lit,
    required this.dark,
    required this.ring,
  });
  final double illumination;
  final bool waxing;
  final Color lit;
  final Color dark;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) / 2 - 2;
    final rect = Rect.fromCircle(center: center, radius: r);
    canvas.drawCircle(center, r, Paint()..color = dark);
    // Terminator ellipse half-width: r at new/full, 0 at quarters.
    final k = (1 - 2 * illumination).abs();
    final termRect = Rect.fromCenter(
      center: center,
      width: 2 * r * k,
      height: 2 * r,
    );
    final paint = Paint()..color = lit;
    final path = Path();
    if (waxing) {
      // Lit limb on the right.
      path.addArc(rect, -math.pi / 2, math.pi);
      if (illumination <= 0.5) {
        path.addArc(termRect, math.pi / 2, -math.pi);
      } else {
        path.addArc(termRect, math.pi / 2, math.pi);
      }
    } else {
      path.addArc(rect, math.pi / 2, math.pi);
      if (illumination <= 0.5) {
        path.addArc(termRect, -math.pi / 2, -math.pi);
      } else {
        path.addArc(termRect, -math.pi / 2, math.pi);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = ring,
    );
  }

  @override
  bool shouldRepaint(_MoonPainter old) =>
      old.illumination != illumination || old.waxing != waxing;
}
