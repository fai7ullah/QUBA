import 'dart:convert';
import 'dart:io' show GZipCodec;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;

import '../data.dart';

/// One HadeethEnc language option.
class HadithEncLanguage {
  const HadithEncLanguage({required this.code, required this.nativeName});

  final String code;
  final String nativeName;
}

/// One HadeethEnc category. [parentId] is null for root categories.
class HadithEncCategory {
  const HadithEncCategory({
    required this.id,
    required this.parentId,
    required this.count,
  });

  final String id;
  final String? parentId;
  final int count;
}

/// One word meaning from HadeethEnc's Arabic detail data.
class HadithWordMeaning {
  const HadithWordMeaning({required this.word, required this.meaning});

  final String word;
  final String meaning;
}

/// HadeethEnc text for one hadith in one language. The strings are
/// bundled unchanged from HadeethEnc.
class HadithEncText {
  const HadithEncText({
    required this.title,
    required this.hadeeth,
    required this.intro,
    required this.attribution,
    required this.grade,
    required this.explanation,
    required this.hints,
    required this.reference,
    required this.wordsMeanings,
    required this.categories,
    required this.translations,
  });

  final String title;
  final String hadeeth;
  final String intro;
  final String attribution;
  final String grade;
  final String explanation;
  final List<String> hints;
  final String reference;
  final List<HadithWordMeaning> wordsMeanings;
  final List<String> categories;
  final List<String> translations;
}

/// One row in a category page or search result.
class HadithEncListItem {
  const HadithEncListItem({
    required this.id,
    required this.title,
    required this.arabicTitle,
    required this.translations,
    required this.hasSelectedTranslation,
  });

  final String id;
  final String title;
  final String arabicTitle;
  final List<String> translations;
  final bool hasSelectedTranslation;
}

/// Full detail for one hadith: Arabic always, plus the selected
/// translation when HadeethEnc has it. [fallbackTranslation] is the
/// English text shown only when the selected language is missing.
class HadithEncDetail {
  const HadithEncDetail({
    required this.id,
    required this.arabic,
    required this.requestedLanguage,
    required this.translation,
    required this.fallbackTranslation,
  });

  final String id;
  final HadithEncText arabic;
  final String requestedLanguage;
  final HadithEncText? translation;
  final HadithEncText? fallbackTranslation;

  bool get translationAvailable => translation != null;
}

/// Offline HadeethEnc repository.
///
/// Assets:
/// - `assets/hadeethenc/meta.json` — languages, categories, counts,
///   category-to-hadith mapping, source/version metadata.
/// - `assets/hadeethenc/lang/<code>.json.gz` — one compressed file
///   per HadeethEnc language with category titles and hadith texts.
///
/// Loading never throws: a missing or invalid asset leaves the
/// Hadith section unavailable instead of breaking the app.
class HadithEncRepository {
  HadithEncRepository._();
  static final HadithEncRepository instance = HadithEncRepository._();

  static const int pageSize = 20;

  bool _metaLoaded = false;
  bool _metaAttempted = false;
  Future<void>? _metaInFlight;

  String sourceVersion = '';
  int hadithCount = 0;
  int categoryCount = 0;
  int translationRecordCount = 0;

  final List<HadithEncLanguage> _languages = [];
  final Map<String, HadithEncCategory> _categories = {};
  final Map<String, List<String>> _categoryHadiths = {};
  final Map<String, String> _fallbackCategoryTitles = {};
  final Map<String, Map<String, String>> _categoryTitles = {};
  final Map<String, Map<String, HadithEncText>> _texts = {};
  final Set<String> _languageAttempted = {};
  final Map<String, Future<void>> _languageInFlight = {};

  bool get metaLoaded => _metaLoaded;
  List<HadithEncLanguage> get languages => List.unmodifiable(_languages);

  List<HadithEncCategory> get rootCategories => [
    for (final c in _categories.values)
      if (c.parentId == null) c,
  ];

  List<HadithEncCategory> childrenOf(String categoryId) => [
    for (final c in _categories.values)
      if (c.parentId == categoryId) c,
  ];

  HadithEncCategory? category(String id) => _categories[id];

  List<String> hadithIdsForCategory(String categoryId) =>
      _categoryHadiths[categoryId] ?? const [];

  int pageCount(String categoryId, {int size = pageSize}) {
    final total = hadithIdsForCategory(categoryId).length;
    if (total == 0) return 0;
    return (total + size - 1) ~/ size;
  }

  String categoryTitle(String categoryId, String languageCode) {
    return _categoryTitles[languageCode]?[categoryId] ??
        _fallbackCategoryTitles[categoryId] ??
        _categoryTitles['ar']?[categoryId] ??
        categoryId;
  }

