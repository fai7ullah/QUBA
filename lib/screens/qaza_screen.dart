import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../theme.dart';
import '../feel.dart';
import '../widgets.dart';

/// Qaza (missed prayers) tracker: how many of each prayer are still
/// owed, a one-tap "prayed one" per prayer, +/- corrections, a bulk
/// "add missed days", and the running made-up total. Counts live in
/// [AppState.qaza] and are part of the local backup.
class QazaScreen extends StatelessWidget {
  const QazaScreen({super.key});

  Future<void> _addDaysDialog(BuildContext context) async {
    final p = QubaPalette.of(context);
    final controller = TextEditingController();
    var includeWitr = appState.asrHanafi;
    final days = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          backgroundColor: p.bgSecondary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(tr('qaza_add_days')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr('qaza_add_days_body'),
                style: TextStyle(fontSize: 13.5, color: p.muted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(5),
                ],
                decoration: InputDecoration(labelText: tr('qaza_days_label')),
                onSubmitted: (v) =>
                    Navigator.of(context).pop(int.tryParse(v.trim())),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: includeWitr,
                title: Text(tr('qaza_include_witr')),
                onChanged: (v) => setLocal(() => includeWitr = v ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(tr('cancel')),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(int.tryParse(controller.text)),
              child: Text(tr('qaza_add')),
            ),
          ],
        ),
      ),
    );
    if (days != null && days > 0) {
      appState.qazaAddDays(
        days.clamp(1, AppState.qazaMax).toInt(),
        includeWitr: includeWitr,
      );
    }
  }

  Future<void> _confirmReset(BuildContext context) async {
    final p = QubaPalette.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: p.bgSecondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(tr('qaza_reset')),
        content: Text(tr('qaza_reset_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(tr('qaza_reset')),
          ),
        ],
      ),
    );
    if (ok == true) appState.qazaReset();
  }

  void _makeUp(BuildContext context, String prayer) {
    if (appState.qazaFor(prayer) <= 0) return;
    HapticFeedback.lightImpact();
    appState.qazaMakeUp(prayer);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(trf('qaza_prayed_snack', {'prayer': trPrayer(prayer)})),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: appState,
            builder: (context, _) {
              final total = appState.qazaTotal;
              return ListView(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  QubaSpace.page,
                  QubaSpace.md,
                  QubaSpace.page,
                  QubaSpace.xxl,
                ),
                children: [
                  TitleRow(title: tr('qaza'), subtitle: tr('qaza_desc')),
                  const SizedBox(height: 18),
                  GlassCard(
                    child: Row(
                      children: [
                        Expanded(child: _stat(p, tr('qaza_owed'), total)),
                        Container(
                          width: 1,
                          height: 44,
                          color: p.gold.withValues(alpha: 0.3),
                        ),
                        Expanded(
                          child: _stat(
                            p,
                            tr('qaza_made_up'),
                            appState.qazaPrayersMadeUp,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (total == 0) ...[
                    EmptyState(
                      compact: true,
                      icon: Icons.check_rounded,
                      title: tr('empty_qaza_title'),
                      hint: tr('qaza_empty'),
                    ),
                    const SizedBox(height: 6),
                  ],
                  GlassCard(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 12,
                    ),
                    child: Column(
                      children: [
                        for (
                          var i = 0;
                          i < AppState.qazaPrayers.length;
                          i++
                        ) ...[
                          if (i > 0)
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: p.gold.withValues(alpha: 0.18),
                            ),
                          _prayerRow(context, p, AppState.qazaPrayers[i]),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    icon: const Icon(Icons.playlist_add_rounded),
                    label: Text(
                      tr('qaza_add_days'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.emerald,
                      foregroundColor: p.onEmerald,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () => _addDaysDialog(context),
                  ),
                  if (total > 0) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      icon: const Icon(Icons.restart_alt_rounded),
                      label: Text(
                        tr('qaza_reset'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: () => _confirmReset(context),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    tr('qaza_tip'),
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: p.muted,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _stat(QubaPalette p, String label, int value) {
    return Column(
      children: [
        Text(
          '$value',
          maxLines: 1,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: p.ink,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, color: p.muted),
        ),
      ],
    );
  }

  Widget _prayerRow(BuildContext context, QubaPalette p, String prayer) {
    final count = appState.qazaFor(prayer);
    return SizedBox(
      height: 64,
      child: Row(
        children: [
          PrayerMedallion(icon: prayerIcon(prayer), size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trPrayer(prayer),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                Text(
                  trf('qaza_left', {'count': count}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: p.muted),
                ),
              ],
            ),
          ),
          _iconBtn(
            p,
            icon: Icons.remove_rounded,
            tooltip: tr('qaza_remove_one'),
            onTap: count > 0 ? () => appState.qazaAdjust(prayer, -1) : null,
          ),
          _iconBtn(
            p,
            icon: Icons.add_rounded,
            tooltip: tr('qaza_add_one'),
            onTap: () => appState.qazaAdjust(prayer, 1),
          ),
          _iconBtn(
            p,
            icon: Icons.check_circle_rounded,
            tooltip: tr('qaza_mark_prayed'),
            onTap: count > 0 ? () => _makeUp(context, prayer) : null,
            filled: true,
          ),
        ],
      ),
    );
  }

  Widget _iconBtn(
    QubaPalette p, {
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
    bool filled = false,
  }) {
    final enabled = onTap != null;
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      padding: EdgeInsets.zero,
      onPressed: onTap,
      icon: Icon(
        icon,
        size: filled ? 28 : 22,
        color: enabled
            ? (filled ? p.accent : p.ink)
            : p.muted.withValues(alpha: 0.4),
      ),
    );
  }
}
