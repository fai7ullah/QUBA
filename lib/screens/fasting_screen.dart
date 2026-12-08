import 'package:flutter/material.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../notifications.dart';
import '../prayer_calc.dart';
import '../theme.dart';
import '../widgets.dart';

/// Fasting tracker: log Ramadan, voluntary (sunnah) and make-up (qaza)
/// fasts on a month calendar, see this month's and this year's totals,
/// keep a counter of make-up fasts still owed, and turn on a reminder
/// the evening before Monday and Thursday.
///
/// Data lives in [AppState] (fastLog / qazaOwedTotal / fastReminder),
/// so it is persisted and included in local backups. The Ramadan
/// screen links here; the Ramadan daily goals stay where they are.
class FastingScreen extends StatefulWidget {
  const FastingScreen({super.key});

  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

/// Display colour for a fast type.
Color fastTypeColor(QubaPalette p, String type) => switch (type) {
  'ramadan' => p.emerald,
  'sunnah' => p.gold,
  _ => const Color(0xFFB0744A), // qaza: warm bronze, readable light + dark
};

IconData fastTypeIcon(String type) => switch (type) {
  'ramadan' => Icons.nightlight_round_rounded,
  'sunnah' => Icons.wb_twilight_rounded,
  _ => Icons.replay_rounded,
};

class _FastingScreenState extends State<FastingScreen> {
  /// Week starts on Saturday (Afghan week), like the Calendar screen.
  static const List<int> _weekdays = [6, 7, 1, 2, 3, 4, 5];

  late DateTime _month; // first day of the shown Gregorian month

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  void _shiftMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  /// i18n key of the sunnah reason for [date], or null.
  static String? sunnahReason(DateTime date) {
    final h = HijriDate.fromDate(date);
    if (h.month == 9) return null; // Ramadan itself
    if (h.month == 12 && h.day == 9) return 'fast_reason_arafah';
    if (h.month == 1 && (h.day == 9 || h.day == 10)) {
      return 'fast_reason_ashura';
    }
    if (h.day >= 13 && h.day <= 15) return 'fast_reason_white_days';
    if (date.weekday == DateTime.monday) return 'fast_reason_monday';
    if (date.weekday == DateTime.thursday) return 'fast_reason_thursday';
    return null;
  }

  String _gregString(DateTime d) =>
      '${d.day} ${tr('greg_month_${d.month}')} ${d.year}';

