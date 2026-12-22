import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../app_state.dart';
import '../data.dart';
import '../homewidget/home_widget_service.dart';
import '../i18n.dart';
import '../notifications.dart';
import '../reciters.dart';
import '../sync/backup_service.dart';
import '../quba_icons.dart';
import '../quba_ornaments.dart';
import '../theme.dart';
import '../translation_data.dart';
import '../widgets.dart';
import 'calc_settings.dart';

/// Settings tab: theme, language, text, prayer calculation, location,
/// reminders, feature links, backup, about.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.onOpenFeature});
  final void Function(String key) onOpenFeature;

  Future<void> _useGps(BuildContext context) async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(tr('loc_permission_denied'))));
        }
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
      });
      await NotificationService.instance.scheduleAll(appState);
      await HomeWidgetService.update(appState);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('loc_updated_gps'))));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(trf('loc_error', {'error': '$e'}))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) => ListView(
        // NOT primary: see home_screen.dart — each tab owns its scroll
        // state instead of sharing the route's PrimaryScrollController
        // across the IndexedStack (2026-11-21: this list scrolled down
        // and would not scroll back up on the owner's phone).
        primary: false,
        physics: const ClampingScrollPhysics(),
        // vc32 (2026-12-11 phone video: Settings moved a little
        // around Verse/Features/Backup, then stuck / snapped back).
        // This is a small FINITE page (17 children), but the children
        // are huge and wildly unequal (47px headings beside 600px+
        // cards). With the default 250px cache the sliver disposed
        // cards as they left the cache and ESTIMATED the total extent
        // from the average height of whatever happened to be mounted
        // (measured at 360x804: maxScrollExtent swung 3861..5178
        // against a true 4129 while scrolling), and the async
        // notification card could be recreated at its waiting height
        // (exact-alarm + settings buttons shown) and shrink ~112px
        // when the platform answer arrived, right at the cache
        // boundary above Daily reading. A cache that covers the
        // whole page keeps every child mounted and laid out, so the
        // extent is always exact and nothing is ever recreated
        // mid-scroll — the same guarantee SingleChildScrollView
        // would give, while keeping ListView's per-child
        // RepaintBoundary and offscreen paint culling (a plain
        // Column would repaint every gold card each scroll frame).
        cacheExtent: 20000,
        padding: const EdgeInsetsDirectional.fromSTEB(
          QubaSpace.page,
          QubaSpace.md,
          QubaSpace.page,
          QubaSpace.xxl,
        ),
        children: [
          QubaPatternBackdrop(
            clip: false,
            bleed: const EdgeInsets.fromLTRB(
              QubaSpace.page,
              QubaSpace.md,
              QubaSpace.page,
              QubaSpace.sm,
            ),
            child: Text(
              tr('settings'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: QubaFonts.heading(context),
                fontSize: QubaFonts.isSerif(context) ? 27 : 22,
                height: 1.2,
                fontWeight: FontWeight.w700,
                letterSpacing: QubaFonts.isSerif(context) ? 0 : -0.2,
                color: p.ink,
              ),
            ),
          ),
          _section(context, tr('appearance')),
          GlassCard(
            child: Column(
              children: [
                // Label on its own line: the three-segment control is
                // too wide to share the row — it used to starve the
                // label to one character wide ("Theme" rendered as
                // T/h/e/m/e, one letter per line).
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.brightness_6_rounded, color: p.accent),
                        const SizedBox(width: 12),
                        Text(
                          tr('theme'),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: p.ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    GlassSegmentedControl<ThemeMode>(
                      segments: [
                        GlassSegment(
                          value: ThemeMode.system,
                          label: tr('theme_auto'),
                        ),
                        GlassSegment(
                          value: ThemeMode.light,
                          label: tr('theme_light'),
                        ),
                        GlassSegment(
                          value: ThemeMode.dark,
                          label: tr('theme_dark'),
                        ),
                      ],
                      selected: appState.themeMode,
                      onChanged: (v) =>
                          appState.update(() => appState.themeMode = v),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // Mushaf style: same label-above-control layout as Theme —
                // the two-segment control is too wide to share the row.
                // The IndoPak choice is only offered when the IndoPak text
                // actually loaded (QuranRepository.indopakAvailable); if
                // the asset is missing the whole control is disabled and a
                // note says so, so the style can never point at text that
                // isn't there.
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.menu_book_rounded, color: p.accent),
                        const SizedBox(width: 12),
                        Text(
                          tr('mushaf_style'),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: p.ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    GlassSegmentedControl<String>(
                      segments: [
                        GlassSegment(value: 'madani', label: tr('madani')),
                        GlassSegment(value: 'indopak', label: tr('indopak')),
                      ],
                      selected: appState.mushafStyle,
                      onChanged: QuranRepository.instance.indopakAvailable
                          ? (v) =>
                                appState.update(() => appState.mushafStyle = v)
                          : null,
                    ),
                    if (!QuranRepository.instance.indopakAvailable)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          top: 6,
                          start: 4,
                        ),
                        child: Text(
                          tr('indopak_unavailable'),
                          style: TextStyle(fontSize: 12, color: p.muted),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.language_rounded, color: p.accent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr('language'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: p.ink,
                        ),
                      ),
                    ),
                    // Flexible: the widest language name must never
                    // overflow the card (0.4px over at 390px once the
                    // gold card edge arrived).
                    Flexible(
                      child: DropdownButton<String>(
                        value: appState.lang,
                        isExpanded: true,
                        underline: const SizedBox.shrink(),
                        items: [
                          for (final l in QubaStrings.allLangs)
                            DropdownMenuItem(
                              value: l,
                              child: Text(
                                QubaStrings.langNames[l]!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            appState.update(() => appState.lang = v);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _FontSizeSlider(
                  icon: Icons.text_fields_rounded,
                  label: tr('arabic_text_size'),
                  value: appState.arabicFontSize,
                  min: 20,
                  max: 46,
                  divisions: 26,
                  onCommit: (v) =>
                      appState.update(() => appState.arabicFontSize = v),
                ),
                _FontSizeSlider(
                  icon: Icons.format_size_rounded,
                  label: tr('translation_text_size'),
                  value: appState.translationFontSize,
                  min: 12,
                  max: 26,
                  divisions: 14,
                  onCommit: (v) =>
                      appState.update(() => appState.translationFontSize = v),
                ),
                // Reciter: label-above-control, like Theme — the
                // dropdown holds long names ("Abdul Basit Abdul Samad")
                // and would squeeze the label to one letter wide if it
                // shared the row (seen 2026-11-17: "Reciter" wrapped
                // mid-word, "Translation" went vertical).
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.record_voice_over_rounded, color: p.accent),
                        const SizedBox(width: 12),
                        Text(
                          tr('reciter'),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: p.ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    DropdownButton<String>(
                      value: appState.reciterId,
                      isExpanded: true,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final r in reciters)
                          DropdownMenuItem(
                            value: r.id,
                            child: Text(tr(r.nameKey)),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) appState.setReciter(v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Translation: same label-above-control layout.
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.translate_rounded, color: p.accent),
                        const SizedBox(width: 12),
                        Text(
                          tr('translation'),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: p.ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    DropdownButton<String>(
                      value: appState.translationId,
                      isExpanded: true,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final id in TranslationRepository.ids)
                          DropdownMenuItem(
                            value: id,
                            child: Text(
                              tr(TranslationRepository.labelKeyFor(id)),
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) appState.setTranslation(v);
                      },
                    ),
                  ],
                ),
                if (!TranslationRepository.instance.isAvailable(
                  appState.translationId,
                ))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 4, start: 4),
                    child: Text(
                      tr('translation_unavailable'),
                      style: TextStyle(fontSize: 12, color: p.muted),
                    ),
                  ),
              ],
            ),
          ),
          _section(context, tr('calculation')),
          const CalcSettingsCard(),
          _section(context, tr('location')),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.location_on_rounded, color: p.accent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trLocation(appState.locationName),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: p.ink,
                            ),
                          ),
                          Text(
                            '${appState.lat.toStringAsFixed(4)}, ${appState.lng.toStringAsFixed(4)}',
                            style: TextStyle(fontSize: 13, color: p.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        icon: const Icon(Icons.my_location_rounded),
                        // One line + ellipsis: the Farsi label ("از مکان
                        // من استفاده کن") is wider than its half-width
                        // slot at 320px and overflowed the button.
                        label: Text(
                          tr('use_my_location'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: () => _useGps(context),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.location_city_rounded),
                        label: Text(
                          tr('kabul_default'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: () async {
                          appState.update(() {
                            appState.lat = AppState.kabulLat;
                            appState.lng = AppState.kabulLng;
                            appState.locationName = 'Kabul (default)';
                            appState.locationIsGps = false;
                          });
                          await NotificationService.instance.scheduleAll(
                            appState,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _section(context, tr('reminders')),
          GlassCard(
            child: Column(
              children: [
                const _NotificationStatusCard(),
                const SizedBox(height: 8),
                for (final name in [
                  'Fajr',
                  'Sunrise',
                  'Dhuhr',
                  'Asr',
                  'Maghrib',
                  'Isha',
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        PrayerMedallion(icon: prayerIcon(name), size: 34),
                        const SizedBox(width: 14),
                        Expanded(child: Text(trPrayer(name))),
                        GlassSwitch(
                          value: appState.prayerNotify[name] ?? false,
                          onChanged: (v) async {
                            appState.update(
                              () => appState.prayerNotify[name] = v,
                            );
                            await NotificationService.instance.scheduleAll(
                              appState,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                // Adhan voice, pre-prayer reminder, auto-silent and
                // Friday reminders live on their own screen.
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onOpenFeature('adhan_settings'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Icon(Icons.campaign_rounded, color: p.accent),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('adhan_settings_title'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: p.ink,
                                  ),
                                ),
                                Text(
                                  tr('adhan_settings_desc'),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: p.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: p.muted),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  tr('exact_alarm_note'),
                  style: TextStyle(fontSize: 12.5, color: p.muted),
                ),
                const SizedBox(height: 6),
                Text(
                  tr('oppo_battery_note'),
                  style: TextStyle(fontSize: 12.5, color: p.muted),
                ),
              ],
            ),
          ),
          _section(context, tr('daily_reading')),
          const _DailyReadingCard(),
          _section(context, tr('features')),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            child: Column(
              children: [
                for (final f in [
                  (QubaGlyph.qibla, tr('qibla'), 'qibla'),
                  (QubaGlyph.calendar, tr('calendar'), 'calendar'),
                  (QubaGlyph.khatma, tr('khatma'), 'khatma'),
                  (QubaGlyph.duas, tr('duas'), 'duas'),
                  (QubaGlyph.names, tr('names99'), 'names'),
                  (QubaGlyph.tasbih, tr('tasbih'), 'tasbih'),
                  (QubaGlyph.search, tr('search_quran'), 'search'),
                  (QubaGlyph.live, tr('live_haramain'), 'live_haramain'),
                  (QubaGlyph.quran, tr('downloads_title'), 'downloads'),
                ])
                  ListTile(
                    leading: QubaIcon(f.$1, size: 24, color: p.accent),
                    title: Text(f.$2),
                    trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
                    onTap: () => onOpenFeature(f.$3),
                  ),
              ],
            ),
          ),
          _section(context, tr('backup_title')),
          const _BackupCard(),
          _section(context, tr('privacy_title')),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('analytics_title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: p.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            tr('analytics_desc'),
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    GlassSwitch(
                      value: !appState.analyticsOptOut,
                      onChanged: (v) => appState.update(
                        () => appState.analyticsOptOut = !v,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  tr('privacy_body'),
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.55,
                    color: p.muted,
                  ),
                ),
              ],
            ),
          ),
          _section(context, tr('about')),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'QUBA v1.4.1',
                  style: TextStyle(fontWeight: FontWeight.w800, color: p.ink),
                ),
                const SizedBox(height: 8),
                Text(
                  "${tr('about_text')}\n"
                  '9665930bd9eb8ccc2535d80b68ddd53c7c3ff55a86d19e9b50cbcf7da46a0a1f',
                  style: TextStyle(height: 1.5, fontSize: 13, color: p.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: QubaPalette.of(context).ink,
        ),
      ),
    );
  }
}

/// Local backup & restore (fully offline file export/import, no
/// account). Moved here from the deleted Sync screen when cloud sync
/// was removed (2026-11-21, owner's order): the backup itself stays,
/// only the cloud part went.
class _BackupCard extends StatefulWidget {
  const _BackupCard();

  @override
  State<_BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends State<_BackupCard> {
  bool _busy = false;

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<BackupResult> Function() op) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await op();
      _snack(result.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('backup_subtitle'),
            style: TextStyle(fontSize: 13.5, color: p.muted),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _run(BackupService.instance.exportToFile),
            icon: const Icon(Icons.upload_rounded),
            label: Text(
              tr('backup_export'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            style: FilledButton.styleFrom(
              backgroundColor: p.emerald,
              foregroundColor: p.onEmerald,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () => _run(BackupService.instance.importFromPicker),
            icon: const Icon(Icons.download_rounded),
            label: Text(
              tr('backup_import'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Round 4: live notification permission + scheduling status. The 7-day
/// Athan soak test failed at day 3 with NO notifications at all on the
/// owner's OPPO, so this card makes the state visible instead of failing
/// silently: whether notifications + exact alarms are granted, how many
/// alerts are scheduled, a 1-minute test button, and the way to fix a
/// blocked state (request again, or open the system settings).
class _NotificationStatusCard extends StatefulWidget {
  const _NotificationStatusCard();

  @override
  State<_NotificationStatusCard> createState() =>
      _NotificationStatusCardState();
}

class _NotificationStatusCardState extends State<_NotificationStatusCard>
    with AutomaticKeepAliveClientMixin {
  /// Kept alive inside the Settings ListView (belt and braces: the
  /// list's cache now covers the whole page, see SettingsScreen).
  /// Without either, the card was disposed whenever it scrolled out
  /// of the cache extent, so scrolling back re-queried the
  /// notification permissions over platform channels and changed
  /// height when the answer arrived (buttons appearing or
  /// vanishing) — the list jumped under the finger.
  @override
  bool get wantKeepAlive => true;

  /// Last permission state this process actually saw. A remount
  /// (tab tree rebuilt, language/theme restart) starts from it via
  /// [FutureBuilder.initialData] instead of the waiting defaults
  /// (exact alarms assumed blocked = two extra buttons), so the
  /// card never flips height while the platform re-answers. Only
  /// the very first mount of the process can change height once,
  /// before the user can have scrolled to it.
  static NotificationPermissionState? _lastKnown;

  Future<NotificationPermissionState> _query() =>
      NotificationService.instance.permissionState().then((state) {
        _lastKnown = state;
        return state;
      });

  late Future<NotificationPermissionState> _future;

  /// Last ScheduleResult seen: when scheduleAll runs elsewhere (a
  /// prayer toggle), a new result instance appears and the card
  /// re-queries so the count stays fresh.
  ScheduleResult? _seenResult;

  @override
  void initState() {
    super.initState();
    _future = _query();
    _seenResult = NotificationService.instance.lastResult;
  }

  void _refresh() {
    setState(() {
      _future = _query();
      _seenResult = NotificationService.instance.lastResult;
    });
  }

  Future<void> _requestNotifications() async {
    final ok = await NotificationService.instance
        .requestNotificationPermission();
    _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? tr('notif_now_on') : tr('notif_still_off'))),
    );
  }

  Future<void> _requestExactAlarms() async {
    final ok = await NotificationService.instance.requestExactAlarmPermission();
    _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? tr('exact_alarms_allowed') : tr('exact_alarm_denied'),
        ),
      ),
    );
  }

  Future<void> _sendTest() async {
    final ok = await NotificationService.instance.sendTestNotification();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? tr('notif_test_sent') : tr('notif_test_failed')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = QubaPalette.of(context);
    // A new schedule result (e.g. after a prayer toggle) means the
    // count below changed: re-query the live state in this build.
    final current = NotificationService.instance.lastResult;
    if (!identical(current, _seenResult)) {
      _seenResult = current;
      _future = _query();
    }
    return FutureBuilder<NotificationPermissionState>(
      future: _future,
      initialData: _lastKnown,
      builder: (context, snap) {
        final state = snap.data;
        final notifOk = state?.notificationsEnabled ?? true;
        final exactOk = state?.exactAlarmsEnabled ?? false;
        final result = NotificationService.instance.lastResult;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _statusRow(
              context,
              icon: Icons.notifications_rounded,
              label: tr('notif_permission'),
              granted: notifOk,
              loading: snap.connectionState == ConnectionState.waiting,
            ),
            const SizedBox(height: 6),
            _statusRow(
              context,
              icon: Icons.alarm_rounded,
              label: tr('exact_alarm_permission'),
              granted: exactOk,
              loading: snap.connectionState == ConnectionState.waiting,
            ),
            if (result != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 20,
                    color: p.accent,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      result.failed > 0
                          ? tr('notif_some_failed')
                          : result.scheduled > 0
                          ? trf('notif_scheduled_n', {
                              'count': result.scheduled,
                            })
                          : tr('notif_none_scheduled'),
                      style: TextStyle(fontSize: 13.5, color: p.muted),
                    ),
                  ),
                ],
              ),
            ],
            if (!notifOk) ...[
              const SizedBox(height: 8),
              Text(
                tr('notif_blocked_warning'),
                style: TextStyle(fontSize: 13, color: p.muted),
              ),
            ],
            const SizedBox(height: 10),
            if (!notifOk)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.notifications_active_rounded),
                  label: Text(
                    tr('allow_notifications'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: _requestNotifications,
                ),
              ),
            if (!notifOk) const SizedBox(height: 8),
            if (!exactOk)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.alarm_rounded),
                  label: Text(
                    tr('allow_exact_alarms'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: _requestExactAlarms,
                ),
              ),
            if (!exactOk) const SizedBox(height: 8),
            if (!notifOk || !exactOk)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.settings_rounded),
                  label: Text(
                    tr('notif_open_settings'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: AppSettings.openAppSettings,
                ),
              ),
            if (!notifOk || !exactOk) const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.science_rounded),
                label: Text(
                  tr('notif_test'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onPressed: _sendTest,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _statusRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool granted,
    required bool loading,
  }) {
    final p = QubaPalette.of(context);
    return Row(
      children: [
        Icon(icon, size: 20, color: p.accent),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w600, color: p.ink),
          ),
        ),
        if (loading)
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                granted ? Icons.check_circle_rounded : Icons.cancel_rounded,
                size: 18,
                color: granted ? p.accent : Colors.red.shade700,
              ),
              const SizedBox(width: 5),
              Text(
                granted ? tr('notif_allowed') : tr('notif_blocked'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: granted ? p.accent : Colors.red.shade700,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Daily reading: the reading goal (verses per day), the gentle evening
/// reminder when it is not met yet, and the verse-of-the-day morning
/// notification. Every change reschedules its own notifications.
class _DailyReadingCard extends StatelessWidget {
  const _DailyReadingCard();

  static const goals = [5, 10, 20, 50, 100];

  Future<void> _pickTime(
    BuildContext context,
    int minutes,
    void Function(int) apply,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (picked == null) return;
    apply(picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final loc = MaterialLocalizations.of(context);
    String fmt(int m) =>
        loc.formatTimeOfDay(TimeOfDay(hour: m ~/ 60, minute: m % 60));

    Widget switchRow({
      required IconData icon,
      required String title,
      required String subtitle,
      required bool value,
      required ValueChanged<bool> onChanged,
    }) {
      return Row(
        children: [
          Icon(icon, color: p.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600, color: p.ink),
                ),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: p.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GlassSwitch(value: value, onChanged: onChanged),
        ],
      );
    }

    Widget timeRow(int minutes, void Function(int) apply) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(start: 36, top: 4),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.schedule_rounded, size: 18),
            label: Text(
              '${tr('reminder_time')}: ${fmt(minutes)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onPressed: () => _pickTime(context, minutes, apply),
          ),
        ),
      );
    }

    void rescheduleGoal() =>
        NotificationService.instance.scheduleGoalReminder(appState);
    void rescheduleVotd() =>
        NotificationService.instance.scheduleVerseOfDay(appState);

    return GlassCard(
      key: const ValueKey('settings-daily-reading'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.flag_circle_rounded, color: p.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr('daily_goal'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600, color: p.ink),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  trf('goal_ayahs_n', {'n': appState.dailyGoalAyahs}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: p.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GlassSegmentedControl<int>(
            segments: [
              for (final g in goals) GlassSegment(value: g, label: '$g'),
            ],
            selected: goals.contains(appState.dailyGoalAyahs)
                ? appState.dailyGoalAyahs
                : 10,
            onChanged: (v) {
              appState.setDailyGoal(v);
              rescheduleGoal();
            },
          ),
          const SizedBox(height: 6),
          Text(
            tr('goal_how_counted'),
            style: TextStyle(fontSize: 12.5, color: p.muted),
          ),
          const SizedBox(height: 14),
          switchRow(
            icon: Icons.nights_stay_rounded,
            title: tr('goal_reminder'),
            subtitle: tr('goal_reminder_hint'),
            value: appState.goalReminderOn,
            onChanged: (v) {
              appState.update(() => appState.goalReminderOn = v);
              rescheduleGoal();
            },
          ),
          if (appState.goalReminderOn)
            timeRow(appState.goalReminderMinutes, (m) {
              appState.update(() => appState.goalReminderMinutes = m);
              rescheduleGoal();
            }),
          const SizedBox(height: 14),
          switchRow(
            icon: Icons.auto_awesome_rounded,
            title: tr('votd_title'),
            subtitle: tr('votd_notify_hint'),
            value: appState.votdNotify,
            onChanged: (v) {
              appState.update(() => appState.votdNotify = v);
              rescheduleVotd();
            },
          ),
          if (appState.votdNotify)
            timeRow(appState.votdMinutes, (m) {
              appState.update(() => appState.votdMinutes = m);
              rescheduleVotd();
            }),
        ],
      ),
    );
  }
}

