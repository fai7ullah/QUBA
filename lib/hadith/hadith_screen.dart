import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'hadith_repo.dart';

/// Translated Hadith from HadeethEnc: category-first browsing,
/// search, clean paging, and a detail view with Arabic text plus
/// the selected HadeethEnc translation unchanged.
class HadithScreen extends StatefulWidget {
  const HadithScreen({super.key});

  @override
  State<HadithScreen> createState() => _HadithScreenState();
}

class _HadithScreenState extends State<HadithScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  bool _loading = true;
  String _languageCode = 'en';
  List<HadithEncListItem>? _results;

  HadithEncRepository get _repo => HadithEncRepository.instance;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _repo.loadMeta();
    _languageCode = _repo.defaultLanguageForApp(appState.lang);
    await _repo.ensureLanguage(_languageCode);
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _changeLanguage(String? code) async {
    if (code == null || code == _languageCode) return;
    setState(() {
      _languageCode = code;
      _loading = true;
      _results = null;
      _searchController.clear();
    });
    await _repo.ensureLanguage(code);
    if (!mounted) return;
    setState(() => _loading = false);
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final q = value.trim();
      if (q.isEmpty) {
        if (mounted) setState(() => _results = null);
        return;
      }
      final results = await _repo.search(q, _languageCode);
      if (!mounted) return;
      setState(() => _results = results);
    });
  }

  void _openCategory(String categoryId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _HadithCategoryScreen(
          categoryId: categoryId,
          languageCode: _languageCode,
        ),
      ),
    );
  }

  void _openDetail(String id) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            _HadithDetailScreen(id: id, languageCode: _languageCode),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: ListView(
            primary: false,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
            children: [
              TitleRow(
                title: tr('hadith_title'),
                subtitle: tr('hadith_subtitle'),
              ),
              const SizedBox(height: 16),
              _languageCard(p),
              const SizedBox(height: 12),
              QubaSearchField(
                controller: _searchController,
                hint: tr('hadith_search_hint'),
                onChanged: _onSearchChanged,
              ),
              const SizedBox(height: 12),
              _creditCard(p),
              const SizedBox(height: 18),
              if (_loading)
                _loadingCard(p)
              else if (!_repo.metaLoaded)
                _messageCard(p, tr('hadith_unavailable'), '')
              else if (_results != null)
                _resultsSection(p)
              else
                _categoriesSection(p),
            ],
          ),
        ),
      ),
    );
  }

  Widget _languageCard(QubaPalette p) {
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Icon(Icons.language_rounded, color: p.emerald),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tr('hadith_language'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: p.ink,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: _repo.languages.any((l) => l.code == _languageCode)
                    ? _languageCode
                    : null,
                items: [
                  for (final l in _repo.languages)
                    DropdownMenuItem<String>(
                      value: l.code,
                      child: Text(
                        '${l.nativeName} (${l.code})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _loading ? null : _changeLanguage,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _creditCard(QubaPalette p) {
    return GlassCard(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Text(
        trf('hadith_credit', {'version': _repo.sourceVersion}),
        style: TextStyle(fontSize: 13, height: 1.45, color: p.muted),
      ),
    );
  }

  Widget _loadingCard(QubaPalette p) {
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tr('hadith_loading'),
              style: TextStyle(fontSize: 15, color: p.ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageCard(QubaPalette p, String title, String body) {
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          if (body.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(body, style: TextStyle(fontSize: 14, color: p.muted)),
          ],
        ],
      ),
    );
  }

  Widget _categoriesSection(QubaPalette p) {
    final roots = _repo.rootCategories;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(tr('hadith_categories')),
        const SizedBox(height: 10),
        for (final c in roots) ...[
          _categoryCard(p, c),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _categoryCard(QubaPalette p, HadithEncCategory category) {
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      onTap: () => _openCategory(category.id),
      child: Row(
        children: [
          GoldMedallionIcon(
            icon: _categoryIcon(category.id),
            size: 50,
            iconSize: 25,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _repo.categoryTitle(category.id, _languageCode),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  trf('hadith_count', {'n': category.count}),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.emerald,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, color: p.muted),
        ],
      ),
    );
  }

  IconData _categoryIcon(String categoryId) {
    final title = _repo.categoryTitle(categoryId, _languageCode).toLowerCase();
    if (title.contains('quran') || title.contains('qur')) {
      return Icons.menu_book_rounded;
    }
    if (title.contains('prayer') ||
        title.contains('worship') ||
        title.contains('jurisprudence')) {
      return Icons.mosque_rounded;
    }
    if (title.contains('creed') || title.contains('faith')) {
      return Icons.favorite_rounded;
    }
    if (title.contains('virtue') ||
        title.contains('manners') ||
        title.contains('ethic')) {
      return Icons.spa_rounded;
    }
    if (title.contains('seerah') || title.contains('history')) {
      return Icons.history_edu_rounded;
    }
    if (title.contains('dawah') || title.contains('call')) {
      return Icons.campaign_rounded;
    }
    return Icons.auto_stories_rounded;
  }

  Widget _resultsSection(QubaPalette p) {
    final results = _results ?? const <HadithEncListItem>[];
    if (results.isEmpty) {
      return _messageCard(
        p,
        tr('hadith_no_results'),
        tr('hadith_no_results_body'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(trf('hadith_results', {'n': results.length})),
        const SizedBox(height: 10),
        for (final item in results) ...[
          _HadithListCard(
            item: item,
            languageCode: _languageCode,
            onTap: () => _openDetail(item.id),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _HadithCategoryScreen extends StatefulWidget {
  const _HadithCategoryScreen({
    required this.categoryId,
    required this.languageCode,
  });

  final String categoryId;
  final String languageCode;

  @override
  State<_HadithCategoryScreen> createState() => _HadithCategoryScreenState();
}

class _HadithCategoryScreenState extends State<_HadithCategoryScreen> {
  int _page = 0;
  bool _loading = true;
  List<HadithEncListItem> _items = const [];

  HadithEncRepository get _repo => HadithEncRepository.instance;

  @override
  void initState() {
    super.initState();
    _loadPage();
  }

  Future<void> _loadPage() async {
    setState(() => _loading = true);
    final items = await _repo.categoryPage(
      widget.categoryId,
      _page,
      widget.languageCode,
    );
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  void _openCategory(String categoryId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _HadithCategoryScreen(
          categoryId: categoryId,
          languageCode: widget.languageCode,
        ),
      ),
    );
  }

  void _openDetail(String id) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            _HadithDetailScreen(id: id, languageCode: widget.languageCode),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final category = _repo.category(widget.categoryId);
    final children = _repo.childrenOf(widget.categoryId);
    final totalPages = _repo.pageCount(widget.categoryId);
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: ListView(
            primary: false,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
            children: [
              TitleRow(
                title: _repo.categoryTitle(
                  widget.categoryId,
                  widget.languageCode,
                ),
                subtitle: category == null
                    ? null
                    : trf('hadith_count', {'n': category.count}),
              ),
              if (children.isNotEmpty) ...[
                const SizedBox(height: 18),
                SectionLabel(tr('hadith_subcategories')),
                const SizedBox(height: 10),
                for (final child in children) ...[
                  GlassCard(
                    radius: 18,
                    padding: const EdgeInsets.all(14),
                    onTap: () => _openCategory(child.id),
                    child: Row(
                      children: [
                        const GoldMedallionIcon(
                          icon: Icons.auto_stories_rounded,
                          size: 42,
                          iconSize: 21,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _repo.categoryTitle(child.id, widget.languageCode),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: p.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          trf('hadith_count', {'n': child.count}),
                          style: TextStyle(fontSize: 13, color: p.muted),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right_rounded, color: p.muted),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
              const SizedBox(height: 18),
              SectionLabel(tr('hadith_title')),
              const SizedBox(height: 10),
              if (_loading)
                GlassCard(
                  radius: 20,
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(tr('hadith_loading'))),
                    ],
                  ),
                )
              else if (_items.isEmpty)
                GlassCard(
                  radius: 20,
                  padding: const EdgeInsets.all(18),
                  child: Text(tr('hadith_no_results')),
                )
              else ...[
                for (final item in _items) ...[
                  _HadithListCard(
                    item: item,
                    languageCode: widget.languageCode,
                    onTap: () => _openDetail(item.id),
                  ),
                  const SizedBox(height: 10),
                ],
                if (totalPages > 1) _pagingControls(p, totalPages),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _pagingControls(QubaPalette p, int totalPages) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _page <= 0
                  ? null
                  : () {
                      setState(() => _page--);
                      _loadPage();
                    },
              child: Text(
                tr('hadith_previous'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              trf('hadith_page', {'page': _page + 1, 'total': totalPages}),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: p.ink,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: _page >= totalPages - 1
                  ? null
                  : () {
                      setState(() => _page++);
                      _loadPage();
                    },
              child: Text(
                tr('hadith_next'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HadithListCard extends StatelessWidget {
  const _HadithListCard({
    required this.item,
    required this.languageCode,
    required this.onTap,
  });

  final HadithEncListItem item;
  final String languageCode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final repo = HadithEncRepository.instance;
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              height: 1.4,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          if (item.arabicTitle.isNotEmpty &&
              item.arabicTitle != item.title) ...[
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                item.arabicTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, height: 1.5, color: p.muted),
              ),
            ),
          ],
          if (!item.hasSelectedTranslation) ...[
            const SizedBox(height: 8),
            Text(
              trf('hadith_unavailable_lang', {
                'language': repo.languageName(languageCode),
              }),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.gold,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HadithDetailScreen extends StatefulWidget {
  const _HadithDetailScreen({required this.id, required this.languageCode});

  final String id;
  final String languageCode;

  @override
  State<_HadithDetailScreen> createState() => _HadithDetailScreenState();
}

class _HadithDetailScreenState extends State<_HadithDetailScreen> {
  HadithEncDetail? _detail;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final detail = await HadithEncRepository.instance.detail(
      widget.id,
      widget.languageCode,
    );
    if (!mounted) return;
    setState(() {
      _detail = detail;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final detail = _detail;
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: ListView(
            primary: false,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
            children: [
              TitleRow(
                title: tr('hadith_title'),
                subtitle: tr('hadith_subtitle'),
              ),
              const SizedBox(height: 16),
              if (_loading)
                GlassCard(
                  radius: 20,
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(tr('hadith_loading'))),
                    ],
                  ),
                )
              else if (detail == null)
                GlassCard(
                  radius: 20,
                  padding: const EdgeInsets.all(18),
                  child: Text(tr('hadith_unavailable')),
                )
              else
                ..._detailSections(p, detail),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _detailSections(QubaPalette p, HadithEncDetail detail) {
    final repo = HadithEncRepository.instance;
    final translation = detail.translation;
    final fallback = detail.fallbackTranslation;
    final shownTranslation = translation ?? fallback;
    final shownLanguage = translation != null ? widget.languageCode : 'en';
    final explanation = shownTranslation?.explanation.isNotEmpty == true
        ? shownTranslation!.explanation
        : detail.arabic.explanation;
    final hints = shownTranslation?.hints.isNotEmpty == true
        ? shownTranslation!.hints
        : detail.arabic.hints;
    return [
      _textCard(
        p,
        tr('hadith_arabic_text'),
        detail.arabic.hadeeth,
        rtl: true,
        arabic: true,
      ),
      if (detail.arabic.intro.isNotEmpty) ...[
        const SizedBox(height: 12),
        _textCard(p, tr('hadith_intro'), detail.arabic.intro, rtl: true),
      ],
      const SizedBox(height: 12),
      if (translation != null)
        _textCard(
          p,
          '${tr('hadith_translation')} — ${repo.languageName(widget.languageCode)}',
          translation.hadeeth,
          rtl: _isRtl(widget.languageCode),
        )
      else ...[
        GlassCard(
          radius: 20,
          padding: const EdgeInsets.all(16),
          child: Text(
            trf('hadith_unavailable_lang', {
              'language': repo.languageName(widget.languageCode),
            }),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
        ),
        if (fallback != null) ...[
          const SizedBox(height: 12),
          _textCard(
            p,
            '${tr('hadith_translation')} — ${repo.languageName('en')}',
            fallback.hadeeth,
            rtl: false,
          ),
        ],
      ],
      const SizedBox(height: 12),
      _sourceCard(p, detail, shownTranslation),
      if (explanation.isNotEmpty) ...[
        const SizedBox(height: 12),
        _textCard(
          p,
          tr('hadith_explanation'),
          explanation,
          rtl: shownTranslation == null || _isRtl(shownLanguage),
        ),
      ],
      if (hints.isNotEmpty) ...[
        const SizedBox(height: 12),
        _hintsCard(
          p,
          hints,
          rtl: shownTranslation == null || _isRtl(shownLanguage),
        ),
      ],
      if (detail.arabic.wordsMeanings.isNotEmpty) ...[
        const SizedBox(height: 12),
        _wordsCard(p, detail.arabic.wordsMeanings),
      ],
      const SizedBox(height: 12),
      GlassCard(
        radius: 18,
        padding: const EdgeInsets.all(14),
        child: Text(
          trf('hadith_credit', {'version': repo.sourceVersion}),
          style: TextStyle(fontSize: 13, height: 1.45, color: p.muted),
        ),
      ),
    ];
  }

  Widget _textCard(
    QubaPalette p,
    String label,
    String text, {
    required bool rtl,
    bool arabic = false,
  }) {
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(label),
          const SizedBox(height: 10),
          Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: Text(
              text,
              style: TextStyle(
                fontSize: arabic ? 23 : 16.5,
                height: arabic ? 1.9 : 1.6,
                color: p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sourceCard(
    QubaPalette p,
    HadithEncDetail detail,
    HadithEncText? shownTranslation,
  ) {
    final attribution = shownTranslation?.attribution.isNotEmpty == true
        ? shownTranslation!.attribution
        : detail.arabic.attribution;
    final grade = shownTranslation?.grade.isNotEmpty == true
        ? shownTranslation!.grade
        : detail.arabic.grade;
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (attribution.isNotEmpty)
            _labelValue(p, tr('hadith_source'), attribution),
          if (grade.isNotEmpty) ...[
            if (attribution.isNotEmpty) const SizedBox(height: 10),
            _labelValue(p, tr('hadith_grade'), grade),
          ],
          if (detail.arabic.reference.isNotEmpty) ...[
            const SizedBox(height: 10),
            _labelValue(
              p,
              tr('hadith_reference'),
              detail.arabic.reference,
              rtl: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _labelValue(
    QubaPalette p,
    String label,
    String value, {
    bool rtl = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(label),
        const SizedBox(height: 6),
        Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: Text(
            value,
            style: TextStyle(fontSize: 15.5, height: 1.55, color: p.ink),
          ),
        ),
      ],
    );
  }

  Widget _hintsCard(QubaPalette p, List<String> hints, {required bool rtl}) {
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(tr('hadith_benefits')),
          const SizedBox(height: 10),
          for (final hint in hints) ...[
            Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: Text(
                '• $hint',
                style: TextStyle(fontSize: 15.5, height: 1.55, color: p.ink),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _wordsCard(QubaPalette p, List<HadithWordMeaning> words) {
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(tr('hadith_words')),
          const SizedBox(height: 10),
          for (final w in words) ...[
            Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                w.meaning.isEmpty ? w.word : '${w.word} — ${w.meaning}',
                style: TextStyle(fontSize: 15.5, height: 1.55, color: p.ink),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  bool _isRtl(String code) =>
      const {'ar', 'ur', 'fa', 'ps', 'prs', 'ug'}.contains(code);
}
