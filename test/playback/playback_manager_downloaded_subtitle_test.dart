import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:playback_core/playback_core.dart';

const _embeddedStreams = <Map<String, dynamic>>[
  <String, dynamic>{'Type': 'Video', 'Index': 0},
  <String, dynamic>{'Type': 'Audio', 'Index': 1},
  <String, dynamic>{'Type': 'Subtitle', 'Index': 2, 'Codec': 'subrip'},
];

/// The stream the server adds when the subtitle finishes downloading.
const _downloadedSubtitle = <String, dynamic>{
  'Type': 'Subtitle',
  'Index': 3,
  'Codec': 'subrip',
  'IsExternal': true,
  'Language': 'eng',
};

/// [supportsRuntimeTrackSelection] is what separates the engines: mpv and
/// Media3 pick a track in place, the Apple engines re-resolve for one.
class _TestBackend extends Fake implements PlayerBackend {
  _TestBackend({this.runtimeTrackSelection = true});

  final bool runtimeTrackSelection;
  bool playing = false;

  /// What reached the player, in order, once a test starts listening.
  final List<String> events = <String>[];

  @override
  Duration get position => const Duration(minutes: 5);
  @override
  Duration get duration => const Duration(minutes: 90);
  @override
  Duration get buffer => Duration.zero;
  @override
  bool get isPlaying => playing;
  @override
  bool get isBuffering => false;
  @override
  double get playbackSpeed => 1.0;
  @override
  Stream<Duration> get positionStream => const Stream<Duration>.empty();
  @override
  Stream<Duration> get durationStream => const Stream<Duration>.empty();
  @override
  Stream<Duration> get bufferStream => const Stream<Duration>.empty();
  @override
  Stream<bool> get playingStream => const Stream<bool>.empty();
  @override
  Stream<bool> get bufferingStream => const Stream<bool>.empty();
  @override
  Stream<bool> get completedStream => const Stream<bool>.empty();
  @override
  Stream<Map<String, dynamic>>? get errorStream => null;
  @override
  bool get supportsRuntimeTrackSelection => runtimeTrackSelection;
  @override
  bool get canRenderBitmapSubtitles => true;
  @override
  bool get requiresStartupMediaReadyCheck => false;
  @override
  bool get nativelyHandlesStartPosition => true;

  @override
  Map<String, dynamic> getDeviceProfile({
    bool useProgressiveTranscode = false,
  }) => <String, dynamic>{};

  @override
  Future<void> play(
    dynamic mediaItem, {
    Duration startPosition = Duration.zero,
  }) async {
    playing = true;
    events.add('play');
  }

  @override
  Future<void> stop() async {
    playing = false;
    events.add('stop');
  }

  @override
  Future<void> setSubtitleTrack(
    int trackId, {
    bool isBitmapSubtitle = false,
    String? subtitleCodec,
    bool isExternalSubtitle = false,
    String? externalSubtitleUrl,
  }) async {
    events.add('select $trackId $externalSubtitleUrl');
  }

  @override
  Future<void> disableSubtitleTrack() async {}

  @override
  Future<void> waitForTracksReady() async {}

  @override
  bool get demuxesEmbeddedSubtitles => true;

  @override
  Future<void> waitForEmbeddedSubtitleCount(int count) async {}

  @override
  Future<void> setAudioTrack(int trackId) async => events.add('audio');

  @override
  Future<void> addExternalSubtitle(
    String url, {
    String? title,
    String? language,
    String? codec,
  }) async {
    events.add('add $url');
  }

  @override
  Future<void> setSubtitleRendererMode(SubtitleRendererMode mode) async {}

  @override
  void dispose() {}
}

class _TestService extends Fake implements PlayerService {
  final List<String> reports = <String>[];

  @override
  Future<void> onPlaybackStart(
    dynamic mediaItem,
    StreamResolutionResult resolution, {
    int? positionTicks,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
  }) async => reports.add('start');