  Future<void> _toggleReminder(bool on) async {
    appState.update(() => appState.fastReminder = on);
    if (on) {
      await NotificationService.instance.requestNotificationPermission();
    }
    await NotificationService.instance.scheduleFasting(appState);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr(on ? 'fast_reminder_on' : 'fast_reminder_off')),
      ),
    );
  }

  Future<void> _openDay(DateTime date) async {
    final p = QubaPalette.of(context);
    final current = appState.fastOn(date);
    final hijri = HijriDate.fromDate(date);
    final forbidden = NotificationService.isForbiddenFastDay(date);
    final future = date.isAfter(_today);
    final reason = sunnahReason(date);
    final suggested = hijri.month == 9 ? 'ramadan' : 'sunnah';
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _gregString(date),
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                hijri.localizedString(),
                style: TextStyle(fontSize: 14, color: p.muted),
              ),
              if (reason != null && !forbidden) ...[
                const SizedBox(height: 10),
                _note(p, Icons.star_rounded, p.gold, tr(reason)),
              ],
              const SizedBox(height: 14),
              if (forbidden)
                _note(p, Icons.block_rounded, p.muted, tr('fast_forbidden_day'))
              else if (future)
                _note(p, Icons.schedule_rounded, p.muted, tr('fast_future_day'))
              else ...[
                for (final type in AppState.fastTypes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _typeOption(
                      p,
                      type,
                      selected: current == type,
                      suggested: current == null && type == suggested,
                      onTap: () {
                        appState.setFast(date, type);
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                if (current != null)
                  TextButton.icon(
                    onPressed: () {
                      appState.setFast(date, null);
                      Navigator.pop(ctx);
                    },
                    icon: Icon(Icons.close_rounded, color: p.muted),
                    label: Text(
                      tr('fast_clear'),
                      style: TextStyle(
                        color: p.muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _note(QubaPalette p, IconData icon, Color color, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.activeFill,
        borderRadius: BorderRadius.circular(QubaRadius.md),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _typeOption(
    QubaPalette p,
    String type, {
    required bool selected,
    required bool suggested,
    required VoidCallback onTap,
  }) {
    final c = fastTypeColor(p, type);
    return GlassCard(
      radius: QubaRadius.md,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: selected ? c : null,
      tint: selected ? c.withValues(alpha: 0.12) : null,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.withValues(alpha: 0.16),
              border: Border.all(color: c.withValues(alpha: 0.7)),
            ),
            child: Icon(fastTypeIcon(type), size: 19, color: c),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('fast_type_$type'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                Text(
                  tr('fast_type_${type}_desc'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: p.muted),
                ),
              ],
            ),
          ),
          if (selected)
            Icon(Icons.check_circle_rounded, color: c)
          else if (suggested)
            Icon(Icons.radio_button_unchecked_rounded, color: p.muted),
        ],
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
            builder: (context, _) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                QubaSpace.page,
                QubaSpace.md,
                QubaSpace.page,
                QubaSpace.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TitleRow(
                    title: tr('fasting'),
                    subtitle: HijriDate.fromDate(_today).localizedString(),
                  ),
                  const SizedBox(height: QubaSpace.xl),
                  _todayCard(p),
                  const SizedBox(height: QubaSpace.lg),
                  _calendarCard(p),
                  const SizedBox(height: QubaSpace.xl),
                  SectionLabel(tr('fast_totals')),
                  const SizedBox(height: QubaSpace.sm),
                  _totalsCard(p),
                  const SizedBox(height: QubaSpace.xl),
                  SectionLabel(tr('fast_qaza_title')),
                  const SizedBox(height: QubaSpace.sm),
                  _qazaCard(p),
                  const SizedBox(height: QubaSpace.xl),
                  SectionLabel(tr('fast_reminder_section')),
                  const SizedBox(height: QubaSpace.sm),
                  _reminderCard(p),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// "Today" card: what is logged today, with one tap to log/change.
  Widget _todayCard(QubaPalette p) {
    final today = _today;
    final logged = appState.fastOn(today);
    final forbidden = NotificationService.isForbiddenFastDay(today);
    final reason = sunnahReason(today);
    final String line;
    if (logged != null) {
      line = trf('fast_today_logged', {'type': tr('fast_type_$logged')});
    } else if (forbidden) {
      line = tr('fast_forbidden_day');
    } else if (HijriDate.fromDate(today).month == 9) {
      line = tr('fast_today_ramadan');
    } else if (reason != null) {
      line = tr(reason);
    } else {
      line = tr('fast_today_none');
    }
    final c = logged != null ? fastTypeColor(p, logged) : p.accent;
    return GlassCard(
      onTap: forbidden ? null : () => _openDay(today),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.withValues(alpha: 0.14),
              border: Border.all(color: c.withValues(alpha: 0.6)),
            ),
            child: Icon(
              logged != null
                  ? Icons.check_rounded
                  : Icons.restaurant_menu_rounded,
              color: c,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('today'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  line,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
              ],
            ),
          ),
          if (!forbidden) ...[
            const SizedBox(width: 8),
            Text(
              tr(logged == null ? 'fast_log' : 'fast_change'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: p.accent,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _calendarCard(QubaPalette p) {
    final first = _month;
    final daysInMonth = DateTime(first.year, first.month + 1, 0).day;
    final offset = _weekdays.indexOf(first.weekday);
    final today = _today;
    final hStart = HijriDate.fromDate(first);
    final hEnd = HijriDate.fromDate(
      DateTime(first.year, first.month, daysInMonth),
    );
    final hijriRange = hStart.month == hEnd.month
        ? '${tr('hijri_month_${hStart.month}')} ${hStart.year}'
        : '${tr('hijri_month_${hStart.month}')} – '
              '${tr('hijri_month_${hEnd.month}')} ${hEnd.year}';
    final isCurrent = first.year == today.year && first.month == today.month;
    return GlassCard(
      padding: const EdgeInsets.all(QubaSpace.md),
      child: Column(
        children: [
          Row(
            children: [
              _navButton(p, Icons.chevron_left_rounded, () => _shiftMonth(-1)),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${tr('greg_month_${first.month}')} ${first.year}',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                    Text(
                      hijriRange,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: p.muted),
                    ),
                  ],
                ),
              ),
              _navButton(p, Icons.chevron_right_rounded, () => _shiftMonth(1)),
            ],
          ),
          if (!isCurrent) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () =>
                  setState(() => _month = DateTime(today.year, today.month)),
              icon: Icon(Icons.today_rounded, size: 18, color: p.accent),
              label: Text(
                tr('today'),
                style: TextStyle(color: p.accent, fontWeight: FontWeight.w700),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              for (final d in _weekdays)
                Expanded(
                  child: Text(
                    tr('weekday_abbr_$d'),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.muted,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            primary: false,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 0.9,
            ),
            itemCount: offset + daysInMonth,
            itemBuilder: (context, i) {
              if (i < offset) return const SizedBox.shrink();
              final date = DateTime(first.year, first.month, i - offset + 1);
              return _dayCell(p, date, today);
            },
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final t in AppState.fastTypes)
                _legend(p, fastTypeColor(p, t), tr('fast_type_$t')),
              _legend(p, null, tr('fast_legend_sunnah_day')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _navButton(QubaPalette p, IconData icon, VoidCallback onTap) {
    return GlassCard(
      radius: 16,
      padding: const EdgeInsets.all(8),
      onTap: onTap,
      child: Icon(icon, size: 22, color: p.accent),
    );
  }

  Widget _legend(QubaPalette p, Color? c, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: c == null ? 5 : 10,
          height: c == null ? 5 : 10,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c ?? p.gold),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 12, color: p.muted)),
      ],
    );
  }

  Widget _dayCell(QubaPalette p, DateTime date, DateTime today) {
    final type = appState.fastOn(date);
    final isToday = date == today;
    final future = date.isAfter(today);
    final hint = type == null && sunnahReason(date) != null;
    final forbidden = NotificationService.isForbiddenFastDay(date);
    final c = type == null ? null : fastTypeColor(p, type);
    return Semantics(
      button: true,
      label: _gregString(date),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openDay(date),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: c?.withValues(alpha: p.dark ? 0.32 : 0.2),
            border: isToday
                ? Border.all(color: p.accent, width: 1.6)
                : c != null
                ? Border.all(color: c.withValues(alpha: 0.8))
                : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: type != null || isToday
                      ? FontWeight.w800
                      : FontWeight.w500,
                  color: future || forbidden
                      ? p.muted.withValues(alpha: 0.6)
                      : p.ink,
                  decoration: forbidden ? TextDecoration.lineThrough : null,
                ),
              ),
              if (hint)
                Positioned(
                  bottom: 5,
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.gold,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _totalsCard(QubaPalette p) {
    final now = _today;
    final m = _month;
    Widget stat(String type) {
      final c = fastTypeColor(p, type);
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: c.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(QubaRadius.md),
            border: Border.all(color: c.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              Text(
                '${appState.fastCount(type: type, year: m.year, month: m.month)}',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                tr('fast_type_$type'),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            trf('fast_month_of', {
              'month': '${tr('greg_month_${m.month}')} ${m.year}',
            }),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: p.muted,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              stat('ramadan'),
              const SizedBox(width: 8),
              stat('sunnah'),
              const SizedBox(width: 8),
              stat('qaza'),
            ],
          ),
          const SizedBox(height: 14),
          _totalRow(
            p,
            trf('fast_year_total', {'year': now.year}),
            appState.fastCount(year: now.year),
          ),
          Divider(height: 18, color: p.gold.withValues(alpha: 0.22)),
          _totalRow(p, tr('fast_all_time'), appState.fastTotal()),
        ],
      ),
    );
  }

  Widget _totalRow(QubaPalette p, String label, int n) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 14.5, color: p.ink)),
        ),
        Text(
          trf('fast_n_fasts', {'n': n}),
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: p.accent,
          ),
        ),
      ],
    );
  }

  Widget _qazaCard(QubaPalette p) {
    final remaining = appState.qazaRemaining;
    final c = fastTypeColor(p, 'qaza');
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _roundButton(
                p,
                Icons.remove_rounded,
                remaining > 0 ? () => appState.adjustQazaRemaining(-1) : null,
                tr('fast_qaza_less'),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '$remaining',
                      style: TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        color: c,
                      ),
                    ),
                    Text(
                      tr('fast_qaza_remaining'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: p.muted,
                      ),
                    ),
                  ],
                ),
              ),
              _roundButton(
                p,
                Icons.add_rounded,
                () => appState.adjustQazaRemaining(1),
                tr('fast_qaza_more'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            trf('fast_qaza_made_up', {'n': appState.qazaMadeUp}),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: p.ink),
          ),
          const SizedBox(height: 4),
          Text(
            tr('fast_qaza_help'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: p.muted),
          ),
        ],
      ),
    );
  }

  Widget _roundButton(
    QubaPalette p,
    IconData icon,
    VoidCallback? onTap,
    String label,
  ) {
    return Semantics(
      button: true,
      label: label,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: GlassCard(
          radius: 24,
          padding: const EdgeInsets.all(12),
          onTap: onTap,
          child: Icon(icon, size: 22, color: p.accent),
        ),
      ),
    );
  }

  Widget _reminderCard(QubaPalette p) {
    return GlassCard(
      child: Row(
        children: [
          Icon(Icons.notifications_active_rounded, color: p.gold),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('fast_reminder_title'),
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr('fast_reminder_desc'),
                  style: TextStyle(fontSize: 12.5, color: p.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GlassSwitch(value: appState.fastReminder, onChanged: _toggleReminder),
        ],
      ),
    );
  }
}
