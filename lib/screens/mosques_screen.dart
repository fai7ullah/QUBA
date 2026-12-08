import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../mosques/mosque_finder.dart';
import '../theme.dart';
import '../widgets.dart';

/// Nearby mosques from OpenStreetMap (Overpass API), sorted by
/// distance, each with a Directions button that opens Google Maps
/// (or any maps app through a geo: link). Uses a fresh GPS fix; when
/// location is unavailable the user can search around the location
/// already saved for prayer times instead.
class MosquesScreen extends StatefulWidget {
  const MosquesScreen({super.key, this.finder});

  /// Injectable for tests.
  final MosqueFinder? finder;

  @override
  State<MosquesScreen> createState() => _MosquesScreenState();
}

enum _Status {
  locating,
  searching,
  done,
  noPermission,
  noLocation,
  offline,
  error,
}

class _MosquesScreenState extends State<MosquesScreen>
    with WidgetsBindingObserver {
  late final MosqueFinder _finder = widget.finder ?? MosqueFinder();
  _Status _status = _Status.locating;
  List<Mosque> _results = const [];
  bool _usedSaved = false;
  bool _deniedForever = false;

  /// True when location (GPS) is switched off on the device.
  bool _serviceOff = false;

  /// Set after sending the user to system settings, so coming back to
  /// the app retries the search on its own.
  bool _awaitingSettings = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _awaitingSettings) {
      _awaitingSettings = false;
      if (mounted &&
          (_status == _Status.noLocation || _status == _Status.noPermission)) {
        _start();
      }
    }
  }

  Future<void> _openLocationSettings() async {
    _awaitingSettings = true;
    var opened = false;
    try {
      opened = await Geolocator.openLocationSettings();
    } catch (_) {}
    if (!opened) _awaitingSettings = false;
  }

  Future<void> _start() async {
    setState(() {
      _status = _Status.locating;
      _usedSaved = false;
      _serviceOff = false;
    });
    Position? pos;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) {
          setState(() {
            _serviceOff = true;
            _status = _Status.noLocation;
          });
        }
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) {
          setState(() {
            _deniedForever = perm == LocationPermission.deniedForever;
            _status = _Status.noPermission;
          });
        }
        return;
      }
      pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      ).timeout(const Duration(seconds: 20));
    } catch (_) {
      try {
        pos = await Geolocator.getLastKnownPosition();
      } catch (_) {}
    }
    if (pos == null) {
      if (mounted) setState(() => _status = _Status.noLocation);
      return;
    }
    await _search(pos.latitude, pos.longitude);
  }

  Future<void> _searchSaved() async {
    setState(() => _usedSaved = true);
    await _search(appState.lat, appState.lng, saved: true);
  }

  Future<void> _search(double lat, double lng, {bool saved = false}) async {
    if (!mounted) return;
    setState(() => _status = _Status.searching);
    try {
      final list = await _finder.search(lat, lng, lang: appState.lang);
      if (!mounted) return;
      setState(() {
        _results = list;
        _usedSaved = saved;
        _status = _Status.done;
      });
    } on MosqueSearchException catch (e) {
      if (!mounted) return;
      setState(
        () => _status = e.kind == MosqueSearchError.offline
            ? _Status.offline
            : _Status.error,
      );
    } catch (_) {
      if (mounted) setState(() => _status = _Status.error);
    }
  }

  /// Re-run whatever produced the current state.
  Future<void> _retry() => _usedSaved ? _searchSaved() : _start();

  Future<void> _directions(Mosque m) async {
    final label = m.name ?? tr('mosque');
    var ok = false;
    try {
      ok = await launchUrl(
        MosqueFinder.directionsUri(m.lat, m.lng),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!ok) {
      try {
        ok = await launchUrl(
          MosqueFinder.geoUri(m.lat, m.lng, label),
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {}
    }
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('mosques_no_maps'))));
    }
  }

  String _distance(double m) {
    if (m < 1000) return trf('mosques_m', {'n': (m / 10).round() * 10});
    return trf('mosques_km', {'n': (m / 1000).toStringAsFixed(1)});
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async => _retry(),
            child: ListView(
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                QubaSpace.page,
                QubaSpace.md,
                QubaSpace.page,
                QubaSpace.xxl,
              ),
              children: [
                TitleRow(
                  title: tr('mosques'),
                  subtitle: _usedSaved
                      ? trf('mosques_near', {
                          'place': trLocation(appState.locationName),
                        })
                      : tr('mosques_subtitle'),
                ),
                const SizedBox(height: QubaSpace.xl),
                ..._body(p),
                const SizedBox(height: QubaSpace.lg),
                Text(
                  tr('mosques_credit'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: p.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _body(QubaPalette p) {
    switch (_status) {
      case _Status.locating:
      case _Status.searching:
        return [
          _stateCard(
            p,
            icon: _status == _Status.locating
                ? Icons.my_location_rounded
                : Icons.travel_explore_rounded,
            title: tr(
              _status == _Status.locating
                  ? 'mosques_locating'
                  : 'mosques_searching',
            ),
            loading: true,
          ),
        ];
      case _Status.noPermission:
        return [
          _stateCard(
            p,
            icon: Icons.location_disabled_rounded,
            title: tr('mosques_no_permission'),
            body: tr('mosques_no_permission_body'),
            actions: [
              _action(
                p,
                _deniedForever
                    ? tr('mosques_open_settings')
                    : tr('mosques_allow'),
                Icons.lock_open_rounded,
                () async {
                  if (_deniedForever) {
                    _awaitingSettings = true;
                    await Geolocator.openAppSettings();
                  } else {
                    await _start();
                  }
                },
                primary: true,
              ),
              _action(
                p,
                tr('mosques_use_saved'),
                Icons.place_rounded,
                _searchSaved,
              ),
            ],
          ),
        ];
      case _Status.noLocation:
        return [
          _stateCard(
            p,
            icon: Icons.location_off_rounded,
            title: tr('mosques_no_location'),
            body: tr('mosques_no_location_body'),
            actions: [
              if (_serviceOff)
                _action(
                  p,
                  tr('mosques_turn_on'),
                  Icons.location_on_rounded,
                  _openLocationSettings,
                  primary: true,
                ),
              _action(
                p,
                tr('mosques_retry'),
                Icons.refresh_rounded,
                _start,
                primary: !_serviceOff,
              ),
              _action(
                p,
                tr('mosques_use_saved'),
                Icons.place_rounded,
                _searchSaved,
              ),
            ],
          ),
        ];
      case _Status.offline:
      case _Status.error:
        return [
          _stateCard(
            p,
            icon: _status == _Status.offline
                ? Icons.wifi_off_rounded
                : Icons.cloud_off_rounded,
            title: tr(
              _status == _Status.offline ? 'mosques_offline' : 'mosques_error',
            ),
            body: tr(
              _status == _Status.offline
                  ? 'mosques_offline_body'
                  : 'mosques_error_body',
            ),
            actions: [
              _action(
                p,
                tr('mosques_retry'),
                Icons.refresh_rounded,
                _retry,
                primary: true,
              ),
            ],
          ),
        ];
      case _Status.done:
        if (_results.isEmpty) {
          return [
            _stateCard(
              p,
              icon: Icons.search_off_rounded,
              title: tr('mosques_none'),
              body: tr('mosques_none_body'),
              actions: [
                _action(
                  p,
                  tr('mosques_retry'),
                  Icons.refresh_rounded,
                  _retry,
                  primary: true,
                ),
              ],
            ),
          ];
        }
        return [
          Row(
            children: [
              Expanded(
                child: SectionLabel(
                  trf('mosques_found', {'n': _results.length}),
                ),
              ),
              GlassCard(
                radius: 16,
                padding: const EdgeInsets.all(8),
                onTap: _retry,
                child: Icon(Icons.refresh_rounded, size: 20, color: p.accent),
              ),
            ],
          ),
          const SizedBox(height: QubaSpace.sm),
          GlassCard(
            radius: 22,
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
            child: Column(
              children: [
                for (var i = 0; i < _results.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: p.gold.withValues(alpha: 0.22),
                    ),
                  _row(p, _results[i]),
                ],
              ],
            ),
          ),
        ];
    }
  }

  Widget _row(QubaPalette p, Mosque m) {
    return SizedBox(
      height: 72,
      child: Row(
        children: [
          const GoldMedallionIcon(
            icon: Icons.location_on_rounded,
            size: 46,
            iconSize: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.name ?? tr('mosque'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _distance(m.distanceM),
                  style: TextStyle(fontSize: 13, color: p.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GlassCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            onTap: () => _directions(m),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.directions_rounded, size: 18, color: p.accent),
                const SizedBox(width: 5),
                Text(
                  tr('mosques_directions'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: p.accent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stateCard(
    QubaPalette p, {
    required IconData icon,
    required String title,
    String? body,
    bool loading = false,
    List<Widget> actions = const [],
  }) {
    return GlassCard(
      padding: const EdgeInsets.all(QubaSpace.xl),
      child: Column(
        children: [
          GoldMedallionIcon(icon: icon, size: 60, iconSize: 28),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: p.ink,
            ),
          ),
          if (body != null) ...[
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, height: 1.4, color: p.muted),
            ),
          ],
          if (loading) ...[
            const SizedBox(height: 18),
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: p.gold),
            ),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 18),
            for (final a in actions)
              Padding(padding: const EdgeInsets.only(top: 8), child: a),
          ],
        ],
      ),
    );
  }

  Widget _action(
    QubaPalette p,
    String label,
    IconData icon,
    Future<void> Function() onTap, {
    bool primary = false,
  }) {
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
      tint: primary ? p.emerald.withValues(alpha: p.dark ? 0.35 : 0.12) : null,
      onTap: () => onTap(),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 19, color: p.accent),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