  String languageName(String code) {
    for (final l in _languages) {
      if (l.code == code) return l.nativeName;
    }
    return code;
  }

  String defaultLanguageForApp(String appLanguage) =>
      resolveLanguage(appLanguage, _languages.map((l) => l.code));

  static String resolveLanguage(String appLanguage, Iterable<String> codes) {
    final available = codes.toSet();
    if (available.contains(appLanguage)) return appLanguage;
    return 'en';
  }

  static List<String> pageSlice(
    List<String> ids,
    int page, {
    int size = pageSize,
  }) {
    if (ids.isEmpty || size <= 0) return const [];
    final safePage = page < 0 ? 0 : page;
    final start = safePage * size;
    if (start >= ids.length) return const [];
    final end = start + size > ids.length ? ids.length : start + size;
    return ids.sublist(start, end);
  }

  Future<void> loadMeta() {
    if (_metaLoaded || _metaAttempted) return Future.value();
    final inFlight = _metaInFlight;
    if (inFlight != null) return inFlight;
    final future = _loadMeta();
    _metaInFlight = future;
    return future;
  }

  Future<void> _loadMeta() async {
    _metaAttempted = true;
    try {
      final raw = await rootBundle.loadString('assets/hadeethenc/meta.json');
      _parseMeta(jsonDecode(raw) as Map<String, dynamic>);
      _metaLoaded = true;
    } catch (_) {
      _metaLoaded = false;
    } finally {
      _metaInFlight = null;
    }
  }

  Future<void> ensureLanguage(String code) async {
    await loadMeta();
    await _loadLanguage('ar');
    if (code != 'ar') await _loadLanguage(code);
    if (code != 'en') await _loadLanguage('en');
  }

  Future<void> _loadLanguage(String code) {
    if (_texts.containsKey(code) || _languageAttempted.contains(code)) {
      return Future.value();
    }
    final inFlight = _languageInFlight[code];
    if (inFlight != null) return inFlight;
    final future = _loadLanguageFile(code);
    _languageInFlight[code] = future;
    return future;
  }

  Future<void> _loadLanguageFile(String code) async {
    _languageAttempted.add(code);
    try {
      final data = await rootBundle.load(
        'assets/hadeethenc/lang/$code.json.gz',
      );
      final bytes = GZipCodec().decode(data.buffer.asUint8List());
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      _parseLanguage(code, json);
    } catch (_) {
      // Leave the language unavailable; the UI shows a clean state.
    } finally {
      _languageInFlight.remove(code);
    }
  }

  Future<List<HadithEncListItem>> categoryPage(
    String categoryId,
    int page,
    String languageCode,
  ) async {
    await ensureLanguage(languageCode);
    final ids = pageSlice(hadithIdsForCategory(categoryId), page);
    return [for (final id in ids) _listItem(id, languageCode)];
  }

