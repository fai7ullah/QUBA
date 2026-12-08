import 'app_state.dart';
import 'data.dart';
import 'translation_data.dart';

/// Verse of the day: one well-known, short ayah per calendar day,
/// chosen deterministically from the date (same verse all day, on every
/// device, with no network and no stored state).
///
/// The list holds REFERENCES only (surah, ayah). The Arabic text and the
/// translation are always read from the bundled data through
/// [QuranRepository.arabicText] (active Mushaf style) and
/// [TranslationRepository.textFor] (the user's chosen translation) —
/// no Quran text is typed here.
class VerseOfDay {
  VerseOfDay._();

  /// Curated, widely quoted verses of moderate length (Uthmani text
  /// under ~210 characters, so the Home card stays a comfortable size).
  /// Every reference is checked against the bundle by
  /// test/verse_of_day_test.dart.
  static const List<(int, int)> verses = [
    (2, 45),
    (2, 152),
    (2, 153),
    (2, 156),
    (2, 186),
    (2, 201),
    (3, 8),
    (3, 31),
    (3, 92),
    (3, 134),
    (3, 139),
    (3, 173),
    (3, 190),
    (3, 200),
    (4, 28),
    (6, 162),
    (7, 23),
    (7, 56),
    (7, 199),
    (8, 2),
    (8, 46),
    (9, 51),
    (9, 129),
    (10, 62),
    (11, 115),
    (12, 87),
    (13, 28),
    (14, 7),
    (14, 24),
    (15, 9),
    (16, 97),
    (16, 128),
    (17, 9),
    (17, 24),
    (17, 80),
    (18, 10),
    (20, 25),
    (20, 46),
    (20, 114),
    (21, 87),
    (23, 118),
    (25, 74),
    (28, 24),
    (29, 45),
    (29, 69),
    (30, 21),
    (33, 41),
    (35, 15),
    (39, 10),
    (39, 53),
    (40, 44),
    (40, 60),
    (42, 19),
    (47, 7),
    (49, 10),
    (49, 13),
    (50, 16),
    (51, 56),
    (55, 13),
    (64, 11),
    (65, 3),
    (67, 2),
    (87, 1),
    (93, 3),
    (93, 5),
    (94, 5),
    (94, 6),
    (96, 1),
    (112, 1),
  ];

  /// Stride through the list (coprime with its length, so every verse
  /// comes up once per cycle) so consecutive days do not walk the
  /// Quran in order.
  static const int _stride = 37;

  /// Local calendar day number for [date] (days since 1970-01-01 of the
  /// date's own Y/M/D — independent of the time and the time zone).
  static int dayNumber(DateTime date) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(1970)).inDays;

  /// The (surah, ayah) shown on [date].
  static (int, int) forDate(DateTime date) {
    final n = verses.length;
    final i = (dayNumber(date) * _stride) % n;
    return verses[i < 0 ? i + n : i];
  }

  /// Arabic of the verse in the active Mushaf style (from the bundle).
  static String arabic((int, int) ref) =>
      QuranRepository.instance.arabicText(ref.$1, ref.$2);

  /// Translation in the user's chosen translation, or null when the
  /// user chose none (or it is not available).
  static String? translation((int, int) ref, AppState state) =>
      TranslationRepository.instance.textFor(
        state.translationId,
        ref.$1,
        ref.$2,
      );

  /// "Al-Baqara 2:152".
  static String reference((int, int) ref) {
    final repo = QuranRepository.instance;
    final name = repo.loaded ? repo.surah(ref.$1).nameEnglish : '';
    return '$name ${ref.$1}:${ref.$2}'.trim();
  }
}
