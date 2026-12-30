import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../data/services/youtube_stream_resolver.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/detail_trailer.dart';
import '../../../util/platform_detection.dart';
import '../../../util/tv_ui_scale.dart';
import '../../widgets/pc_trailer.dart';
import '../../widgets/playback/loading_animation_widget.dart';
import '../../widgets/settings/embx_settings_style.dart';
import '../../widgets/web_youtube_trailer.dart';

/// Plays an online trailer inside the app with YouTube's embedded player, so
/// there is no account prompt and no hand-off to the YouTube app. Closes when
/// the trailer ends or Back is pressed. A trailer that can't be embedded says
/// so and closes, and on Windows opens in the browser instead.
Future<void> playTrailerInApp(BuildContext context, String url) async {
  final videoId = YouTubeStreamResolver.extractVideoId(url);
  if (videoId == null) return;
  await Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, _, _) => _TrailerScreen(videoId: videoId, url: url),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class _TrailerScreen extends StatefulWidget {
  const _TrailerScreen({required this.videoId, required this.url});

  final String videoId;
  final String url;

  @override
  State<_TrailerScreen> createState() => _TrailerScreenState();
}

class _TrailerScreenState extends State<_TrailerScreen> {
  static const _startAllowance = Duration(seconds: 20);
  static const _unavailableDisplay = Duration(milliseconds: 2500);

  bool _playing = false;
  bool _unavailable = false;

  void _close() {
    if (mounted) Navigator.of(context).maybePop();
  }

  void _showUnavailable() {
    if (_unavailable || !mounted) return;
    setState(() => _unavailable = true);
    Timer(_unavailableDisplay, _close);
  }

  void _markPlaying() {
    if (mounted) setState(() => _playing = true);
  }

  Future<void> _openInBrowser() async {
    if (await launchTrailerExternally(widget.url)) {
      _close();
    } else {
      _showUnavailable();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (!_unavailable && PlatformDetection.isPc)
            PcTrailer(
              videoId: widget.videoId,
              onStarted: _markPlaying,
              onEnded: _close,
              onUnavailable: _openInBrowser,
            )
          else if (!_unavailable)
            WebYouTubeTrailer(
              videoId: widget.videoId,
              muted: false,
              loop: false,
              ignorePointer: true,
              autoplayTimeout: _startAllowance,
              onPlaybackStarted: _markPlaying,
              onCompleted: _close,
              onAutoplayFailed: _showUnavailable,
              onEmbeddedUnavailable: _showUnavailable,
            ),
          if (!_playing)
            ColoredBox(
              color: Colors.black,
              child: Center(
                child: _unavailable
                    ? const Text(
                        'Trailer not available',
                        style: TextStyle(color: Colors.white, fontSize: 22),
                      )
                    : LoadingAnimationWidget(
                        image: LoadingAnimationImage.spinner,
                        size: GetIt.instance<UserPreferences>()
                            .get(UserPreferences.loadingAnimationSize)
                            .pixelSize,
                      ),
              ),
            ),
          if (PlatformDetection.isPc)
            Positioned(
              left: pcPageSide,
              top: pcBackTop,
              child: EmbxPcBack(onPressed: _close),
            ),
        ],
      ),
    );
  }
}