  @override
  Future<void> onPlaybackProgress(
    dynamic mediaItem,
    StreamResolutionResult resolution,
    Duration position, {
    bool isPaused = false,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    int? volumeLevel,
    bool? isMuted,
  }) async => reports.add('progress');

  @override
  Future<void> onPlaybackStop(
    dynamic mediaItem,
    StreamResolutionResult resolution,
    Duration position, {
    bool releaseLiveStream = true,
  }) async => reports.add('stop');

  @override
  Future<void> stopTranscoding(StreamResolutionResult resolution) async {}

  @override
  void dispose() {}
}

/// Serves the item's streams, gaining the downloaded subtitle once
/// [subtitleDownloaded] is set the way the server does after the download.
class _TestResolver extends MediaStreamResolver {
  int calls = 0;
  bool subtitleDownloaded = false;
  bool unreachable = false;

  /// The server slots the download in ahead of a file it already had.
  bool renumbers = false;
  StreamPlayMethod playMethod = StreamPlayMethod.directPlay;
  final List<int?> requestedSubtitleIndexes = <int?>[];

  @override
  Future<StreamResolutionResult> resolve(
    dynamic mediaItem, {
    Map<String, dynamic>? deviceProfile,
    int? maxStreamingBitrate,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    int? startTimeTicks,
    String? mediaSourceId,
    bool pinMediaSource = false,
    bool enableDirectPlay = true,
    bool enableDirectStream = true,
    bool enableTranscoding = true,
  }) async {
    calls++;
    requestedSubtitleIndexes.add(subtitleStreamIndex);
    if (unreachable) throw StateError('no answer');
    return StreamResolutionResult(
      streamUrl: 'http://server.test/stream-$calls',
      mediaSourceId: 'source-1',
      playSessionId: 'session-$calls',
      playMethod: playMethod,
      mediaStreams: <Map<String, dynamic>>[
        ..._embeddedStreams,
        if (subtitleDownloaded) _downloadedSubtitle,
        if (renumbers)
          <String, dynamic>{
            ..._downloadedSubtitle,
            'Index': subtitleDownloaded ? 4 : 3,
            'Language': 'fre',
          },
      ],
      externalSubtitles: <ExternalSubtitle>[
        if (subtitleDownloaded)
          const ExternalSubtitle(
            deliveryUrl: 'http://server.test/sub.srt',
            codec: 'srt',
            streamIndex: 3,
          ),
      ],
    );
  }
}