/// A text-size row + slider that keeps the dragged value LOCAL while
/// the finger moves and commits it to appState once, on release.
/// Committing on every drag event (as before) notified the whole
/// app — root MaterialApp and all five tabs rebuilt — and rewrote
/// every preference dozens of times per drag, which made Settings
/// stutter. The number and thumb still follow the finger exactly.
class _FontSizeSlider extends StatefulWidget {
  const _FontSizeSlider({
    required this.icon,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onCommit,
  });
  final IconData icon;
  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onCommit;

  @override
  State<_FontSizeSlider> createState() => _FontSizeSliderState();
}

class _FontSizeSliderState extends State<_FontSizeSlider> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final value = (_dragging ?? widget.value).clamp(widget.min, widget.max);
    return Column(
      children: [
        Row(
          children: [
            Icon(widget.icon, color: p.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w600, color: p.ink),
              ),
            ),
            Text(
              '${value.round()}',
              style: TextStyle(fontWeight: FontWeight.w700, color: p.ink),
            ),
          ],
        ),
        Slider(
          value: value.toDouble(),
          min: widget.min,
          max: widget.max,
          divisions: widget.divisions,
          label: value.round().toString(),
          onChanged: (v) => setState(() => _dragging = v),
          onChangeEnd: (v) {
            setState(() => _dragging = null);
            if (v != widget.value) widget.onCommit(v);
          },
        ),
      ],
    );
  }
}
