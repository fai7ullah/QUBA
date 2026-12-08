import 'dart:async';

import 'app_state.dart';
import 'notifications.dart';

/// Counts verses towards the daily reading goal and, the moment the
/// goal is reached, cancels today's gentle evening reminder.
///
/// What counts as "read" (measured, not guessed):
/// * Reader: a verse that stayed (fully) on screen for at least
///   [ReadingTracker.readerDwell] — a quick fling past it does not count.
/// * Mushaf: every verse of a page that stayed open for at least
///   [ReadingTracker.mushafDwell].
/// Each verse counts once per day (see [AppState.noteAyahsRead]).
class ReadingTracker {
  ReadingTracker._();

  static const Duration readerDwell = Duration(seconds: 3);
  static const Duration mushafDwell = Duration(seconds: 12);

  static void record(Iterable<(int, int)> ayahs) {
    if (appState.noteAyahsRead(ayahs)) {
      unawaited(NotificationService.instance.cancelTodayGoalReminder());
    }
  }
}

/// Tracks how long each verse has been on screen and reports the ones
/// that stayed long enough. The screen calls [update] with the verses
/// currently fully visible (on every scroll) and [tick] periodically.
class DwellTracker {
  DwellTracker(this.dwell, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Duration dwell;
  final DateTime Function() _clock;
  final Map<(int, int), DateTime> _since = {};

  /// The verses visible right now.
  void update(Iterable<(int, int)> visible) {
    final now = _clock();
    final set = visible.toSet();
    _since.removeWhere((k, _) => !set.contains(k));
    for (final v in set) {
      _since.putIfAbsent(v, () => now);
    }
  }

  /// Verses visible for at least [dwell]; each is returned once and
  /// then forgotten until it scrolls away and back.
  List<(int, int)> tick() {
    final now = _clock();
    final done = <(int, int)>[];
    _since.forEach((k, t) {
      if (now.difference(t) >= dwell) done.add(k);
    });
    // Keep them in the map with a far-future stamp so they are not
    // reported again while they stay on screen.
    for (final k in done) {
      _since[k] = DateTime(9999);
    }
    return done;
  }

  void clear() => _since.clear();
}
