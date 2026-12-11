import 'package:flutter/material.dart';

import '../i18n.dart';
import '../islamic_events.dart';
import '../quba_icons.dart';
import '../theme.dart';
import '../widgets.dart';

/// "Today", "Tomorrow" or "in N days" for an event [daysLeft] away.
String eventCountdownText(int daysLeft) {
  if (daysLeft <= 0) return tr('events_today');
  if (daysLeft == 1) return tr('events_tomorrow');
  return trf('events_in_days', {'n': daysLeft});
}

/// Short badge form: "Today", "Tomorrow" or "N days".
String eventBadgeText(int daysLeft) {
  if (daysLeft <= 0) return tr('events_today');
  if (daysLeft == 1) return tr('events_tomorrow');
  return trf('events_days_left', {'n': daysLeft});
}

/// Gregorian date in the UI language ("12 March 2027").
String eventGregorianText(DateTime d) =>
    '${d.day} ${tr('greg_month_${d.month}')} ${d.year}';

/// Upcoming Islamic events for the next 12 months, each with its
/// Hijri and Gregorian date and a countdown in days.
class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key, this.now});

  /// Test hook: the "today" to count from (defaults to the clock).
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final events = upcomingIslamicEvents(now ?? DateTime.now());
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              QubaSpace.page,
              QubaSpace.md,
              QubaSpace.page,
              QubaSpace.xxl,
            ),
            children: [
              TitleRow(
                title: tr('events_title'),
                subtitle: tr('events_subtitle'),
              ),
              const SizedBox(height: QubaSpace.lg),
              GlassCard(
                padding: const EdgeInsets.symmetric(vertical: QubaSpace.xs),
                child: Column(
                  children: [
                    for (var i = 0; i < events.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          indent: QubaSpace.lg,
                          endIndent: QubaSpace.lg,
                          color: p.gold.withValues(alpha: 0.22),
                        ),
                      _EventRow(event: events[i]),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: QubaSpace.lg),
              Text(
                tr('events_note'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event});
  final IslamicEvent event;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final soon = event.daysLeft <= 1;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: QubaSpace.lg,
        vertical: QubaSpace.md,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.activeFill,
            ),
            child: QubaIcon(QubaGlyph.moon, size: 20, color: p.gold),
          ),
          const SizedBox(width: QubaSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(event.key),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700, color: p.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  '${event.hijri.localizedString()} · '
                  '${eventGregorianText(event.date)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: p.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: QubaSpace.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: QubaSpace.sm + 2,
              vertical: QubaSpace.xs,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(QubaRadius.sm),
              color: soon ? p.gold.withValues(alpha: 0.18) : p.activeFill,
            ),
            child: Text(
              eventBadgeText(event.daysLeft),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: soon ? p.gold : p.emerald,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
