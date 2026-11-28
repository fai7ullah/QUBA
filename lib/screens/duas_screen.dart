import 'package:flutter/material.dart';

import '../content.dart';
import '../i18n.dart';
import '../share_card.dart';
import '../theme.dart';
import '../widgets.dart';

/// Duas library (Umar's reference, 2026-11-28): a category list —
/// top bar titled "Duas" with a back arrow; each row shows a line
/// icon, the category name, and a chevron. Tapping a category opens
/// that category's duas (tap a card to expand it and read the
/// transliteration, English meaning and source). Quran-sourced duas
/// load their Arabic from the verified bundled Quran text.
class DuasScreen extends StatelessWidget {
  const DuasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DuasTopBar(title: tr('duas')),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.only(bottom: 28),
                  itemCount: duaDisplayCategories.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    indent: 68,
                    color: p.dark
                        ? Colors.white.withValues(alpha: 0.10)
                        : Colors.black.withValues(alpha: 0.07),
                  ),
                  itemBuilder: (context, i) {
                    final category = duaDisplayCategories[i];
                    return InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              _DuaCategoryScreen(category: category),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 15,
                        ),
                        child: Row(
                          children: [
                            Icon(category.icon, size: 27, color: p.ink),
                            const SizedBox(width: 20),
                            Expanded(
                              child: Text(
                                tr(category.name),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 17.5,
                                  fontWeight: FontWeight.w600,
                                  color: p.ink,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 22,
                              color: p.muted,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Emerald top bar with back arrow and centered title, as in the
/// reference.
class _DuasTopBar extends StatelessWidget {
  const _DuasTopBar({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0E7A46), Color(0xFF075B43)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SizedBox(
        height: 56,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 20,
                  color: Colors.white,
                ),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 56),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One display category: reference-style name + line icon, and the
/// duas that belong to it (mapped from the library's own categories
/// and titles — dua texts themselves are untouched).
class DuaDisplayCategory {
  const DuaDisplayCategory(this.name, this.icon, this.duas);
  final String name;
  final IconData icon;
  final List<Dua> duas;
}

List<Dua> _byCategory(String category) =>
    duas.where((d) => d.category == category).toList();

List<Dua> _byTitles(List<String> titles) =>
    duas.where((d) => titles.contains(d.title)).toList();

/// The category list, alphabetical, in the reference's style. Every
/// one of the 58 duas appears in exactly one category.
final List<DuaDisplayCategory> duaDisplayCategories = [
  DuaDisplayCategory(
    'After Prayers',
    Icons.self_improvement,
    _byCategory('After prayer (adhkar)'),
  ),
  DuaDisplayCategory(
    'Children',
    Icons.child_care,
    _byCategory('For children'),
  ),
  DuaDisplayCategory(
    'Daily Dhikr',
    Icons.wb_twilight,
    _byCategory('Morning & Evening'),
  ),
  DuaDisplayCategory(
    'Deceased',
    Icons.dark_mode_outlined,
    _byCategory('For the deceased'),
  ),
  DuaDisplayCategory(
    'Faith',
    Icons.menu_book_outlined,
    _byTitles([
      'Make my heart firm',
      'Help me to remember You',
      'Our Lord, give us good in this world',
      'There is no might nor power except with Allah',
    ]),
  ),
  DuaDisplayCategory('Family', Icons.people_outline, _byCategory('Family')),
  DuaDisplayCategory('Food', Icons.restaurant_outlined, _byCategory('Eating')),
  DuaDisplayCategory(
    'Forgiveness',
    Icons.favorite_outline,
    _byCategory('Forgiveness'),
  ),
  DuaDisplayCategory(
    'Gratitude',
    Icons.handshake_outlined,
    _byCategory('Gratitude & thanks'),
  ),
  DuaDisplayCategory(
    'Hardship',
    Icons.cloud_outlined,
    _byCategory('In difficulty & distress'),
  ),
  DuaDisplayCategory('Home', Icons.home_outlined, _byCategory('Home')),
  DuaDisplayCategory('Knowledge', Icons.school_outlined, [
    ..._byCategory('Before studying/work'),
    ..._byTitles([
      'I ask You for beneficial knowledge',
      'My Lord, increase me in knowledge',
    ]),
  ]),
  DuaDisplayCategory(
    'Marketplace',
    Icons.storefront_outlined,
    _byCategory('Entering the marketplace'),
  ),
  DuaDisplayCategory(
    'Mosque',
    Icons.mosque_outlined,
    _byCategory('Entering/leaving the mosque'),
  ),
  DuaDisplayCategory(
    'Protection',
    Icons.shield_outlined,
    _byCategory('Protection'),
  ),
  DuaDisplayCategory('Rain', Icons.water_drop_outlined, _byCategory('Rain')),
  DuaDisplayCategory(
    'Sickness',
    Icons.medical_services_outlined,
    _byCategory('Sickness & healing'),
  ),
  DuaDisplayCategory('Sleep', Icons.bedtime_outlined, _byCategory('Sleep')),
  DuaDisplayCategory('Travel', Icons.flight_outlined, _byCategory('Travel')),
];

/// The duas of one category, with the same expandable reading cards
/// as before.
class _DuaCategoryScreen extends StatefulWidget {
  const _DuaCategoryScreen({required this.category});
  final DuaDisplayCategory category;

  @override
  State<_DuaCategoryScreen> createState() => _DuaCategoryScreenState();
}

class _DuaCategoryScreenState extends State<_DuaCategoryScreen> {
  Dua? _expanded;

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    final list = widget.category.duas;
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DuasTopBar(title: tr(widget.category.name)),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final dua = list[i];
                    final expanded = _expanded == dua;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _duaCard(p, dua, expanded),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _duaCard(QubaPalette p, Dua dua, bool expanded) {
    return GlassCard(
      onTap: () => setState(() => _expanded = expanded ? null : dua),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(dua.title),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                expanded
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                color: p.muted,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tr(dua.category),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: p.emerald,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            duaArabic(dua),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: 'AmiriQuran',
              fontSize: 24,
              height: 1.9,
              color: p.ink,
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: 14),
            GoldDivider(),
            const SizedBox(height: 14),
            Text(
              dua.transliteration,
              style: TextStyle(
                fontSize: 14.5,
                fontStyle: FontStyle.italic,
                color: p.ink,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              dua.english,
              style: TextStyle(fontSize: 14.5, color: p.muted, height: 1.55),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.book_rounded, size: 16, color: p.gold),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    dua.source,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.gold,
                    ),
                  ),
                ),
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => ShareCard.share(
                  arabic: duaArabic(dua),
                  body: dua.english,
                  reference: dua.source,
                  fallbackText:
                      '${duaArabic(dua)}\n\n${dua.english}\n— ${dua.source}',
                ),
                icon: const Icon(Icons.ios_share_rounded, size: 18),
                label: Text(tr('share_as_image')),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              dua.source,
              style: TextStyle(fontSize: 12.5, color: p.muted),
            ),
          ],
        ],
      ),
    );
  }
}