Future<PlaybackManager> _playing(
  _TestBackend backend,
  _TestResolver resolver, {
  PlayerService? service,
}) async {
  final manager = PlaybackManager();
  if (service != null) manager.setPlayerService(service);
  manager
    ..setBackend(backend)
    ..setResolver(resolver);
  await manager.playItems(<dynamic>[
    <String, dynamic>{'Id': 'movie', 'Type': 'Movie'},
  ]);
  return manager;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('a subtitle downloaded after the session resolved', () {
    test('is picked up on every engine', () async {
      for (final runtimeTrackSelection in <bool>[true, false]) {
        final backend = _TestBackend(
          runtimeTrackSelection: runtimeTrackSelection,
        );
        final resolver = _TestResolver();
        final manager = await _playing(backend, resolver);
        addTearDown(manager.dispose);

        final resolvesAfterPlay = resolver.calls;
        expect(
          manager.currentResolution?.mediaStreams,
          isNot(contains(_downloadedSubtitle)),
          reason: 'the session starts without the subtitle',
        );

        resolver.subtitleDownloaded = true;
        await manager.changeSubtitleTrack(3, refreshStreams: true);

        expect(
          resolver.calls,
          greaterThan(resolvesAfterPlay),
          reason: 'runtimeTrackSelection $runtimeTrackSelection re-resolved',
        );
        expect(
          manager.currentResolution?.mediaStreams,
          contains(_downloadedSubtitle),
          reason: 'the track list a selector reads now holds the subtitle',
        );
        expect(resolver.requestedSubtitleIndexes.last, 3);
      }
    });

    test('goes into the running video, which stays open', () async {
      final backend = _TestBackend();
      final resolver = _TestResolver();
      final service = _TestService();
      final manager = await _playing(backend, resolver, service: service);
      addTearDown(manager.dispose);
      await pumpEventQueue();
      backend.events.clear();
      service.reports.clear();

      resolver.subtitleDownloaded = true;
      await manager.changeSubtitleTrack(3, refreshStreams: true);
      await pumpEventQueue();

      expect(backend.events, [
        'add http://server.test/sub.srt',
        'select 2 http://server.test/sub.srt',
      ]);
      expect(service.reports, isNot(contains('stop')));
      expect(service.reports, isNot(contains('start')));
      expect(manager.currentResolution?.streamUrl, 'http://server.test/stream-1');
      expect(manager.currentResolution?.playSessionId, 'session-1');
      expect(manager.subtitleStreamIndex, 3);

      // The next change finds the track in the list it now holds.
      backend.events.clear();
      await manager.changeSubtitleTrack(2);
      expect(backend.events, ['select 1 null']);
    });

    test('a server that does not answer leaves the video alone', () async {
      final backend = _TestBackend();
      final resolver = _TestResolver();
      final manager = await _playing(backend, resolver);
      addTearDown(manager.dispose);
      await pumpEventQueue();
      backend.events.clear();
      final subtitleBefore = manager.subtitleStreamIndex;

      resolver.unreachable = true;
      await expectLater(
        manager.changeSubtitleTrack(3, refreshStreams: true),
        throwsStateError,
      );

      expect(backend.events, isEmpty);
      expect(backend.playing, isTrue);
      expect(manager.subtitleStreamIndex, subtitleBefore);
      expect(manager.currentResolution?.playSessionId, 'session-1');
    });

    test('opens the video again when its files were renumbered, when the '
        'server converts it, or when it is not listed yet', () async {
      for (final setUp in <void Function(_TestResolver)>[
        (r) => r.renumbers = true,
        (r) => r.playMethod = StreamPlayMethod.transcode,
      ]) {
        final backend = _TestBackend();
        final resolver = _TestResolver();
        setUp(resolver);
        final manager = await _playing(backend, resolver);
        addTearDown(manager.dispose);
        await pumpEventQueue();
        backend.events.clear();

        resolver.subtitleDownloaded = true;
        await manager.changeSubtitleTrack(3, refreshStreams: true);

        expect(backend.events.take(2), ['stop', 'play']);
      }

      final backend = _TestBackend();
      final manager = await _playing(backend, _TestResolver());
      addTearDown(manager.dispose);
      await pumpEventQueue();
      backend.events.clear();
      await manager.changeSubtitleTrack(3, refreshStreams: true);
      expect(backend.events.take(2), ['stop', 'play']);
    });

    test('a plain track change leaves the stale list in place', () async {
      final backend = _TestBackend();
      final resolver = _TestResolver();
      final manager = await _playing(backend, resolver);
      addTearDown(manager.dispose);

      final resolvesAfterPlay = resolver.calls;
      resolver.subtitleDownloaded = true;
      await manager.changeSubtitleTrack(3);

      // Direct play resolves the track through the list it already holds, so
      // the index finds nothing and the selector keeps showing the old set.
      expect(resolver.calls, resolvesAfterPlay);
      expect(
        manager.currentResolution?.mediaStreams,
        isNot(contains(_downloadedSubtitle)),
      );
    });
  });

  group('the outdated streams marker', () {
    test('answers per item and clears when a resolution lands', () async {
      final backend = _TestBackend();
      final resolver = _TestResolver();
      final manager = await _playing(backend, resolver);
      addTearDown(manager.dispose);

      expect(manager.streamsOutdatedFor('movie'), isFalse);

      manager.markStreamsOutdated('movie');
      expect(manager.streamsOutdatedFor('movie'), isTrue);
      expect(manager.streamsOutdatedFor('other'), isFalse);

      resolver.subtitleDownloaded = true;
      await manager.changeSubtitleTrack(3, refreshStreams: true);

      expect(manager.streamsOutdatedFor('movie'), isFalse);
    });
  });
}
