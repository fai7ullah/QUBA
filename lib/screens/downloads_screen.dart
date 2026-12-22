import 'dart:async';

import 'package:flutter/material.dart';

import '../analytics.dart';
import '../app_state.dart';
import '../audio.dart';
import '../data.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';

/// Human size for download/storage labels (MB/GB, one decimal).
String formatBytes(int bytes) {
  if (bytes >= 1000 * 1000 * 1000) {
    return '${(bytes / (1000 * 1000 * 1000)).toStringAsFixed(2)} GB';
  }
  if (bytes >= 1000 * 1000) {
    return '${(bytes / (1000 * 1000)).toStringAsFixed(0)} MB';
  }
  if (bytes >= 1000) return '${(bytes / 1000).toStringAsFixed(0)} KB';
  return '$bytes B';
}

/// Download Manager (2026-12-22): offline Quran audio for the
/// selected reciter — download all (real size shown first), per-surah
/// download/delete, progress with pause/resume/cancel, Wi-Fi-only,
/// storage used + delete all.
class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  final _audio = AudioService.instance;
  int _storage = 0;
  ({int bytes, bool exact})? _allSize;
  bool _loadingSize = false;

  @override
  void initState() {
    super.initState();
    unawaited(Analytics.instance.logScreen('downloads'));
    unawaited(_refresh());
    unawaited(_loadSize());
  }

  Future<void> _refresh() async {
    final bytes = await _audio.storageBytes();
    if (mounted) setState(() => _storage = bytes);
  }

  Future<void> _loadSize() async {
    setState(() => _loadingSize = true);
    final size = await _audio.downloadAllSize();
    if (mounted) {
      setState(() {
        _allSize = size;
        _loadingSize = false;
      });
    }
  }

  Future<void> _downloadAll() async {
    unawaited(Analytics.instance.log('download_started'));
    await _audio.downloadMany([for (var i = 1; i <= 114; i++) i]);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: Listenable.merge([
              appState,
              _audio.downloadingSurah,
              _audio.downloadProgress,
              _audio.downloadQueue,
              _audio.downloadPaused,
              _audio.downloadBlocked,
              _audio.currentReciter,
            ]),
            builder: (context, _) {
              final downloading = _audio.downloadingSurah.value;
              final queue = _audio.downloadQueue.value;
              final blocked = _audio.downloadBlocked.value;
              final surahs = QuranRepository.instance.surahs;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: TitleRow(
                      title: tr('downloads_title'),
                      subtitle: tr('downloads_desc'),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      primary: false,
                      cacheExtent: 20000,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      children: [
                        _summaryCard(p, downloading, queue.length, blocked),
                        const SizedBox(height: 16),
                        GlassCard(
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 12,
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < surahs.length; i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: p.gold.withValues(alpha: 0.22),
                                  ),
                                _surahRow(
                                  p,
                                  surahs[i],
                                  downloading == surahs[i].number,
                                  queue.contains(surahs[i].number),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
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

  Widget _summaryCard(
    QubaPalette p,
    int? downloading,
    int queued,
    String? blocked,
  ) {
    final size = _allSize;
    final paused = _audio.downloadPaused.value;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.download_rounded, color: p.emerald, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _audio.currentReciter.value.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                    Text(
                      _loadingSize
                          ? tr('downloads_desc')
                          : size == null || size.bytes == 0
                          ? tr('downloads_desc')
                          : trf(
                              size.exact
                                  ? 'download_all_size'
                                  : 'download_all_size_approx',
                              {'size': formatBytes(size.bytes)},
                            ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: p.muted),
                    ),
                    Text(
                      trf('storage_used', {'size': formatBytes(_storage)}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: p.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (downloading != null) ...[
            const SizedBox(height: 14),
            LinearProgressIndicator(
              value: _audio.downloadProgress.value,
              color: p.emerald,
              backgroundColor: p.gold.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 8),
            Text(
              '${QuranRepository.instance.surah(downloading).nameEnglish}'
              '${queued > 0 ? ' · ${trf('queued', {'count': queued})}' : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: p.muted),
            ),
          ],
          if (blocked != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.wifi_off_rounded, size: 18, color: p.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr(blocked == 'wifi' ? 'blocked_wifi' : 'blocked_offline'),
                    style: TextStyle(fontSize: 13.5, color: p.muted),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: downloading == null
                      ? () => unawaited(_downloadAll())
                      : null,
                  icon: const Icon(Icons.download_rounded, size: 19),
                  label: Text(
                    tr('download_all'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (downloading != null) ...[
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: paused
                      ? _audio.resumeDownloads
                      : _audio.pauseDownloads,
                  child: Text(
                    tr(paused ? 'resume' : 'pause'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: _audio.cancelDownloads,
                  child: Text(
                    tr('cancel'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('wifi_only'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                    Text(
                      tr('wifi_only_desc'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: p.muted),
                    ),
                  ],
                ),
              ),
              GlassSwitch(
                value: appState.wifiOnlyDownloads,
                onChanged: (v) =>
                    appState.update(() => appState.wifiOnlyDownloads = v),
              ),
            ],
          ),
          if (_storage > 0)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () async {
                  await _audio.deleteAllDownloads();
                  await _refresh();
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: Text(
                  tr('delete_all_downloads'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _surahRow(QubaPalette p, Surah surah, bool active, bool queued) {
    final downloaded = _audio.isDownloadedSync(surah.number);
    return SizedBox(
      height: 58,
      child: Row(
        children: [
          SizedBox(
            width: 38,
            child: Text(
              '${surah.number}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: p.muted,
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  surah.nameEnglish,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                Text(
                  downloaded
                      ? tr('downloaded_label')
                      : '${surah.ayahCount} ${tr('verses')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: p.muted),
                ),
              ],
            ),
          ),
          if (active)
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                value: _audio.downloadProgress.value,
                strokeWidth: 2.5,
                color: p.emerald,
              ),
            )
          else if (queued)
            Icon(Icons.schedule_rounded, color: p.muted)
          else
            IconButton(
              tooltip: downloaded ? tr('delete') : tr('download_all'),
              onPressed: () async {
                if (downloaded) {
                  await _audio.deleteDownload(surah.number);
                } else {
                  await _audio.downloadSurah(surah.number);
                }
                await _refresh();
              },
              icon: Icon(
                downloaded
                    ? Icons.check_circle_rounded
                    : Icons.download_rounded,
                color: downloaded ? p.emerald : p.muted,
              ),
            ),
        ],
      ),
    );
  }
}
