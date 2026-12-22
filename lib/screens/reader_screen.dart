import 'dart:async';

import 'package:flutter/material.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../audio.dart';
import '../data.dart';
import '../i18n.dart';
import '../juz_data.dart';
import '../offline_guard.dart';
import '../mushaf_data.dart';
import '../quba_ornaments.dart';
import '../reading_tracker.dart';
import '../tafsir/tafsir_screen.dart';
import '../theme.dart';
import '../translation_data.dart';
import '../feel.dart';
import '../widgets.dart';
import '../testmode/test_mode.dart';
import '../widgets/note_editor.dart';
import '../widgets/verse_card.dart';
import 'mushaf_screen.dart';
import 'search_screen.dart';
import 'test_mode_screen.dart';

/// Quran reader, redesigned to the reference layout: back / download /
/// search / settings icons, a surah picker pill + "Juz: N" pill, and one
/// card per verse — Arabic with a circled verse number, share + bookmark
/// + green play/pause buttons, English translation below in a plain
/// card. The playing verse is highlighted yellow and the app-wide
/// bottom player (lib/widgets/global_player.dart) stays visible
/// while audio plays.
///
/// Audio is per-verse streaming with auto-advance through the surah, in
/// any of eighteen reciters; a surah downloaded once plays offline (whole
/// file for Alafasy, verse by verse for the others, including Yasser
/// Al-Dosari via EveryAyah).
/// No teacher-feedback banner (QUBA has no teacher service).
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.surahNumber,
    this.initialAyah = 1,
  });
  final int surahNumber;
  final int initialAyah;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final ItemScrollController _scrollController = ItemScrollController();
  final ItemPositionsListener _positionsListener =
      ItemPositionsListener.create();
  final Listenable _audioListenable = Listenable.merge([
    AudioService.instance.currentSurah,
    AudioService.instance.currentAyah,
    AudioService.instance.currentName,
    AudioService.instance.currentReciter,
  ]);

  late int _surahNumber;
  late int _visibleJuz;

  /// Daily-goal counting: verses that stay on screen long enough.
  final DwellTracker _dwell = DwellTracker(ReadingTracker.readerDwell);
  Timer? _dwellTimer;

  /// Debounced last-read save. Scroll positions fire continuously;
  /// calling appState.setLastRead for every verse crossed notified
  /// the whole app (root MaterialApp + all five tabs rebuilt) and
  /// rewrote every preference mid-scroll. The position is now saved
  /// once scrolling settles, and flushed on the way out.
  Timer? _lastReadTimer;
  (int, int)? _pendingLastRead;

  void _noteLastRead(int surah, int ayah) {
    if (_pendingLastRead == (surah, ayah)) return;
    _pendingLastRead = (surah, ayah);
    _lastReadTimer?.cancel();
    _lastReadTimer = Timer(const Duration(milliseconds: 600), _flushLastRead);
  }

  void _flushLastRead() {
    final pending = _pendingLastRead;
    _pendingLastRead = null;
    if (pending != null) appState.setLastRead(pending.$1, pending.$2);
  }

  /// First fully-visible verse, for "start Hifz from here".
  int _firstVisibleAyah = 1;

  Surah get _surah => QuranRepository.instance.surah(_surahNumber);

  /// List offset of the first verse: 1 when the surah shows a Basmala
  /// header as list item 0, 0 for surahs 1 and 9. The Basmala is never
  /// an ayah — verse numbering stays 1-based from the first real verse.
  int get _basmalaOffset => hasBasmalaHeader(_surahNumber) ? 1 : 0;

  @override
  void initState() {
    super.initState();
    _surahNumber = widget.surahNumber;
    _visibleJuz = juzOf(widget.surahNumber, widget.initialAyah);
    _firstVisibleAyah = widget.initialAyah;
    _positionsListener.itemPositions.addListener(_trackVisible);
    _dwellTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final done = _dwell.tick();
      if (done.isNotEmpty) ReadingTracker.record(done);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.isAttached && widget.initialAyah > 1) {
        _scrollController.jumpTo(
          index: widget.initialAyah - 1 + _basmalaOffset,
        );
      }
      appState.setLastRead(widget.surahNumber, widget.initialAyah);
    });
  }

  @override
  void dispose() {
    _positionsListener.itemPositions.removeListener(_trackVisible);
    _dwellTimer?.cancel();
    _lastReadTimer?.cancel();
    // Flush after unmount: setLastRead notifies appState listeners.
    final pending = _pendingLastRead;
    _pendingLastRead = null;
    if (pending != null) {
      Future.microtask(() => appState.setLastRead(pending.$1, pending.$2));
    }
    super.dispose();
  }

  void _trackVisible() {
    final positions = _positionsListener.itemPositions.value.where(
      (p) => p.itemTrailingEdge > 0,
    );
    if (positions.isEmpty) return;
    final first = positions.reduce(
      (a, b) => a.itemLeadingEdge < b.itemLeadingEdge ? a : b,
    );
    // List index 0 is the Basmala header when one is shown; the first
    // real verse sits at index _basmalaOffset. Clamp to verse 1 so the
    // Basmala itself still counts as "start of the surah".
    var ayah = first.index + 1 - _basmalaOffset;
    if (ayah < 1) ayah = 1;
    _firstVisibleAyah = ayah;
    // Verses on screen for the daily goal: fully visible, or taller
    // than the screen and filling it.
    final count = _surah.ayahCount;
    _dwell.update([
      for (final p in positions)
        if ((p.itemLeadingEdge >= 0 && p.itemTrailingEdge <= 1) ||
            (p.itemLeadingEdge <= 0 && p.itemTrailingEdge >= 1))
          if (p.index - _basmalaOffset + 1 >= 1 &&
              p.index - _basmalaOffset + 1 <= count)
            (_surahNumber, p.index - _basmalaOffset + 1),
    ]);
    _noteLastRead(_surahNumber, ayah);
    final j = juzOf(_surahNumber, ayah);
    if (j != _visibleJuz) setState(() => _visibleJuz = j);
  }

  void _switchSurah(int surah, int ayah) {
    // Playback is app-wide now: switching the surah being read does
    // not stop the recitation session. The bottom player keeps
    // showing (and controlling) whatever is actually playing until
    // the user plays a verse here or closes the player.
    _dwell.clear();
    _lastReadTimer?.cancel();
    _pendingLastRead = null;
    setState(() {
      _surahNumber = surah;
      _visibleJuz = juzOf(surah, ayah);
      _firstVisibleAyah = ayah;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.isAttached) {
        _scrollController.jumpTo(index: ayah - 1 + _basmalaOffset);
      }
      appState.setLastRead(surah, ayah);
    });
  }

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SearchScreen(
          onOpenReader: (s, a) {
            Navigator.of(context).pop();
            _switchSurah(s, a);
          },
          onOpenJuz: (juz) {
            Navigator.of(context).pop();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MushafScreen(
                  initialPage: MushafData.instance.pageOfJuz(juz),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _pickSurah() {
    final repo = QuranRepository.instance;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final p = QubaPalette.of(ctx);
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Text(
                    tr('choose_surah'),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: repo.surahs.length,
                    itemBuilder: (ctx, i) {
                      final s = repo.surahs[i];
                      final current = s.number == _surahNumber;
                      return ListTile(
                        leading: RosetteNumber(number: s.number, size: 40),
                        title: Text(
                          s.nameEnglish,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          "${tr('surah_meaning_${s.number}')} • ${s.ayahCount} ${tr('verses')}",
                        ),
                        trailing: current
                            ? Icon(Icons.check_rounded, color: p.emerald)
                            : null,
                        tileColor: current ? p.activeFill : null,
                        onTap: () {
                          Navigator.pop(ctx);
                          _switchSurah(s.number, 1);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _shareAyah(Ayah ayah) {
    final surah = _surah;
    final ref = '${surah.nameEnglish} ${surah.number}:${ayah.number}';
    final repo = QuranRepository.instance;
    final arabic = repo.arabicText(_surahNumber, ayah.number);
    final shown = TranslationRepository.instance.textFor(
      appState.translationId,
      _surahNumber,
      ayah.number,
    );
    final text = '$arabic\n\n"${shown ?? ayah.english}"\n— $ref';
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
                  showVerseCardPreview(context, _surahNumber, ayah.number),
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

  void _onPlayTap(Ayah ayah) {
    final audio = AudioService.instance;
    final isCurrent =
        audio.currentSurah.value == _surahNumber &&
        audio.currentAyah.value == ayah.number;
    if (isCurrent) {
      unawaited(audio.togglePause());
    } else {
      unawaited(() async {
        if (await ensurePlayable(context, _surahNumber)) {
          await audio.playAyah(_surahNumber, ayah.number);
        }
      }());
    }
  }

  Future<void> _onDownloadTap(bool downloaded) async {
    final audio = AudioService.instance;
    if (downloaded) {
      await audio.deleteDownload(_surahNumber);
    } else {
      final ok = await audio.downloadSurah(_surahNumber);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('download_failed'))));
      }
    }
    if (mounted) setState(() {});
  }

  /// In-reader text controls: Mushaf script style (Madani / IndoPak),
  /// Arabic size, translation and translation size. All persisted in
  /// [AppState] — the same settings as Settings → Appearance.
  void _showTextSettings() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final p = QubaPalette.of(ctx);
          void changed() {
            setSheet(() {});
            if (mounted) setState(() {});
          }

          Widget label(IconData icon, String text) => Row(
            children: [
              Icon(icon, color: p.accent, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600, color: p.ink),
                ),
              ),
            ],
          );

          final repo = QuranRepository.instance;
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('reader_text_settings'),
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Script style: the same setting as Settings →
                    // Appearance → Mushaf style.
                    label(Icons.menu_book_rounded, tr('mushaf_style')),
                    const SizedBox(height: 10),
                    GlassSegmentedControl<String>(
                      segments: [
                        GlassSegment(value: 'madani', label: tr('madani')),
                        GlassSegment(value: 'indopak', label: tr('indopak')),
                      ],
                      selected: appState.mushafStyle,
                      onChanged: repo.indopakAvailable
                          ? (v) {
                              appState.update(() => appState.mushafStyle = v);
                              changed();
                            }
                          : null,
                    ),
                    if (!repo.indopakAvailable)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          top: 6,
                          start: 4,
                        ),
                        child: Text(
                          tr('indopak_unavailable'),
                          style: TextStyle(fontSize: 12, color: p.muted),
                        ),
                      ),
                    const SizedBox(height: 18),
                    label(
                      Icons.text_fields_rounded,
                      trf('arabic_text_size_n', {
                        'n': appState.arabicFontSize.round(),
                      }),
                    ),
                    Slider(
                      value: appState.arabicFontSize,
                      min: 20,
                      max: 46,
                      divisions: 26,
                      onChanged: (v) {
                        appState.update(() => appState.arabicFontSize = v);
                        changed();
                      },
                    ),
                    // Live preview of the Arabic at the chosen size and
                    // style (Al-Fatiha 1:2, read from the bundle).
                    if (repo.loaded)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: p.cardFill,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.cardBorder),
                        ),
                        child: Text(
                          repo.arabicText(1, 2),
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontFamily: repo.arabicFontFamily,
                            fontSize: appState.arabicFontSize,
                            height: 1.8,
                            color: p.ink,
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    // Translation: label-above-control — the dropdown holds
                    // long names and would squeeze the label to one letter
                    // wide if it shared the row (same bug as Settings).
                    label(Icons.translate_rounded, tr('translation')),
                    const SizedBox(height: 6),
                    DropdownButton<String>(
                      value: appState.translationId,
                      isExpanded: true,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final id in TranslationRepository.ids)
                          DropdownMenuItem(
                            value: id,
                            child: Text(
                              tr(TranslationRepository.labelKeyFor(id)),
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          appState.setTranslation(v);
                          changed();
                        }
                      },
                    ),
                    if (!TranslationRepository.instance.isAvailable(
                      appState.translationId,
                    ))
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          top: 4,
                          start: 4,
                        ),
                        child: Text(
                          tr('translation_unavailable'),
                          style: TextStyle(fontSize: 12, color: p.muted),
                        ),
                      ),
                    if (appState.showTranslation) ...[
                      const SizedBox(height: 12),
                      label(
                        Icons.format_size_rounded,
                        trf('translation_text_size_n', {
                          'n': appState.translationFontSize.round(),
                        }),
                      ),
                      Slider(
                        value: appState.translationFontSize,
                        min: 12,
                        max: 26,
                        divisions: 14,
                        onChanged: (v) {
                          appState.update(
                            () => appState.translationFontSize = v,
                          );
                          changed();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Hifz (memorisation) mode for this surah, starting at the first
  /// verse on screen. Lives in the memorisation test screen (one place
  /// for all memorisation tools), opened straight into a Hifz session.
  void _openHifz() {
    final count = _surah.ayahCount;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TestModeScreen(
          initialSurah: _surahNumber,
          initialStartAyah: _firstVisibleAyah.clamp(1, count).toInt(),
          initialEndAyah: count,
          initialMode: TestMode.hifz,
          autoStart: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final surah = _surah;
    final audio = AudioService.instance;
    return Scaffold(
      // Brown Juz-book paper behind the verse cards (Umar, 2026-11-28).
      body: QubaBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _audioListenable,
            builder: (context, _) {
              final playingAyah = audio.currentAyah.value;
              // Bottom padding keeps the last verse clear of the
              // app-wide player while any session is active.
              final audioActive = audio.hasActiveSession;
              return Column(
                children: [
                  _topBar(context),
                  _selectorRow(context),
                  Expanded(
                    child: StreamBuilder<bool>(
                      stream: audio.player.playingStream,
                      initialData: audio.player.playing,
                      builder: (context, snap) {
                        final playing = snap.data ?? false;
                        // The Basmala is list item 0 (when shown) so
                        // it scrolls away with the verses instead of
                        // staying pinned at the top. It is not a verse:
                        // verse cards start at index _basmalaOffset and
                        // keep their 1-based numbers.
                        return QubaFadeIn(
                          child: ScrollablePositionedList.builder(
                            itemScrollController: _scrollController,
                            itemPositionsListener: _positionsListener,
                            padding: EdgeInsets.fromLTRB(
                              16,
                              4,
                              16,
                              audioActive ? 120 : 24,
                            ),
                            itemCount: surah.ayahCount + _basmalaOffset,
                            itemBuilder: (context, i) {
                              if (_basmalaOffset == 1 && i == 0) {
                                return Column(
                                  children: [
                                    _surahHeader(context),
                                    _basmalaHeader(context),
                                  ],
                                );
                              }
                              final card = _verseCard(
                                context,
                                surah.ayahs[i - _basmalaOffset],
                                playingAyah,
                                playing,
                              );
                              // No Basmala item (Al-Fatihah, At-Tawbah):
                              // the gold header sits above verse 1 in the
                              // same list item, so indices stay unchanged.
                              if (_basmalaOffset == 0 && i == 0) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [_surahHeader(context), card],
                                );
                              }
                              return card;
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Gold-foil surah header at the top of the verse list. The Arabic
  /// name comes straight from the Quran data (never typed by hand).
  Widget _surahHeader(BuildContext context) {
    final s = _surah;
    final repo = QuranRepository.instance;
    return GoldSurahHeader(
      arabicName: repo.surahNameArabic(s.number),
      arabicFontFamily: repo.arabicFontFamily,
      title: '${s.number} · ${s.nameEnglish}',
      subtitle:
          "${tr('surah_meaning_${s.number}')} • ${s.ayahCount} ${tr('verses')}",
    );
  }

  /// The Basmala as the list's first item: same centered styling as
  /// before, but now it scrolls away with the verses. Text and font
  /// follow the active Mushaf style.
  Widget _basmalaHeader(BuildContext context) {
    final p = QubaPalette.of(context);
    final repo = QuranRepository.instance;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 6),
      child: Text(
        repo.bismillah,
        style: TextStyle(
          fontFamily: repo.arabicFontFamily,
          fontSize: appState.arabicFontSize * 0.9,
          color: p.ink,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final p = QubaPalette.of(context);
    final audio = AudioService.instance;
    Widget circleButton(IconData icon, VoidCallback onTap) {
      return GlassCard(
        radius: 20,
        padding: const EdgeInsets.all(8),
        onTap: onTap,
        child: Icon(icon, size: 20, color: p.emerald),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          circleButton(
            Icons.arrow_back_ios_new_rounded,
            () => Navigator.of(context).maybePop(),
          ),
          const Spacer(),
          ValueListenableBuilder<int?>(
            valueListenable: audio.downloadingSurah,
            builder: (context, downloading, _) {
              if (downloading == _surahNumber) {
                return GlassCard(
                  radius: 20,
                  padding: const EdgeInsets.all(10),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: p.emerald,
                    ),
                  ),
                );
              }
              final downloaded = audio.isDownloadedSync(_surahNumber);
              return circleButton(
                downloaded ? Icons.offline_pin_rounded : Icons.download_rounded,
                () => _onDownloadTap(downloaded),
              );
            },
          ),
          const SizedBox(width: 8),
          circleButton(Icons.search_rounded, _openSearch),
          const SizedBox(width: 8),
          Tooltip(
            message: tr('hifz_mode'),
            child: circleButton(Icons.psychology_outlined, _openHifz),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: tr('reader_text_settings'),
            child: circleButton(Icons.format_size_rounded, _showTextSettings),
          ),
        ],
      ),
    );
  }

  Widget _selectorRow(BuildContext context) {
    final p = QubaPalette.of(context);
    final surah = _surah;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: GlassCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              onTap: _pickSurah,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      surah.nameEnglish,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 22,
                    color: p.ink,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Text(
              trf('juz_n', {'n': _visibleJuz}),
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _verseCard(
    BuildContext context,
    Ayah ayah,
    int? playingAyah,
    bool playing,
  ) {
    final p = QubaPalette.of(context);
    final bookmarked = appState.isBookmarked(_surahNumber, ayah.number);
    final isCurrent =
        playingAyah == ayah.number &&
        AudioService.instance.currentSurah.value == _surahNumber;
    // Yellow highlight on the playing verse, as in the reference.
    // A deeper gold-olive in dark mode so the text stays readable.
    final highlight = isCurrent ? const Color(0xFF7A6A1F) : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.cardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Arabic + actions. Flat (no blur) like the reference —
            // and lighter on scrolling performance.
            Container(
              color: highlight ?? p.cardFill,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: Column(
                children: [
                  Row(
                    textDirection: TextDirection.rtl,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        child: Text(
                          QuranRepository.instance.arabicText(
                            _surahNumber,
                            ayah.number,
                          ),
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontFamily:
                                QuranRepository.instance.arabicFontFamily,
                            fontSize: appState.arabicFontSize,
                            height: 1.9,
                            color: p.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Gold ornamental ayah-number rosette.
                      AyahNumberRosette(number: ayah.number, size: 36),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.share_outlined),
                        iconSize: 24,
                        color: p.emerald,
                        tooltip: tr('share_verse'),
                        onPressed: () => _shareAyah(ayah),
                      ),
                      IconButton(
                        icon: Icon(
                          bookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                        ),
                        iconSize: 24,
                        color: p.emerald,
                        tooltip: bookmarked
                            ? tr('remove_bookmark')
                            : tr('bookmark_verse'),
                        onPressed: () {
                          qubaConfirmHaptic();
                          appState.toggleBookmark(_surahNumber, ayah.number);
                          setState(() {});
                        },
                      ),
                      IconButton(
                        icon: Icon(
                          appState.noteFor(_surahNumber, ayah.number).isNotEmpty
                              ? Icons.note_alt_rounded
                              : Icons.note_alt_outlined,
                        ),
                        iconSize: 24,
                        color: p.emerald,
                        tooltip: tr('note'),
                        onPressed: () async {
                          await showNoteEditor(
                            context,
                            _surahNumber,
                            ayah.number,
                          );
                          if (mounted) setState(() {});
                        },
                      ),
                      // Phase 2: this ayah's tafsir in a bottom sheet
                      // (same content as the Extras screen, opened at
                      // this ayah). The word-by-word button is hidden
                      // until licensed word data exists — restore it
                      // (WordByWordScreen.showSheet) with the data.
                      IconButton(
                        icon: const Icon(Icons.menu_book_rounded),
                        iconSize: 24,
                        color: p.emerald,
                        tooltip: tr('tafsir'),
                        onPressed: () => TafsirScreen.showSheet(
                          context,
                          _surahNumber,
                          ayah.number,
                        ),
                      ),
                      const Spacer(),
                      Material(
                        color: p.emerald,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _onPlayTap(ayah),
                          child: SizedBox(
                            width: 46,
                            height: 46,
                            child: Icon(
                              isCurrent && playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 27,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // The reader's own note on this verse, when one exists.
            if (appState.noteFor(_surahNumber, ayah.number).isNotEmpty)
              Container(
                color: p.bgSecondary,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.note_alt_rounded, size: 16, color: p.emerald),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        appState.noteFor(_surahNumber, ayah.number),
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          fontStyle: FontStyle.italic,
                          color: p.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            // Translation under the verse, per the translation setting
            // ('none' hides it). Urdu/Dari translations read right to left.
            if (TranslationRepository.instance.textFor(
                  appState.translationId,
                  _surahNumber,
                  ayah.number,
                ) !=
                null)
              Container(
                color: p.bgSecondary,
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
                child: Text(
                  TranslationRepository.instance.textFor(
                    appState.translationId,
                    _surahNumber,
                    ayah.number,
                  )!,
                  textDirection:
                      TranslationRepository.instance.isRtl(
                        appState.translationId,
                      )
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  style: TextStyle(
                    fontSize: appState.translationFontSize,
                    height: 1.5,
                    color: p.muted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
