import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:playback_core/playback_core.dart';

/// A backend whose position and duration the test drives.
class _TestBackend extends Fake implements PlayerBackend {
  final positions = StreamController<Duration>.broadcast(sync: true);
  final durations = StreamController<Duration>.broadcast(sync: true);
  final List<Duration> playStarts = <Duration>[];
  final List<Duration> seeks = <Duration>[];
  bool playing = false;
  Duration currentPosition = Duration.zero;
  Duration currentDuration = Duration.zero;

  void emitPosition(Duration position) {
    currentPosition = position;
    positions.add(position);
  }

  @override
  Duration get position => currentPosition;

  @override
  Duration get duration => currentDuration;

  @override
  Duration get buffer => Duration.zero;

  @override
  bool get isPlaying => playing;

  @override
  bool get playWhenReady => playing;

  @override
  double get playbackSpeed => 1.0;

  @override
  bool get isBuffering => false;

  @override
  Stream<Duration> get positionStream => positions.stream;

  @override
  Stream<Duration> get durationStream => durations.stream;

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
  bool get supportsRuntimeTrackSelection => false;

  @override
  bool get supportsDirectPlayAudioSwitch => false;

  @override
  bool get canRenderBitmapSubtitles => false;

  @override
  bool get demuxesEmbeddedSubtitles => true;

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
    playStarts.add(startPosition);
    currentPosition = startPosition;
    playing = true;
  }

  @override
  Future<void> seekTo(Duration position) async {
    seeks.add(position);
    currentPosition = position;
  }

  @override
  Future<void> pause() async => playing = false;

  @override
  Future<void> resume() async => playing = true;

  @override
  Future<void> stop() async => playing = false;

  @override
  Future<void> setSubtitleRendererMode(SubtitleRendererMode mode) async {}

  @override
  Future<void> waitForTracksReady() async {}

  @override
  Future<void> waitForEmbeddedSubtitleCount(int count) async {}

  @override
  Future<void> disableSubtitleTrack() async {}

  @override
  Future<void> addExternalSubtitle(
    String url, {
    String? title,
    String? language,
    String? codec,
  }) async {}

  @override
  void dispose() {}
}

class _RefusingResolver extends MediaStreamResolver {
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
  }) async => throw const PlaybackRefusedException(
    "This file can't be read. Replace it and scan the library again.",
    reason: 'source_unreadable',
  );
}

/// Refuses the first [refusals] starts as too many streams.
class _FullResolver extends MediaStreamResolver {
  _FullResolver(this.refusals);

  int refusals;
  final asked = <({int? startTimeTicks, String? mediaSourceId})>[];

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
    asked.add((startTimeTicks: startTimeTicks, mediaSourceId: mediaSourceId));
    if (refusals-- > 0) {
      throw const PlaybackRefusedException(
        'All screens are in use.',
        reason: PlaybackRefusedException.tooManyStreamsReason,
      );
    }
    return const StreamResolutionResult(
      streamUrl: 'http://server/stream',
      mediaSourceId: 'hd',
      playMethod: StreamPlayMethod.directPlay,
      mediaType: 'Video',
    );
  }
}

/// Fails the asks numbered in [failing], from 1, with [error].
class _FailingResolver extends MediaStreamResolver {
  _FailingResolver(this.failing, this.error);

  final Set<int> failing;
  final Object error;
  final asked = <({Object? id, int? subtitle})>[];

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
    asked.add((id: (mediaItem as Map)['Id'], subtitle: subtitleStreamIndex));
    if (failing.contains(asked.length)) throw error;
    return const StreamResolutionResult(
      streamUrl: 'http://server/stream',
      mediaSourceId: 'hd',
      playMethod: StreamPlayMethod.directPlay,
      mediaType: 'Video',
    );
  }
}

const _episodes = <dynamic>[
  <String, dynamic>{'Id': 'one', 'Type': 'Episode'},
  <String, dynamic>{'Id': 'two', 'Type': 'Episode'},
];

({
  PlaybackManager manager,
  _TestBackend backend,
  List<PlaybackBringupState> failures,
})
_playerWith(MediaStreamResolver resolver) {
  final backend = _TestBackend();
  final manager = PlaybackManager()
    ..setBackend(backend)
    ..setResolver(resolver);
  addTearDown(manager.dispose);
  final failures = <PlaybackBringupState>[];
  final sub = manager.bringupStateStream
      .where((s) => s.phase == PlaybackBringupPhase.failed)
      .listen(failures.add);
  addTearDown(sub.cancel);
  return (manager: manager, backend: backend, failures: failures);
}

