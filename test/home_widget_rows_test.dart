import 'package:flutter_test/flutter_test.dart';
import 'package:quba/app_state.dart';
import 'package:quba/homewidget/home_widget_service.dart';
import 'package:quba/prayer_service.dart';

void main() {
  group('HomeWidgetService.largeRows', () {
    final s = AppState();

    test('highlights the next prayer of today', () {
      final day = DateTime(2026, 3, 10);
      final today = PrayerService.dayList(day, s);
      final now = today[2].time.subtract(const Duration(minutes: 1));
      final rows = HomeWidgetService.largeRows(now, s);
      expect(rows.nextIndex, 2);
      expect(rows.day.length, 6);
      expect(rows.day.first.time.day, now.day);
    });

    test('after Isha lists tomorrow with Fajr highlighted', () {
      final day = DateTime(2026, 3, 10);
      final today = PrayerService.dayList(day, s);
      final now = today[5].time.add(const Duration(minutes: 1));
      final rows = HomeWidgetService.largeRows(now, s);
      expect(rows.nextIndex, 0);
      expect(rows.day.first.name, 'Fajr');
      expect(rows.day.first.time.day, 11);
    });
  });
}
