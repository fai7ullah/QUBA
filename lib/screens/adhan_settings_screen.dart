import 'package:flutter/material.dart';

import '../app_state.dart';
import '../audio.dart';
import '../i18n.dart';
import '../notifications.dart';
import '../prayer_native.dart';
import '../theme.dart';
import '../widgets.dart';

/// Settings > Adhan & prayer alerts: the Adhan voice (with a separate
/// Fajr choice and a preview button), the heads-up before each prayer,
/// auto-silent during prayer (Do Not Disturb access) and the Friday
/// reminders. Every change reschedules the alerts at once.
class AdhanSettingsScreen extends StatefulWidget {
  const AdhanSettingsScreen({super.key});

  @override
  State<AdhanSettingsScreen> createState() => _AdhanSettingsScreenState();
}

class _AdhanSettingsScreenState extends State<AdhanSettingsScreen>
    with WidgetsBindingObserver {
  /// Live Do Not Disturb access (null while the first query runs).
  bool? _dndAccess;

  /// True after we sent the user to the DND settings page to turn
  /// auto-silent on: when they come back, finish (or explain) the flow.
  bool _awaitingDnd = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshAccess();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AdhanPreview.instance.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _onResumed();
  }

  Future<void> _refreshAccess() async {
    final ok = await SilentModeBridge.instance.hasAccess();
    if (mounted) setState(() => _dndAccess = ok);
  }

  Future<void> _onResumed() async {
    final ok = await SilentModeBridge.instance.hasAccess();
    if (!mounted) return;
    setState(() => _dndAccess = ok);
    if (!_awaitingDnd) return;
    _awaitingDnd = false;
    if (ok) {
      _apply(() => appState.autoSilent = true);
      _snack(tr('dnd_granted_on'));
    } else {
      _snack(tr('dnd_not_granted'));
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Change a setting and reschedule every alert that depends on it.
  void _apply(VoidCallback change) {
    appState.update(change);
    NotificationService.instance.scheduleAll(appState);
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
    if (!ok) _snack(tr('adhan_preview_failed'));
  }

  Future<void> _setAutoSilent(bool on) async {
    if (!on) {
      _apply(() => appState.autoSilent = false);
      return;
    }
    final ok = await SilentModeBridge.instance.hasAccess();
    if (!mounted) return;
    setState(() => _dndAccess = ok);
    if (ok) {
      _apply(() => appState.autoSilent = true);
      return;
    }
    await _askDndAccess();
  }

  Future<void> _askDndAccess() async {
    final p = QubaPalette.of(context);
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bgSecondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(tr('dnd_access_title')),
        content: Text(tr('dnd_access_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(tr('dnd_open_settings')),
          ),
        ],
      ),
    );
    if (go != true) return;
    final opened = await SilentModeBridge.instance.openAccessSettings();
    if (opened) {
      _awaitingDnd = true;
    } else {
      _snack(tr('dnd_not_granted'));
    }
  }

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
            builder: (context, _) => ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(
                QubaSpace.page,
                QubaSpace.md,
                QubaSpace.page,
                QubaSpace.xxl,
              ),
              children: [
                TitleRow(
                  title: tr('adhan_settings_title'),
                  subtitle: tr('adhan_settings_desc'),
                ),
                const SizedBox(height: 20),
                SectionLabel(tr('adhan_voice')),
                const SizedBox(height: 8),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _muted(p, tr('adhan_voice_desc')),
                      const SizedBox(height: 6),
                      for (final id in AppState.adhanVoices)
                        _voiceRow(
                          p,
                          label: tr('adhan_voice_$id'),
                          selected: appState.adhanVoice == id,
                          sound: AdhanSound.byId(id),
                          onSelect: () =>
                              _apply(() => appState.adhanVoice = id),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SectionLabel(tr('fajr_adhan_voice')),
                const SizedBox(height: 8),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _muted(p, tr('fajr_adhan_voice_desc')),
                      const SizedBox(height: 6),
                      for (final id in AppState.fajrAdhanVoices)
                        _voiceRow(
                          p,
                          label: tr('adhan_voice_$id'),
                          selected: appState.fajrAdhanVoice == id,
                          sound: id == 'same' ? null : AdhanSound.byId(id),
                          onSelect: () =>
                              _apply(() => appState.fajrAdhanVoice = id),
                        ),
                      const SizedBox(height: 8),
                      _muted(p, tr('adhan_voice_note'), size: 12),
                      const SizedBox(height: 6),
                      _muted(p, tr('adhan_credits'), size: 11.5),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SectionLabel(tr('countdown_notif')),
                const SizedBox(height: 8),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _switchRow(
                        p,
                        icon: Icons.timer_outlined,
                        title: tr('countdown_notif'),
                        subtitle: null,
                        value: appState.prayerCountdownNotif,
                        onChanged: (v) =>
                            _apply(() => appState.prayerCountdownNotif = v),
                      ),
                      const SizedBox(height: 8),
                      _muted(p, tr('countdown_notif_desc')),
                      const SizedBox(height: 6),
                      _muted(p, tr('adhan_screen_note'), size: 12),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SectionLabel(tr('pre_reminder')),
                const SizedBox(height: 8),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _muted(p, tr('pre_reminder_desc')),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final m in AppState.preReminderOptions)
                            _chip(
                              p,
                              m == 0
                                  ? tr('pre_reminder_off')
                                  : trf('minutes_n', {'minutes': m}),
                              appState.preReminderMinutes == m,
                              () =>
                                  _apply(() => appState.preReminderMinutes = m),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SectionLabel(tr('auto_silent')),
                const SizedBox(height: 8),
                _autoSilentCard(p),
                const SizedBox(height: 20),
                SectionLabel(tr('friday_reminders')),
                const SizedBox(height: 8),
                GlassCard(
                  child: Column(
                    children: [
                      _switchRow(
                        p,
                        icon: Icons.mosque_rounded,
                        title: tr('jumuah_reminder'),
                        subtitle: tr('jumuah_reminder_desc'),
                        value: appState.jumuahReminder,
                        onChanged: (v) =>
                            _apply(() => appState.jumuahReminder = v),
                      ),
                      const SizedBox(height: 10),
                      _switchRow(
                        p,
                        icon: Icons.menu_book_rounded,
                        title: tr('kahf_reminder'),
                        subtitle: tr('kahf_reminder_desc'),
                        value: appState.kahfReminder,
                        onChanged: (v) =>
                            _apply(() => appState.kahfReminder = v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _autoSilentCard(QubaPalette p) {
    final on = appState.autoSilent;
    final access = _dndAccess;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _switchRow(
            p,
            icon: Icons.volume_off_rounded,
            title: tr('auto_silent'),
            subtitle: null,
            value: on,
            onChanged: _setAutoSilent,
          ),
          const SizedBox(height: 8),
          _muted(p, tr('auto_silent_desc')),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.do_not_disturb_on_rounded, size: 20, color: p.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr('dnd_access'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600, color: p.ink),
                ),
              ),
              const SizedBox(width: 8),
              if (access == null)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(
                  access ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  size: 18,
                  color: access ? p.accent : Colors.red.shade700,
                ),
              const SizedBox(width: 4),
              if (access != null)
                Flexible(
                  child: Text(
                    access ? tr('notif_allowed') : tr('notif_blocked'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: access ? p.accent : Colors.red.shade700,
                    ),
                  ),
                ),
            ],
          ),
          if (on && access == false) ...[
            const SizedBox(height: 8),
            _muted(p, tr('dnd_revoked_warning')),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.settings_rounded),
              label: Text(
                tr('dnd_open_settings'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onPressed: () async {
                final opened = await SilentModeBridge.instance
                    .openAccessSettings();
                if (!opened) _snack(tr('dnd_not_granted'));
              },
            ),
          ],
          if (on) ...[
            const SizedBox(height: 14),
            Text(
              tr('auto_silent_duration'),
              style: TextStyle(fontWeight: FontWeight.w600, color: p.ink),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in AppState.autoSilentOptions)
                  _chip(
                    p,
                    trf('minutes_n', {'minutes': m}),
                    appState.autoSilentMinutes == m,
                    () => _apply(() => appState.autoSilentMinutes = m),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              tr('auto_silent_mode'),
              style: TextStyle(fontWeight: FontWeight.w600, color: p.ink),
            ),
            const SizedBox(height: 8),
            GlassSegmentedControl<String>(
              segments: [
                GlassSegment(
                  value: 'vibrate',
                  label: tr('auto_silent_vibrate'),
                ),
                GlassSegment(value: 'silent', label: tr('auto_silent_silent')),
              ],
              selected: appState.autoSilentMode,
              onChanged: (v) => _apply(() => appState.autoSilentMode = v),
            ),
            const SizedBox(height: 10),
            _muted(p, tr('auto_silent_restore_note'), size: 12),
          ],
        ],
      ),
    );
  }

  Widget _muted(QubaPalette p, String text, {double size = 13}) => Text(
    text,
    style: TextStyle(fontSize: size, height: 1.4, color: p.muted),
  );

  /// One selectable voice: radio mark + label, and a preview button
  /// (none for "same as other prayers").
  Widget _voiceRow(
    QubaPalette p, {
    required String label,
    required bool selected,
    required AdhanSound? sound,
    required VoidCallback onSelect,
  }) {
    final playing =
        sound != null && AdhanPreview.instance.playing.value == sound.id;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onSelect,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 22,
                color: selected ? p.accent : p.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: p.ink,
                  ),
                ),
              ),
              if (sound != null)
                IconButton(
                  tooltip: playing ? tr('adhan_stop') : tr('adhan_preview'),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    playing
                        ? Icons.stop_circle_rounded
                        : Icons.play_circle_fill_rounded,
                    color: p.accent,
                    size: 30,
                  ),
                  onPressed: () => _togglePreview(sound),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _switchRow(
    QubaPalette p, {
    required IconData icon,
    required String title,
    required String? subtitle,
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
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w600, color: p.ink),
              ),
              if (subtitle != null)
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

  Widget _chip(QubaPalette p, String label, bool selected, VoidCallback onTap) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: selected ? p.activeFill : p.cardFill,
            border: Border.all(
              color: selected ? p.gold : p.cardBorder,
              width: 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: selected ? p.activeText : p.ink,
            ),
          ),
        ),
      ),
    );
  }
}
