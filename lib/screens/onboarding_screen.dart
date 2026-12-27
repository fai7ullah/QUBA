import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../app_state.dart';
import '../cities.dart';
import '../audio.dart';
import '../homewidget/home_widget_service.dart';
import '../i18n.dart';
import '../notifications.dart';
import 'downloads_screen.dart';
import '../prayer_native.dart';
import '../theme.dart';
import '../widgets.dart';

/// First-run onboarding (2026-12-22): four steps. (1) language and
/// (2) location: Next stays disabled until the user taps a choice,
/// and the whole app turns to the chosen language immediately.
/// Skip works on every step (owner fix 2026-12-27) and keeps the
/// current defaults. (3) offline-download offer
/// (Download all with real size / Choose surahs / Later).
/// (4) Adhan voice + notification permission (skippable).
///
/// Shown by main.dart when `!appState.onboardingDone`. Existing installs
/// that already saved a location skip it (see [AppState.load]).
/// Finishing (any path) calls [AppState.completeOnboarding] then [onDone].
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

enum _LocStatus { idle, locating, denied, failed }

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _steps = 4;
  static const List<String> _fivePrayers = [
    'Fajr',
    'Dhuhr',
    'Asr',
    'Maghrib',
    'Isha',
  ];

  final PageController _pageController = PageController();
  int _step = 0;
  _LocStatus _loc = _LocStatus.idle;

  /// Live notification permission (null until the Adhan step queries it).
  bool? _notifGranted;
  bool _notifAsked = false;
  bool _finishing = false;
  ({int bytes, bool exact})? _allSize;
  bool _sizeLoading = false;

  @override
  void dispose() {
    unawaited(AdhanPreview.instance.stop());
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish({bool askNotifications = false}) async {
    if (_finishing) return;
    _finishing = true;
    unawaited(AdhanPreview.instance.stop());
    // "Get started" on the last step asks for notifications if the user
    // has not answered yet; Skip never pops a system dialog.
    if (askNotifications && !_notifAsked && _notifGranted != true) {
      try {
        await NotificationService.instance.requestNotificationPermission();
      } catch (_) {}
    }
    appState.update(() => appState.downloadOfferSeen = true);
    appState.completeOnboarding();
    widget.onDone();
    // Best-effort refresh with the chosen settings (never blocks).
    unawaited(_reschedule());
    unawaited(HomeWidgetService.update(appState));
  }

  Future<void> _reschedule() async {
    try {
      await NotificationService.instance.scheduleAll(appState);
    } catch (_) {
      // A failed schedule must not break onboarding.
    }
  }

  void _goTo(int page) {
    _pageController.animateToPage(
      page,
      duration: QubaMotion.slow,
      curve: QubaMotion.curve,
    );
  }

  bool get _canNext => switch (_step) {
    0 => appState.languageChosen,
    1 => appState.locationChosen,
    _ => true,
  };

  /// Skip from any step: accept the current defaults for anything
  /// not chosen yet, then finish without a notification dialog.
  void _skip() {
    qubaHaptic();
    appState.update(() {
      appState.languageChosen = true;
      appState.locationChosen = true;
    });
    unawaited(_finish());
  }

  void _next() {
    if (!_canNext) return;
    qubaHaptic();
    if (_step == _steps - 1) {
      unawaited(_finish(askNotifications: true));
    } else {
      _goTo(_step + 1);
    }
  }

  void _onPageChanged(int i) {
    setState(() => _step = i);
    if (i != 3) unawaited(AdhanPreview.instance.stop());
    if (i == 3 && _notifGranted == null) unawaited(_refreshNotif());
    if (i == 2 && _allSize == null && !_sizeLoading) {
      unawaited(_loadSize());
    }
  }

  // ---------------------------------------------------------------- location

  /// GPS like Settings does; on denial, timeout or any error the Kabul
  /// defaults are kept — onboarding never blocks on location.
  Future<void> _useGps() async {
    if (_loc == _LocStatus.locating) return;
    setState(() => _loc = _LocStatus.locating);
    var status = _LocStatus.idle;
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        status = _LocStatus.denied;
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      ).timeout(const Duration(seconds: 20));
      appState.update(() {
        appState.lat = pos.latitude;
        appState.lng = pos.longitude;
        appState.locationName = 'My location (GPS)';
        appState.locationIsGps = true;
        appState.locationChosen = true;
      });
      unawaited(_reschedule());
      unawaited(HomeWidgetService.update(appState));
    } catch (_) {
      status = _LocStatus.failed;
    } finally {
      if (mounted) setState(() => _loc = status);
    }
    if (mounted && status == _LocStatus.idle && appState.locationIsGps) {
      _goTo(2);
    }
  }

  void _useKabul() {
    appState.update(() {
      appState.lat = AppState.kabulLat;
      appState.lng = AppState.kabulLng;
      appState.locationName = 'Kabul (default)';
      appState.locationIsGps = false;
      appState.locationChosen = true;
    });
    setState(() => _loc = _LocStatus.idle);
    unawaited(_reschedule());
    _goTo(2);
  }

  // ------------------------------------------------------------------- Adhan

  Future<void> _refreshNotif() async {
    try {
      final s = await NotificationService.instance.permissionState();
      if (mounted) setState(() => _notifGranted = s.notificationsEnabled);
    } catch (_) {
      // Unknown: keep the Allow button visible.
    }
  }

  Future<void> _askNotif() async {
    _notifAsked = true;
    var ok = false;
    try {
      ok = await NotificationService.instance.requestNotificationPermission();
    } catch (_) {}
    if (mounted) setState(() => _notifGranted = ok);
    if (ok) unawaited(_reschedule());
  }

  void _setVoice(String id) {
    appState.update(() => appState.adhanVoice = id);
    unawaited(_reschedule());
  }

  Future<void> _togglePreview(AdhanSound sound) async {
    final preview = AdhanPreview.instance;
    if (preview.playing.value == sound.id) {
      await preview.stop();
      return;
    }
    // The Quran player and the preview should not talk over each other.
    try {
      final player = AudioService.instance.player;
      if (player.playing) await player.pause();
    } catch (_) {}
    final ok = await preview.play(sound);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(tr('adhan_preview_failed'))));
    }
  }

  Future<void> _setAthan(bool on) async {
    appState.update(() {
      for (final name in _fivePrayers) {
        appState.prayerNotify[name] = on;
      }
    });
    await _reschedule();
  }

  bool get _athanOn =>
      _fivePrayers.every((n) => appState.prayerNotify[n] ?? false);

  // ------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: Listenable.merge([
              appState,
              AdhanPreview.instance.playing,
            ]),
            builder: (context, _) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _topBar(p),
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      physics: const NeverScrollableScrollPhysics(),
                      onPageChanged: _onPageChanged,
                      children: [
                        _languageStep(p),
                        _locationStep(p),
                        _downloadStep(p),
                        _adhanStep(p),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: (_finishing || !_canNext) ? null : _next,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        _step == _steps - 1
                            ? tr('onboard_done')
                            : tr('onboard_next'),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(QubaPalette p) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: AnimatedOpacity(
              opacity: _step > 0 ? 1 : 0,
              duration: QubaMotion.fast,
              child: IconButton(
                tooltip: tr('onboard_back'),
                onPressed: _step > 0 ? () => _goTo(_step - 1) : null,
                icon: Icon(Icons.arrow_back_rounded, color: p.ink),
              ),
            ),
          ),
          Expanded(
            child: Semantics(
              label: trf('onboard_step', {'n': _step + 1, 'total': _steps}),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _steps; i++)
                    AnimatedContainer(
                      duration: QubaMotion.medium,
                      curve: QubaMotion.curve,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _step ? 26 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: i == _step
                            ? p.emerald
                            : i < _step
                            ? p.gold
                            : p.cardBorder,
                      ),
                    ),
                ],
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, maxWidth: 110),
            child: TextButton(
              // Skip works on every step (owner report 2026-12-27:
              // the button showed but did nothing before the last
              // step). Skipping keeps the current defaults — the
              // language on screen and the saved/default location —
              // and finishes onboarding; both stay changeable in
              // Settings.
              onPressed: _finishing ? null : _skip,
              child: Text(
                tr('onboard_skip'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: p.emerald,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepScroll(List<Widget> children) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++)
            QubaEntrance(index: i, child: children[i]),
        ],
      ),
    );
  }

  /// Centred hero: a gold-ringed medallion, the title and the body.
  Widget _hero(QubaPalette p, Widget medallion, String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 22),
      child: Column(
        children: [
          medallion,
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: p.ink,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: p.muted, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _iconMedallion(QubaPalette p, IconData icon) {
    return Container(
      width: 84,
      height: 84,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: p.gold.withValues(alpha: 0.55), width: 1),
      ),
      child: GoldMedallionIcon(icon: icon, size: 72, iconSize: 34),
    );
  }

  /// One big tappable option row with a check mark when selected.
  Widget _option(
    QubaPalette p, {
    required bool selected,
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        onTap: onTap,
        borderColor: selected ? p.gold.withValues(alpha: 0.85) : null,
        tint: selected ? p.activeFill.withValues(alpha: 0.55) : null,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        child: Row(
          children: [
            Icon(icon, size: 24, color: p.emerald),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 13.5, color: p.muted),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing],
            if (trailing == null && selected)
              Icon(Icons.check_circle_rounded, size: 24, color: p.emerald),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- step 1

  Widget _languageStep(QubaPalette p) {
    return _stepScroll([
      _hero(
        p,
        Container(
          width: 92,
          height: 92,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: p.gold.withValues(alpha: 0.7)),
            boxShadow: [
              BoxShadow(
                color: p.shadow,
                blurRadius: 18,
                spreadRadius: -4,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21),
            child: Image.asset(
              'assets/images/quba_logo_small.png',
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
        tr('onboard_welcome'),
        tr('onboard_welcome_body'),
      ),
      SectionLabel(tr('onboard_language')),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, box) {
          final w = (box.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final lang in QubaStrings.allLangs)
                SizedBox(width: w, child: _langTile(p, lang)),
            ],
          );
        },
      ),
    ]);
  }

  Widget _langTile(QubaPalette p, String lang) {
    final selected = appState.languageChosen && appState.lang == lang;
    return GlassCard(
      onTap: () => appState.update(() {
        appState.lang = lang;
        appState.languageChosen = true;
      }),
      radius: QubaRadius.md,
      borderColor: selected ? p.gold.withValues(alpha: 0.85) : null,
      tint: selected ? p.activeFill.withValues(alpha: 0.6) : null,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              QubaStrings.langNames[lang]!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? p.activeText : p.ink,
              ),
            ),
          ),
          AnimatedOpacity(
            opacity: selected ? 1 : 0,
            duration: QubaMotion.fast,
            child: Icon(Icons.check_circle_rounded, size: 20, color: p.emerald),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- step 2

  Widget _locationStep(QubaPalette p) {
    final locating = _loc == _LocStatus.locating;
    final message = switch (_loc) {
      _LocStatus.denied => tr('onboard_location_denied'),
      _LocStatus.failed => tr('onboard_location_failed'),
      _ => null,
    };
    return _stepScroll([
      _hero(
        p,
        _iconMedallion(p, Icons.location_on_rounded),
        tr('onboard_location'),
        tr('onboard_location_body'),
      ),
      GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        child: Row(
          children: [
            Icon(Icons.place_rounded, color: p.gold, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('onboard_location_current'),
                    style: TextStyle(fontSize: 12.5, color: p.muted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    trLocation(appState.locationName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                  Text(
                    '${appState.lat.toStringAsFixed(4)}, '
                    '${appState.lng.toStringAsFixed(4)}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: 12.5, color: p.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _option(
        p,
        selected: appState.locationChosen && appState.locationIsGps,
        icon: Icons.my_location_rounded,
        title: tr('onboard_location_gps'),
        subtitle: tr('onboard_location_gps_sub'),
        trailing: locating
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: p.emerald,
                ),
              )
            : null,
        onTap: () => unawaited(_useGps()),
      ),
      _option(
        p,
        selected: appState.locationChosen &&
            !appState.locationIsGps &&
            appState.locationName == 'Kabul (default)',
        icon: Icons.location_city_rounded,
        title: tr('onboard_location_default'),
        subtitle: tr('onboard_location_default_sub'),
        onTap: locating ? () {} : _useKabul,
      ),
      _option(
        p,
        selected: appState.locationChosen &&
            !appState.locationIsGps &&
            appState.locationName != 'Kabul (default)',
        icon: Icons.location_city_rounded,
        title: tr('onboard_city'),
        subtitle: appState.locationChosen &&
                !appState.locationIsGps &&
                appState.locationName != 'Kabul (default)'
            ? appState.locationName
            : null,
        onTap: locating ? () {} : _pickCity,
      ),
      if (message != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, size: 18, color: p.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(fontSize: 13.5, color: p.muted, height: 1.4),
                ),
              ),
            ],
          ),
        ),
    ]);
  }

  Future<void> _pickCity() async {
    final city = await showModalBottomSheet<QubaCity>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final p = QubaPalette.of(ctx);
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Text(
                  tr('onboard_city'),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
              ),
              for (final c in qubaCities)
                ListTile(
                  leading: Icon(Icons.place_rounded, color: p.emerald),
                  title: Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.of(ctx).pop(c),
                ),
            ],
          ),
        );
      },
    );
    if (city == null || !mounted) return;
    appState.update(() {
      appState.lat = city.lat;
      appState.lng = city.lng;
      appState.locationName = city.name;
      appState.locationIsGps = false;
      appState.locationChosen = true;
    });
    unawaited(_reschedule());
    unawaited(HomeWidgetService.update(appState));
    _goTo(2);
  }

  // ---------------------------------------------------------------- step 3

  Future<void> _loadSize() async {
    setState(() => _sizeLoading = true);
    final size = await AudioService.instance.downloadAllSize();
    if (mounted) {
      setState(() {
        _allSize = size;
        _sizeLoading = false;
      });
    }
  }

  Widget _downloadStep(QubaPalette p) {
    final size = _allSize;
    return _stepScroll([
      _hero(
        p,
        _iconMedallion(p, Icons.download_rounded),
        tr('onboard_download_title'),
        tr('onboard_download_body'),
      ),
      if (_sizeLoading)
        const Padding(
          padding: EdgeInsets.only(bottom: 14),
          child: LinearProgressIndicator(),
        )
      else if (size != null && size.bytes > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(
            trf(
              size.exact ? 'download_all_size' : 'download_all_size_approx',
              {'size': formatBytes(size.bytes)},
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
        ),
      _option(
        p,
        selected: false,
        icon: Icons.download_rounded,
        title: tr('download_all'),
        subtitle: tr('wifi_only_desc'),
        onTap: () {
          // Enqueue and move on: onboarding never waits on a
          // multi-hundred-MB download. Wi-Fi-only default protects
          // mobile data; the manager shows progress/pause/cancel.
          unawaited(
            AudioService.instance.downloadMany([
              for (var i = 1; i <= 114; i++) i,
            ]),
          );
          _goTo(3);
        },
      ),
      _option(
        p,
        selected: false,
        icon: Icons.playlist_add_check_rounded,
        title: tr('choose_surahs'),
        onTap: () {
          unawaited(
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DownloadsScreen(),
              ),
            ),
          );
        },
      ),
      _option(
        p,
        selected: false,
        icon: Icons.schedule_rounded,
        title: tr('later'),
        onTap: () => _goTo(3),
      ),
    ]);
  }

  // ---------------------------------------------------------------- step 4


  Widget _adhanStep(QubaPalette p) {
    final playing = AdhanPreview.instance.playing.value;
    return _stepScroll([
      _hero(
        p,
        _iconMedallion(p, Icons.mosque_rounded),
        tr('onboard_adhan_title'),
        tr('onboard_adhan_body'),
      ),
      for (final id in AppState.adhanVoices)
        _option(
          p,
          selected: appState.adhanVoice == id,
          icon: appState.adhanVoice == id
              ? Icons.radio_button_checked_rounded
              : Icons.radio_button_unchecked_rounded,
          title: tr('adhan_voice_$id'),
          onTap: () => _setVoice(id),
          trailing: _previewButton(p, AdhanSound.byId(id), playing == id),
        ),
      const SizedBox(height: 4),
      GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Row(
          children: [
            Icon(
              Icons.notifications_active_rounded,
              size: 24,
              color: p.emerald,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                tr('onboard_athan_on'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
            ),
            GlassSwitch(
              value: _athanOn,
              onChanged: (v) => unawaited(_setAthan(v)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _notifCard(p),
    ]);
  }

  Widget _previewButton(QubaPalette p, AdhanSound sound, bool isPlaying) {
    return Tooltip(
      message: isPlaying ? tr('onboard_stop') : tr('onboard_preview'),
      child: InkResponse(
        radius: 24,
        onTap: () => unawaited(_togglePreview(sound)),
        child: AnimatedContainer(
          duration: QubaMotion.fast,
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isPlaying ? p.emerald : p.activeFill,
            border: Border.all(color: p.gold.withValues(alpha: 0.6)),
          ),
          child: Icon(
            isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
            size: 24,
            color: isPlaying ? p.onEmerald : p.activeText,
          ),
        ),
      ),
    );
  }

  Widget _notifCard(QubaPalette p) {
    final granted = _notifGranted == true;
    final denied = _notifAsked && _notifGranted == false;
    return GlassCard(
      tint: granted ? p.activeFill.withValues(alpha: 0.5) : null,
      borderColor: p.gold.withValues(alpha: 0.6),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            granted ? Icons.verified_rounded : Icons.notifications_none_rounded,
            size: 26,
            color: granted ? p.emerald : p.gold,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  granted
                      ? tr('onboard_notif_granted')
                      : tr('onboard_notif_title'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                if (!granted) ...[
                  const SizedBox(height: 3),
                  Text(
                    denied
                        ? tr('onboard_notif_denied')
                        : tr('onboard_notif_body'),
                    style: TextStyle(
                      fontSize: 13.5,
                      color: p.muted,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!granted && !denied) ...[
            const SizedBox(width: 10),
            FilledButton(
              onPressed: () => unawaited(_askNotif()),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                tr('onboard_notif_allow'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
