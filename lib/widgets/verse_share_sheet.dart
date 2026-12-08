import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../data.dart';
import '../i18n.dart';
import '../share_card.dart';
import '../translation_data.dart';

/// Share one verse as an image card (the existing [ShareCard]) or as
/// plain text. Shared by the reader and the Home verse-of-the-day card.
/// Arabic comes from [QuranRepository.arabicText] (active Mushaf style),
/// the translation from the user's chosen translation (Pickthall when
/// none is chosen, so the shared text is never Arabic-only).
void showVerseShareSheet(BuildContext context, int surah, int ayah) {
  final repo = QuranRepository.instance;
  if (!repo.loaded) return;
  final s = repo.surah(surah);
  final ref = '${s.nameEnglish} $surah:$ayah';
  final arabic = repo.arabicText(surah, ayah);
  final shown = TranslationRepository.instance.textFor(
    appState.translationId,
    surah,
    ayah,
  );
  final english = s.ayahs[ayah - 1].english;
  final text = '$arabic\n\n"${shown ?? english}"\n— $ref';
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: Text(tr('share_as_image')),
            onTap: () {
              Navigator.of(ctx).pop();
              unawaited(
                ShareCard.share(
                  arabic: arabic,
                  body: shown ?? '',
                  reference: ref,
                  fallbackText: text,
                  bodyRtl: TranslationRepository.instance.isRtl(
                    appState.translationId,
                  ),
                  arabicFont: repo.arabicFontFamily,
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.text_fields_rounded),
            title: Text(tr('share_as_text')),
            onTap: () {
              Navigator.of(ctx).pop();
              unawaited(SharePlus.instance.share(ShareParams(text: text)));
            },
          ),
        ],
      ),
    ),
  );
}
