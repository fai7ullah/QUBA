import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../prayer_calc.dart';
import '../theme.dart';
import '../widgets.dart';

/// Qibla compass: a dial that turns with the phone's heading, with a gold
/// Kaaba marker at the true Qibla bearing for the current location.
/// Falls back to a static bearing + calibration note when the device
/// has no compass or the sensor gives no heading.
class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  StreamSubscription<CompassEvent>? _sub;
  double? _heading;
  bool _compassUnavailable = false;
  bool _wasAligned = false;

  /// Unwrapped dial rotation in turns (never jumps 359°→0°), so the
  /// animated dial always takes the short way round.
  double _turns = 0;

  double get _bearing => QiblaMath.bearing(appState.lat, appState.lng);

  /// Great-circle distance to the Kaaba in kilometres (haversine).
  double get _distanceKm {
    const earthRadiusKm = 6371.0;
    final lat1 = appState.lat * math.pi / 180;
    final lat2 = QiblaMath.kaabaLat * math.pi / 180;
    final dLat = lat2 - lat1;
    final dLng = (QiblaMath.kaabaLng - appState.lng) * math.pi / 180;
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * earthRadiusKm * math.asin(math.sqrt(a));
  }

  bool _isAligned(double heading) {
    var diff = (heading - _bearing).abs() % 360;
    if (diff > 180) diff = 360 - diff;
    return diff < 5;
  }

  @override
  void initState() {
    super.initState();
    final stream = FlutterCompass.events;
    if (stream == null) {
      _compassUnavailable = true;
      return;
    }
    _sub = stream.listen(
      (event) {
        final heading = event.heading;
        if (heading == null) return;
        final aligned = _isAligned(heading);
        if (aligned && !_wasAligned) {
          HapticFeedback.heavyImpact();
        }
        setState(() {
          final target = -heading / 360;
          var delta = (target - _turns) % 1;
          if (delta > 0.5) delta -= 1;
          if (delta < -0.5) delta += 1;
          _turns += delta;
          _heading = heading;
          _wasAligned = aligned;
        });
      },
      onError: (_) {
        if (mounted) setState(() => _compassUnavailable = true);
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final bearing = _bearing;
    final heading = _heading;
    final live = !_compassUnavailable && heading != null;
    final aligned = live && _isAligned(heading);

    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: appState,
            builder: (context, _) => SingleChildScrollView(
              padding: const EdgeInsetsDirectional.fromSTEB(
                QubaSpace.page,
                QubaSpace.md,
                QubaSpace.page,
                QubaSpace.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TitleRow(
                    title: tr('qibla'),
                    subtitle: trLocation(appState.locationName),
                  ),
                  const SizedBox(height: QubaSpace.xl),
                  // Compass: the dial (with N and the Kaaba fixed at the
                  // Qibla point on it) turns with the phone; the gold
                  // needle is the top of the phone. Facing Qibla = the
                  // needle lands on the Kaaba, the rim glows gold.
                  Center(
                    child: _QiblaCompass(
                      turns: live ? _turns : 0,
                      bearing: bearing,
                      live: live,
                      aligned: aligned,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (aligned)
                    GlassCard(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 16,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: p.accent,
                            size: 26,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              tr('facing_qibla'),
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: p.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (live)
                    GlassCard(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 16,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.explore_rounded, color: p.gold, size: 26),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              tr('turn_to_qibla'),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: p.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    GlassCard(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 16,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.compass_calibration_rounded,
                            color: p.gold,
                            size: 26,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              tr('compass_unavailable'),
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: p.ink,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  GlassCard(
                    child: Column(
                      children: [
                        _infoRow(
                          p,
                          Icons.navigation_rounded,
                          tr('qibla_direction'),
                          '${bearing.toStringAsFixed(1)}° '
                          '${QiblaMath.compassPoint(bearing)}',
                        ),
                        const SizedBox(height: 12),
                        _infoRow(
                          p,
                          Icons.straighten_rounded,
                          tr('distance_makkah'),
                          '${_distanceKm.round()} km',
                        ),
                        const SizedBox(height: 12),
                        _infoRow(
                          p,
                          Icons.location_on_rounded,
                          tr('from'),
                          trLocation(appState.locationName),
                        ),
                        if (live) ...[
                          const SizedBox(height: 12),
                          _infoRow(
                            p,
                            Icons.explore_rounded,
                            tr('your_heading'),
                            '${heading.toStringAsFixed(0)}° '
                            '${QiblaMath.compassPoint(heading)}',
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    tr('qibla_hint'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: p.muted, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoRow(QubaPalette p, IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: p.gold),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14.5, color: p.muted),
          ),
        ),
        const SizedBox(width: 8),
        // Flexible + ellipsis: the value can be a long location name
        // ("My location (GPS)"), which used to starve the label to one
        // letter wide — the squeeze defect class.
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: p.ink,
            ),
          ),
        ),
      ],
    );
  }
}

/// Image compass: emerald/gold dial with the Kaaba pinned at the Qibla
/// bearing. The Kaaba never moves along the needle; it stays on the
/// dial and is kept upright while the dial turns.
class _QiblaCompass extends StatelessWidget {
  const _QiblaCompass({
    required this.turns,
    required this.bearing,
    required this.live,
    required this.aligned,
  });

  final double turns;
  final double bearing;
  final bool live;
  final bool aligned;

  static const double _size = 300;
  static const double _kaaba = 34;

  @override
  Widget build(BuildContext context) {
    const r = _size / 2;
    const kaabaR = r * 0.74;
    final ba = bearing * math.pi / 180;
    final kx = kaabaR * math.sin(ba);
    final ky = -kaabaR * math.cos(ba);
    const needleTip = kaabaR - _kaaba / 2 - 3;
    const needleSize = 860 * needleTip / 318;
    const spin = Duration(milliseconds: 280);
    return SizedBox(
      width: _size,
      height: _size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Gold glow when facing the Qibla.
          AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFDE8C)
                      .withValues(alpha: aligned ? 0.85 : 0.0),
                  blurRadius: aligned ? 36 : 0,
                  spreadRadius: aligned ? 6 : 0,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
          ),
          AnimatedRotation(
            turns: turns,
            duration: spin,
            curve: Curves.easeOut,
            child: SizedBox(
              width: _size,
              height: _size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Image.asset(
                    'assets/images/qibla_dial.webp',
                    width: _size,
                    height: _size,
                    filterQuality: FilterQuality.medium,
                  ),
                  Transform.translate(
                    offset: Offset(kx, ky),
                    child: AnimatedRotation(
                      turns: -turns,
                      duration: spin,
                      curve: Curves.easeOut,
                      child: AnimatedScale(
                        scale: aligned ? 1.18 : 1.0,
                        duration: const Duration(milliseconds: 300),
                        child: Image.asset(
                          'assets/images/qibla_kaaba.webp',
                          width: _kaaba,
                          height: _kaaba,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Needle: the top of the phone. Without a compass it points
          // at the Kaaba on a north-up dial instead.
          IgnorePointer(
            child: Transform.rotate(
              angle: live ? 0 : ba,
              child: OverflowBox(
                maxWidth: needleSize,
                maxHeight: needleSize,
                child: Image.asset(
                  'assets/images/qibla_needle.webp',
                  width: needleSize,
                  height: needleSize,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
