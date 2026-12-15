import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:moonfin_design/moonfin_design.dart';
import 'package:moonfin_native_video/moonfin_native_video.dart';

import '../../../data/services/youtube_stream_resolver.dart';
import '../../../playback/media3_player_backend.dart';
import '../../../util/detail_trailer.dart';

/// Plays an online trailer inside the app, over the page, and returns to it
/// when the trailer ends or Back is pressed. Where the player isn't there, or
/// the trailer can't be resolved to a stream, it hands the link to the system
/// as before.
Future<void> playTrailerInApp(BuildContext context, String url) async {
  final canPlay =
      GetIt.instance.isRegistered<Media3PlayerBackend>() &&
      YouTubeStreamResolver.extractVideoId(url) != null;
  if (!canPlay) {
    await launchTrailerExternally(url);
    return;
  }
  final played = await Navigator.of(context, rootNavigator: true).push<bool>(
    PageRouteBuilder<bool>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, _, _) => _TrailerScreen(url: url),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
  if (played == false) await launchTrailerExternally(url);
}

class _TrailerScreen extends StatefulWidget {
  const _TrailerScreen({required this.url});

  final String url;

  @override
  State<_TrailerScreen> createState() => _TrailerScreenState();
}

class _TrailerScreenState extends State<_TrailerScreen> {
  final _backend = GetIt.instance<Media3PlayerBackend>();
  StreamSubscription<bool>? _completedSub;
  bool _started = false;
  bool _paused = false;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      final stream = await YouTubeStreamResolver.resolveFromUrl(
        widget.url,
      ).timeout(const Duration(seconds: 12), onTimeout: () => null);
      if (!mounted) return;
      if (stream == null) return _close(played: false);
      await _backend.setVolume(1.0);
      await _backend
          .play(<String, dynamic>{
            'url': stream.url,
            'mediaType': 'video',
            'preview': true,
            'headers': YouTubeStreamResolver.youtubeHeaders,
          })
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      _completedSub = _backend.completedStream.listen((done) {
        if (done) _close(played: true);
      });
      setState(() => _started = true);
    } catch (_) {
      if (mounted) _close(played: false);
    }
  }

  void _close({required bool played}) {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop(played);
  }

  @override
  void dispose() {
    unawaited(_completedSub?.cancel());
    unawaited(_backend.stop());
    unawaited(_backend.release(previewOnly: true));
    super.dispose();
  }

  void _togglePause() {
    if (!_started) return;
    setState(() => _paused = !_paused);
    unawaited(_paused ? _backend.pause() : _backend.resume());
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.select ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.mediaPlayPause ||
            key == LogicalKeyboardKey.mediaPlay ||
            key == LogicalKeyboardKey.mediaPause) {
          _togglePause();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const Media3VideoView(fill: Colors.black, role: 'preview'),
            if (!_started)
              Center(
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: AppColorScheme.accent,
                ),
              ),
            if (_paused)
              const Center(
                child: Icon(Icons.pause_circle, size: 72, color: Colors.white70),
              ),
          ],
        ),
      ),
    );
  }
}
