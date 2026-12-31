import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../analytics.dart';
import '../audio.dart';
import '../i18n.dart';
import '../live_data.dart';
import '../theme.dart';
import '../widgets.dart';

/// Live Haramain (2026-12-22): official 24/7 broadcasts of Makkah
/// (Saudi Quran TV) and Madinah (Saudi Sunnah TV), both run by the
/// Saudi Broadcasting Authority. Playback uses YouTube's OFFICIAL
/// player embed with each channel's permanent live address — QUBA
/// never copies, re-hosts or rebroadcasts the stream.
/// Channel IDs re-verified 2026-12-22 (channel /live pages resolve
/// to قناة القرآن الكريم Makkah Live and قناة السنة النبوية).
class LiveHaramainScreen extends StatefulWidget {
  const LiveHaramainScreen({super.key});

  static const makkahChannelId = 'UCos52azQNBgW63_9uDJoPDA';
  static const madinahChannelId = 'UCROKYPep-UuODNwyipe6JMw';

  /// Identity YouTube requires from embedded-player clients.
  /// Build-42 loaded the embed bare (no Referer) and YouTube
  /// rejected it with Error 153 on the owner's phone. The player
  /// page is now served with this base URL so the official iframe
  /// request carries Referer: https://com.quba.app/ (the app ID).
  static const embedOrigin = 'https://com.quba.app';

  static String embedUrl(String channelId) =>
      'https://www.youtube.com/embed/live_stream?channel=$channelId'
      '&autoplay=1&playsinline=1&rel=0&origin=$embedOrigin';

  /// Official YouTube player in an iframe, hosted on a page whose
  /// base URL identifies the app (fixes Error 153). Playback is
  /// still YouTube's own player; nothing is re-hosted.
  static String embedHtml(String channelId) => '''
<!DOCTYPE html>
<html><head><meta name="viewport" content="width=device-width, initial-scale=1">
<style>html,body{margin:0;padding:0;background:#000;height:100%}
iframe{border:0;width:100%;height:100%;display:block}</style></head>
<body><iframe src="${embedUrl(channelId)}" title="Live Haramain"
allow="autoplay; encrypted-media; picture-in-picture" allowfullscreen
referrerpolicy="strict-origin-when-cross-origin"></iframe></body></html>''';

  static String watchUrl(String channelId) =>
      'https://www.youtube.com/channel/$channelId/live';

  @override
  State<LiveHaramainScreen> createState() => _LiveHaramainScreenState();
}

class _LiveHaramainScreenState extends State<LiveHaramainScreen> {
  int _tab = 0; // 0 Makkah, 1 Madinah
  bool? _online;
  String? _officialTitle; // YouTube oEmbed title of the broadcast
  WebViewController? _controller;

  String get _channelId => _tab == 0
      ? LiveHaramainScreen.makkahChannelId
      : LiveHaramainScreen.madinahChannelId;

  @override
  void initState() {
    super.initState();
    unawaited(Analytics.instance.log('live_haramain_open'));
    unawaited(_checkOnline());
    unawaited(_fetchTitle());
  }

  Future<void> _checkOnline() async {
    final online = await AudioService.instance.isOnline;
    if (!mounted) return;
    setState(() => _online = online);
    if (online) _loadPlayer();
  }

  void _loadPlayer() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..loadHtmlString(
        LiveHaramainScreen.embedHtml(_channelId),
        baseUrl: LiveHaramainScreen.embedOrigin,
      );
    if (mounted) setState(() {});
  }

  void _switchTab(int tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _officialTitle = null;
    });
    if (_online == true) _loadPlayer();
    unawaited(_fetchTitle());
  }

  /// Official broadcast title via YouTube oEmbed (no API key).
  /// Best-effort: the localized subtitle shows until/if it arrives.
  Future<void> _fetchTitle() async {
    final channel = _channelId;
    final title = await LiveData.fetchYouTubeTitle(
      LiveHaramainScreen.watchUrl(channel),
    );
    if (!mounted || title == null || channel != _channelId) return;
    setState(() => _officialTitle = title);
  }

  Future<void> _openYouTube() async {
    final uri = Uri.parse(LiveHaramainScreen.watchUrl(_channelId));
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final p = QubaPalette.of(context);
    return Scaffold(
      body: QubaBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: TitleRow(
                  title: tr('live_haramain'),
                  subtitle: tr('live_haramain_desc'),
                ),
              ),
              Expanded(
                child: ListView(
                  primary: false,
                  cacheExtent: 20000,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  children: [
                    Row(
                      children: [
                        Expanded(child: _tabButton(p, 0, tr('live_makkah'))),
                        const SizedBox(width: 10),
                        Expanded(child: _tabButton(p, 1, tr('live_madinah'))),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(QubaRadius.lg),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: _playerArea(p),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _officialTitle ?? tr(_tab == 0 ? 'live_makkah_sub' : 'live_madinah_sub'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tr('live_credit'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: p.muted),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(Icons.wifi_rounded, size: 18, color: p.gold),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr('live_data_warning'),
                            style: TextStyle(fontSize: 13, color: p.muted),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => unawaited(_openYouTube()),
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: Text(
                        tr('live_open_youtube'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _playerArea(QubaPalette p) {
    if (_online == null) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: CircularProgressIndicator(color: p.gold),
      );
    }
    if (_online == false || _controller == null) {
      return Container(
        color: p.dark ? const Color(0xFF05120C) : p.cardFill,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_rounded, size: 36, color: p.gold),
            const SizedBox(height: 10),
            Text(
              tr('live_offline'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: p.muted),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => unawaited(_checkOnline()),
              child: Text(tr('resume')),
            ),
          ],
        ),
      );
    }
    return WebViewWidget(controller: _controller!);
  }

  Widget _tabButton(QubaPalette p, int tab, String label) {
    final selected = _tab == tab;
    return GlassCard(
      onTap: () => _switchTab(tab),
      radius: QubaRadius.md,
      borderColor: selected ? p.gold.withValues(alpha: 0.85) : null,
      tint: selected ? p.activeFill.withValues(alpha: 0.6) : null,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFD32F2F),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? p.activeText : p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
