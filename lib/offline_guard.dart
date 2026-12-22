import 'dart:async';

import 'package:flutter/material.dart';

import 'audio.dart';
import 'i18n.dart';
import 'screens/downloads_screen.dart';

/// Smart offline popup (2026-12-22): before an explicit play tap
/// streams audio, check the surah is downloaded or the phone is
/// online. Offline + not downloaded shows one clear dialog (never
/// repeated popups during auto-advance — this guards taps only).
/// Returns true when playback may proceed.
Future<bool> ensurePlayable(BuildContext context, int surah) async {
  final audio = AudioService.instance;
  if (audio.isDownloadedSync(surah)) return true;
  if (await audio.isOnline) return true;
  if (!context.mounted) return false;
  final openDownloads = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('offline_not_downloaded_title')),
      content: Text(tr('offline_not_downloaded_body')),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(tr('cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(tr('open_downloads')),
        ),
      ],
    ),
  );
  if (openDownloads == true && context.mounted) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const DownloadsScreen()),
      ),
    );
  }
  return false;
}