void main() {
  test('a refusal fails the bringup with the server\'s words', () async {
    final backend = _TestBackend();
    final manager = PlaybackManager()
      ..setBackend(backend)
      ..setResolver(_RefusingResolver());
    addTearDown(manager.dispose);
    final states = <PlaybackBringupState>[];
    final sub = manager.bringupStateStream.listen(states.add);
    addTearDown(sub.cancel);

    await expectLater(
      manager.playItems(<dynamic>[
        <String, dynamic>{'Id': 'movie', 'Type': 'Movie'},
      ]),
      throwsA(isA<PlaybackRefusedException>()),
    );
    await Future<void>.delayed(Duration.zero);
    final failed = states.lastWhere(
      (s) => s.phase == PlaybackBringupPhase.failed,
    );
    expect(
      failed.error,
      "This file can't be read. Replace it and scan the library again.",
    );
    expect(backend.playStarts, isEmpty);
  });

  test('a refused start can be asked for again, from the same spot', () async {
    final backend = _TestBackend();
    final resolver = _FullResolver(1);
    final manager = PlaybackManager()
      ..setBackend(backend)
      ..setResolver(resolver);
    addTearDown(manager.dispose);
    final failures = <PlaybackBringupState>[];
    final sub = manager.bringupStateStream
        .where((s) => s.phase == PlaybackBringupPhase.failed)
        .listen(failures.add);
    addTearDown(sub.cancel);

    await expectLater(
      manager.playItems(
        <dynamic>[
          <String, dynamic>{'Id': 'movie', 'Type': 'Movie'},
        ],
        startPosition: const Duration(minutes: 5),
        mediaSourceId: 'hd',
      ),
      throwsA(isA<PlaybackRefusedException>()),
    );
    await Future<void>.delayed(Duration.zero);
    expect(
      failures.map((s) => (s.error, s.refusal)).toSet(),
      {
        (
          'All screens are in use.',
          PlaybackRefusedException.tooManyStreamsReason,
        ),
      },
    );
    expect(backend.playStarts, isEmpty);

    await manager.retryFailedStart();
    expect(resolver.asked, hasLength(2));
    expect(resolver.asked.last, resolver.asked.first);
    expect(resolver.asked.last.mediaSourceId, 'hd');
    expect(backend.playStarts, [const Duration(minutes: 5)]);

    await manager.retryFailedStart();
    expect(resolver.asked, hasLength(2));
  });

  test('a next episode that fails can be asked for again', () async {
    final resolver = _FailingResolver({2, 3}, Exception('no route'));
    final (:manager, :backend, :failures) = _playerWith(resolver);
    await manager.playItems(_episodes);
    expect(backend.playStarts, hasLength(1));

    await expectLater(manager.nextInQueue(), throwsException);
    await Future<void>.delayed(Duration.zero);
    expect(failures.single.error, playbackFailedError);
    expect(failures.single.canStartAgain, isTrue);

    // Failing once more leaves another try.
    await expectLater(manager.retryFailedStart(), throwsException);
    await Future<void>.delayed(Duration.zero);
    expect(failures, hasLength(2));
    expect(failures.last.canStartAgain, isTrue);

    await manager.retryFailedStart();
    expect(resolver.asked.map((a) => a.id), ['one', 'two', 'two', 'two']);
    expect(backend.playStarts, hasLength(2));
  });

  test('a start that goes on without subtitles offers no other try', () async {
    final resolver = _FailingResolver({1}, StateError('Not allowed'));
    final (:manager, :backend, :failures) = _playerWith(resolver);
    await manager.playItems(_episodes, subtitleStreamIndex: 3);
    await Future<void>.delayed(Duration.zero);

    expect(failures.single.error, 'Not allowed');
    expect(failures.single.canStartAgain, isFalse);
    expect(resolver.asked.map((a) => a.subtitle), [3, -1]);
    expect(backend.playStarts, hasLength(1));
  });

  test('a video that played has no failed start', () async {
    final resolver = _FailingResolver({2}, Exception('no route'));
    final (:manager, backend: _, :failures) = _playerWith(resolver);
    await manager.playItems(_episodes);
    try {
      await manager.changeBitrate(5);
    } on Exception catch (_) {}
    await Future<void>.delayed(Duration.zero);

    expect(resolver.asked, hasLength(2));
    expect(failures.map((s) => s.canStartAgain), everyElement(isFalse));
    await manager.retryFailedStart();
    expect(resolver.asked, hasLength(2));
  });
}
