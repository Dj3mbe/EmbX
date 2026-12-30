import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:playback_core/playback_core.dart';

import '../../data/services/youtube_stream_resolver.dart';
import '../../playback/mpv_player_registry.dart';
import '../../preference/user_preferences.dart';

/// A YouTube trailer on Windows, which has no web view for YouTube's own
/// player. It plays in mpv, as a card's trailer on Home does.
class PcTrailer extends StatefulWidget {
  const PcTrailer({
    super.key,
    required this.videoId,
    required this.onStarted,
    required this.onEnded,
    required this.onUnavailable,
  });

  final String videoId;
  final VoidCallback onStarted;
  final VoidCallback onEnded;
  final VoidCallback onUnavailable;

  @override
  State<PcTrailer> createState() => _PcTrailerState();
}

class _PcTrailerState extends State<PcTrailer> {
  static const _startAllowance = Duration(seconds: 15);

  Player? _player;
  VideoController? _controller;
  StreamSubscription<bool>? _ended;

  @override
  void initState() {
    super.initState();
    unawaited(_play());
  }

  @override
  void dispose() {
    unawaited(_ended?.cancel());
    final player = _player;
    if (player != null) unawaited(MpvPlayerRegistry.instance.dispose(player));
    super.dispose();
  }

  Future<void> _play() async {
    try {
      final started = await _start().timeout(_startAllowance);
      if (!mounted) return;
      started ? widget.onStarted() : widget.onUnavailable();
    } catch (_) {
      if (mounted) widget.onUnavailable();
    }
  }

  Future<bool> _start() async {
    final stream = await YouTubeStreamResolver.resolve(widget.videoId);
    if (stream == null || !mounted) return false;
    final decodes = GetIt.instance<UserPreferences>().get(
      UserPreferences.hardwareDecoding,
    );
    final player = _player = MpvPlayerRegistry.instance.create(
      configuration: const PlayerConfiguration(libass: false),
    );
    setState(() {
      _controller = VideoController(
        player,
        configuration: VideoControllerConfiguration(
          hwdec: decodes ? null : 'no',
        ),
      );
    });
    await GetIt.instance<PlaybackArbiter>().acquire(
      AudioProducer.mediaBarTrailer,
    );
    await YouTubeStreamResolver.preferAudioLanguage(
      player,
      stream.audioLanguage,
    );
    await YouTubeStreamResolver.showCaptions(player, false);
    final media = await YouTubeStreamResolver.previewMedia(
      player,
      stream.url,
      youTube: true,
      audioLanguage: stream.audioLanguage,
    );
    if (!mounted) return false;
    // mpv calls a stream playing before any of it arrives.
    final moving = player.stream.position.firstWhere((at) => at > Duration.zero);
    await player.open(media);
    await moving;
    if (!mounted) return false;
    _ended = player.stream.completed.where((done) => done).listen((_) {
      if (mounted) widget.onEnded();
    });
    return true;
  }

  @override
  Widget build(BuildContext context) => switch (_controller) {
    null => const SizedBox.shrink(),
    final controller => Video(
      controller: controller,
      wakelock: false,
      controls: NoVideoControls,
      fill: Colors.black,
      pauseUponEnteringBackgroundMode: false,
    ),
  };
}
