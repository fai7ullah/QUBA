import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:quba/hadith/hadith_repo.dart';

/// HadeethEnc Hadith data + repository checks.
///
/// The file-integrity tests read the bundled HadeethEnc assets from
/// disk. The repository tests then use a tiny hand-built data set so
/// paging and language fallback are checked without depending on a
/// particular hadith id.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic> readJson(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

  Map<String, dynamic> readGzipJson(String path) {
    final bytes = GZipCodec().decode(File(path).readAsBytesSync());
    return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  }

  group('HadeethEnc data files (dart:io)', () {
    test('six-book Hadith assets are no longer shipped', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('assets/hadeethenc/meta.json'), true);
      expect(pubspec.contains('assets/hadeethenc/lang/'), true);
      for (final id in [
        'bukhari',
        'muslim',
        'abudawud',
        'tirmidhi',
        'nasai',
        'ibnmajah',
      ]) {
        expect(pubspec.contains('assets/hadith/$id.json'), false, reason: id);
        expect(File('assets/hadith/$id.json').existsSync(), false, reason: id);
      }
    });

    test('meta counts agree with the bundled language files', () {
      final meta = readJson('assets/hadeethenc/meta.json');
      final languages = meta['languages'] as List<dynamic>;
      final categories = meta['categories'] as List<dynamic>;
      final mapping = meta['category_hadiths'] as Map<String, dynamic>;
      expect(languages.length, 72);
      expect(categories.length, meta['category_count']);
      expect(categories.length, 493);
      final unique = <String>{};
      for (final ids in mapping.values) {
        unique.addAll((ids as List<dynamic>).map((e) => '$e'));
      }
      expect(unique.length, meta['hadith_count']);
      for (final raw in languages) {
        final code = (raw as Map<String, dynamic>)['code'] as String;
        expect(
          File('assets/hadeethenc/lang/$code.json.gz').existsSync(),
          true,
          reason: code,
        );
      }
      final arabic = readGzipJson('assets/hadeethenc/lang/ar.json.gz');
      final arabicHadiths = arabic['hadiths'] as Map<String, dynamic>;
      expect(arabicHadiths.length, meta['hadith_count']);
      for (final e in arabicHadiths.entries) {
        final h = e.value as Map<String, dynamic>;
        expect((h['title'] as String).isNotEmpty, true, reason: e.key);
        expect((h['hadeeth'] as String).isNotEmpty, true, reason: e.key);
      }
      final english = readGzipJson('assets/hadeethenc/lang/en.json.gz');
      final englishHadiths = english['hadiths'] as Map<String, dynamic>;
      expect(englishHadiths.isNotEmpty, true);
      expect(englishHadiths.length, lessThanOrEqualTo(arabicHadiths.length));
    });
  });

  group('HadithEncRepository (rootBundle, real assets)', () {
    test('loads meta and one real detail', () async {
      final repo = HadithEncRepository.instance;
      await repo.loadMeta();
      expect(repo.metaLoaded, true);
      expect(repo.languages.length, 72);
      expect(repo.rootCategories.length, 7);
      final firstId = repo.hadithIdsForCategory('1').first;
      final detail = await repo.detail(firstId, 'en');
      expect(detail, isNotNull);
      expect(detail!.arabic.hadeeth.isNotEmpty, true);
      expect(detail.translationAvailable, true);
    });
  });

  group('HadithEncRepository logic (loadForTest)', () {
    setUp(() {
      HadithEncRepository.instance.loadForTest(
        {
          'version': 'API v1 retrieved 2026-12-06',
          'hadith_count': 25,
          'category_count': 2,
          'translation_records': 26,
          'languages': [
            {'code': 'ar', 'native': 'العربية'},
            {'code': 'en', 'native': 'English'},
            {'code': 'ur', 'native': 'اردو'},
            {'code': 'ps', 'native': 'پښتو'},
          ],
          'categories': [
            {'id': '1', 'parent_id': null, 'count': 25},
            {'id': '2', 'parent_id': '1', 'count': 1},
          ],
          'category_hadiths': {
            '1': [for (var i = 1; i <= 25; i++) '$i'],
            '2': ['1'],
          },
          'fallback_category_titles': {'1': 'Faith', '2': 'Intentions'},
        },
        {
          'ar': {
            'category_titles': {'1': 'الإيمان', '2': 'النية'},
            'hadiths': {
              for (var i = 1; i <= 25; i++)
                '$i': {
                  'title': 'إِنَّمَا الْأَعْمَالُ بِالنِّيَّاتِ $i',
                  'hadeeth': 'إِنَّمَا الْأَعْمَالُ بِالنِّيَّاتِ $i',
                  'intro': '',
                  'attribution': 'متفق عليه',
                  'grade': 'صحيح',
                  'explanation': 'شرح',
                  'hints': ['فائدة'],
                  'reference': 'مرجع',
                  'words_meanings': [
                    {'word': 'النية', 'meaning': 'القصد'},
                  ],
                  'categories': ['1'],
                  'translations': ['ar', 'en'],
                },
            },
          },
          'en': {
            'category_titles': {'1': 'Faith', '2': 'Intentions'},
            'hadiths': {
              for (var i = 1; i <= 25; i++)
                '$i': {
                  'title': 'Actions are but by intentions $i',
                  'hadeeth': 'Actions are but by intentions. $i',
                  'intro': '',
                  'attribution': 'Agreed upon',
                  'grade': 'Sahih',
                  'explanation': 'Explanation',
                  'hints': ['Benefit'],
                  'reference': '',
                  'words_meanings': [],
                  'categories': ['1'],
                  'translations': ['ar', 'en'],
                },
            },
          },
          'ur': {
            'category_titles': {'1': 'ایمان', '2': 'نیت'},
            'hadiths': {
              '1': {
                'title': 'اعمال کا دارومدار نیتوں پر ہے',
                'hadeeth': 'اعمال کا دارومدار نیتوں پر ہے۔',
                'intro': '',
                'attribution': 'متفق علیہ',
                'grade': 'صحیح',
                'explanation': 'شرح',
                'hints': ['فائدہ'],
                'reference': '',
                'words_meanings': [],
                'categories': ['1'],
                'translations': ['ar', 'en', 'ur'],
              },
            },
          },
        },
      );
    });

    test('category paging returns clean pages', () async {
      final repo = HadithEncRepository.instance;
      expect(repo.pageCount('1'), 2);
      final page0 = await repo.categoryPage('1', 0, 'en');
      final page1 = await repo.categoryPage('1', 1, 'en');
      expect(page0.length, HadithEncRepository.pageSize);
      expect(page1.length, 5);
      expect(page1.first.id, '21');
      expect(HadithEncRepository.pageSlice(['1', '2'], 5), isEmpty);
    });

    test('language fallback never invents a translation', () async {
      final repo = HadithEncRepository.instance;
      expect(
        HadithEncRepository.resolveLanguage('ps', ['ar', 'en', 'ps']),
        'ps',
      );
      expect(HadithEncRepository.resolveLanguage('xx', ['ar', 'en']), 'en');
      final available = await repo.detail('1', 'ur');
      expect(available!.translationAvailable, true);
      final missing = await repo.detail('2', 'ur');
      expect(missing!.translationAvailable, false);
      expect(missing.translation, isNull);
      expect(missing.fallbackTranslation, isNotNull);
      expect(missing.arabic.hadeeth.isNotEmpty, true);
    });

    test('search matches Arabic without diacritics and English text', () async {
      final repo = HadithEncRepository.instance;
      expect((await repo.search('الاعمال', 'en')).isNotEmpty, true);
      expect((await repo.search('intentions', 'en')).isNotEmpty, true);
      expect(await repo.search('zzzqqqxxyy', 'en'), isEmpty);
      expect(await repo.search('', 'en'), isEmpty);
    });
  });
}