  Future<List<HadithEncListItem>> search(
    String query,
    String languageCode, {
    int limit = 100,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    await ensureLanguage(languageCode);
    final arabicQuery = QuranRepository.normalizeArabic(q);
    final lowerQuery = q.toLowerCase();
    final hits = <HadithEncListItem>[];
    final arabic = _texts['ar'] ?? const <String, HadithEncText>{};
    final selected = _texts[languageCode] ?? const <String, HadithEncText>{};
    for (final entry in arabic.entries) {
      final id = entry.key;
      final ar = entry.value;
      final tr = selected[id];
      final matchesArabic =
          arabicQuery.isNotEmpty &&
          (QuranRepository.normalizeArabic(ar.title).contains(arabicQuery) ||
              QuranRepository.normalizeArabic(ar.hadeeth)
                  .contains(arabicQuery));
      final matchesSelected =
          tr != null &&
          (tr.title.toLowerCase().contains(lowerQuery) ||
              tr.hadeeth.toLowerCase().contains(lowerQuery) ||
              tr.explanation.toLowerCase().contains(lowerQuery));
      if (matchesArabic || matchesSelected) {
        hits.add(_listItem(id, languageCode));
        if (hits.length >= limit) break;
      }
    }
    return hits;
  }

  Future<HadithEncDetail?> detail(String id, String languageCode) async {
    await ensureLanguage(languageCode);
    final arabic = _texts['ar']?[id];
    if (arabic == null) return null;
    final translation = languageCode == 'ar'
        ? arabic
        : _texts[languageCode]?[id];
    final english = _texts['en'];
    final fallback =
        translation == null && languageCode != 'en' && english != null
        ? english[id]
        : null;
    return HadithEncDetail(
      id: id,
      arabic: arabic,
      requestedLanguage: languageCode,
      translation: translation,
      fallbackTranslation: fallback,
    );
  }

  HadithEncListItem _listItem(String id, String languageCode) {
    final arabic = _texts['ar']?[id];
    final selected = languageCode == 'ar' ? arabic : _texts[languageCode]?[id];
    final english = _texts['en']?[id];
    final title = selected?.title.isNotEmpty == true
        ? selected!.title
        : (english?.title.isNotEmpty == true
              ? english!.title
              : (arabic?.title ?? id));
    return HadithEncListItem(
      id: id,
      title: title,
      arabicTitle: arabic?.title ?? '',
      translations: arabic?.translations ?? const [],
      hasSelectedTranslation: selected != null,
    );
  }

  void _parseMeta(Map<String, dynamic> json) {
    sourceVersion = (json['version'] as String?) ?? '';
    hadithCount = (json['hadith_count'] as num?)?.toInt() ?? 0;
    categoryCount = (json['category_count'] as num?)?.toInt() ?? 0;
    translationRecordCount =
        (json['translation_records'] as num?)?.toInt() ?? 0;
    _languages
      ..clear()
      ..addAll([
        for (final raw in (json['languages'] as List<dynamic>? ?? const []))
          HadithEncLanguage(
            code: ((raw as Map<String, dynamic>)['code'] as String?) ?? '',
            nativeName: (raw['native'] as String?) ?? '',
          ),
      ]);
    _categories.clear();
    for (final raw in (json['categories'] as List<dynamic>? ?? const [])) {
      final m = raw as Map<String, dynamic>;
      final id = (m['id'] as String?) ?? '';
      if (id.isEmpty) continue;
      _categories[id] = HadithEncCategory(
        id: id,
        parentId: m['parent_id'] as String?,
        count: (m['count'] as num?)?.toInt() ?? 0,
      );
    }
    _categoryHadiths.clear();
    final mapping =
        (json['category_hadiths'] as Map<String, dynamic>?) ?? const {};
    for (final e in mapping.entries) {
      _categoryHadiths[e.key] = [
        for (final id in (e.value as List<dynamic>? ?? const [])) '$id',
      ];
    }
    _fallbackCategoryTitles.clear();
    final fallback =
        (json['fallback_category_titles'] as Map<String, dynamic>?) ?? const {};
    for (final e in fallback.entries) {
      _fallbackCategoryTitles[e.key] = '${e.value}';
    }
  }

  void _parseLanguage(String code, Map<String, dynamic> json) {
    final titles = <String, String>{};
    final rawTitles =
        (json['category_titles'] as Map<String, dynamic>?) ?? const {};
    for (final e in rawTitles.entries) {
      titles[e.key] = '${e.value}';
    }
    _categoryTitles[code] = titles;
    final texts = <String, HadithEncText>{};
    final rawHadiths = (json['hadiths'] as Map<String, dynamic>?) ?? const {};
    for (final e in rawHadiths.entries) {
      texts[e.key] = _parseText(e.value as Map<String, dynamic>);
    }
    _texts[code] = texts;
  }

  HadithEncText _parseText(Map<String, dynamic> m) {
    String s(String key) => (m[key] as String?) ?? '';
    List<String> strings(String key) => [
      for (final v in (m[key] as List<dynamic>? ?? const [])) '$v',
    ];
    final words = <HadithWordMeaning>[];
    for (final raw in (m['words_meanings'] as List<dynamic>? ?? const [])) {
      if (raw is Map<String, dynamic>) {
        final values = raw.values.map((v) => '$v').toList();
        words.add(
          HadithWordMeaning(
            word:
                (raw['word'] as String?) ??
                (values.isNotEmpty ? values.first : ''),
            meaning:
                (raw['meaning'] as String?) ??
                (values.length > 1 ? values[1] : ''),
          ),
        );
      } else {
        words.add(HadithWordMeaning(word: '$raw', meaning: ''));
      }
    }
    return HadithEncText(
      title: s('title'),
      hadeeth: s('hadeeth'),
      intro: s('intro'),
      attribution: s('attribution'),
      grade: s('grade'),
      explanation: s('explanation'),
      hints: strings('hints'),
      reference: s('reference'),
      wordsMeanings: words,
      categories: strings('categories'),
      translations: strings('translations'),
    );
  }

  @visibleForTesting
  void loadForTest(
    Map<String, dynamic> meta,
    Map<String, Map<String, dynamic>> languagePayloads,
  ) {
    _metaLoaded = true;
    _metaAttempted = true;
    _parseMeta(meta);
    _texts.clear();
    _categoryTitles.clear();
    _languageAttempted.clear();
    for (final e in languagePayloads.entries) {
      _languageAttempted.add(e.key);
      _parseLanguage(e.key, e.value);
    }
  }
}
