import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/playback/ask_ahead.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playback_core/playback_core.dart';
import 'package:playback_emby/playback_emby.dart';
import 'package:server_core/server_core.dart';

class _Backend extends Fake implements PlayerBackend {
  var profile = <String, dynamic>{'MaxStreamingBitrate': 120000000};
  final played = <dynamic>[];

  @override
  bool get decodesHevcOnlyFromOriginalFile => false;
  @override
  Duration get position => Duration.zero;
  @override
  Duration get duration => const Duration(minutes: 30);
  @override
  Duration get buffer => Duration.zero;
  @override
  bool get isPlaying => false;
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
  bool get supportsRuntimeTrackSelection => true;
  @override
  bool get canRenderBitmapSubtitles => true;
  @override
  bool get requiresStartupMediaReadyCheck => false;
  @override
  bool get nativelyHandlesStartPosition => true;
  @override
  bool get demuxesEmbeddedSubtitles => true;

  @override
  Map<String, dynamic> getDeviceProfile({
    bool useProgressiveTranscode = false,
  }) => {...profile};

  @override
  Future<void> play(
    dynamic mediaItem, {
    Duration startPosition = Duration.zero,
  }) async => played.add(mediaItem);
  @override
  Future<void> stop() async {}
  @override
  Future<void> setSubtitleTrack(
    int trackId, {
    bool isBitmapSubtitle = false,
    String? subtitleCodec,
    bool isExternalSubtitle = false,
    String? externalSubtitleUrl,
  }) async {}
  @override
  Future<void> disableSubtitleTrack() async {}
  @override
  Future<void> waitForTracksReady() async {}
  @override
  Future<void> waitForEmbeddedSubtitleCount(int count) async {}
  @override
  Future<void> setAudioTrack(int trackId) async {}
  @override
  Future<void> setSubtitleRendererMode(SubtitleRendererMode mode) async {}
  @override
  void dispose() {}
}

class _PlaybackApi extends Fake implements PlaybackApi {
  final asked = <Map<String, dynamic>>[];
  var failing = false;

  @override
  Future<Map<String, dynamic>> getPlaybackInfo(
    String itemId, {
    Map<String, dynamic>? requestBody,
    String? userId,
    int? startTimeTicks,
    bool waitForMediaProbe = false,
  }) async {
    asked.add(requestBody ?? const {});
    if (failing) throw Exception('connection dropped');
    return {
      'PlaySessionId': 'session-${asked.length}',
      'MediaSources': [
        {
          'Id': 'file',
          'Protocol': 'File',
          'Container': 'mkv',
          'SupportsDirectPlay': true,
          'SupportsDirectStream': true,
          'SupportsTranscoding': true,
          'MediaStreams': _streams,
        },
      ],
    };
  }

  @override
  String getStreamUrl(
    String itemId, {
    String? mediaSourceId,
    String? audioStreamIndex,
    String? subtitleStreamIndex,
    String? liveStreamId,
  }) => 'https://server/Videos/$itemId/stream?MediaSourceId=$mediaSourceId';
}

const _streams = <Map<String, dynamic>>[
  {'Type': 'Video', 'Codec': 'h264', 'Index': 0},
  {'Type': 'Audio', 'Codec': 'ac3', 'Index': 1},
  {'Type': 'Audio', 'Codec': 'aac', 'Index': 2},
];

class _Client extends Fake implements MediaServerClient {
  _Client(this.playbackApi);

  @override
  final PlaybackApi playbackApi;
  @override
  String get baseUrl => 'https://server';
  @override
  String? get accessToken => 'token';
  @override
  String? get userId => 'viewer';
  @override
  DeviceInfo get deviceInfo => const DeviceInfo(
    id: 'd',
    name: 'd',
    appName: 'EmbX',
    appVersion: '1.0.0',
  );
}

AggregatedItem _film({String type = 'Movie', Map<String, dynamic>? source}) =>
    AggregatedItem(
      id: 'film',
      serverId: 'srv',
      rawData: {
        'Id': 'film',
        'Type': type,
        'MediaSources': [
          source ?? {'Id': 'file', 'MediaStreams': _streams},
        ],
      },
    );

void main() {
  late _PlaybackApi api;
  late _Client client;
  late _Backend backend;
  late PlaybackManager manager;
  late PlaybackAnswers answers;
  late DateTime now;

  setUp(() {
    api = _PlaybackApi();
    client = _Client(api);
    backend = _Backend();
    now = DateTime(2026, 12, 27, 20);
    answers = PlaybackAnswers(clock: () => now);
    manager = PlaybackManager()
      ..setBackend(backend)
      ..setResolver(EmbyMediaStreamResolver(client, answers: answers));
  });

  tearDown(() => manager.dispose());

  Future<void> ask({
    AggregatedItem? item,
    int? audio = 1,
    Duration start = Duration.zero,
  }) => manager.askAhead(
    item ?? _film(),
    EmbyMediaStreamResolver(client, answers: answers),
    audioStreamIndex: audio,
    startPosition: start,
    mediaSourceId: 'file',
  );

  Future<void> play({int? audio = 1, Duration start = Duration.zero}) =>
      manager.playItems(
        [_film()],
        audioStreamIndex: audio,
        startPosition: start,
        mediaSourceId: 'file',
      );

  test('Play uses the answer that was waiting', () async {
    await ask(start: const Duration(minutes: 5));
    expect(api.asked, hasLength(1));
    expect(backend.played, isEmpty);

    await play(start: const Duration(minutes: 5));
    expect(api.asked, hasLength(1));
    expect(backend.played, hasLength(1));
  });

  test('an answer serves one play', () async {
    await ask();
    await play();
    await play();
    expect(api.asked, hasLength(2));
  });

  test('another sound track is asked for again', () async {
    await ask();
    await play(audio: 2);
    expect(api.asked, hasLength(2));
    expect(api.asked.last['AudioStreamIndex'], 2);
  });

  test('so is another start', () async {
    await ask(start: const Duration(minutes: 5));
    await play();
    expect(api.asked, hasLength(2));
  });

  test('and a start after the TV or soundbar changed', () async {
    await ask();
    backend.profile = {'MaxStreamingBitrate': 120000000, 'Surround': false};
    await play();
    expect(api.asked, hasLength(2));
  });

  test('an answer is dropped after five minutes', () async {
    await ask();
    now = now.add(const Duration(minutes: 5, seconds: 1));
    await play();
    expect(api.asked, hasLength(2));
  });

  test('a failed ask leaves Play to ask itself', () async {
    api.failing = true;
    await ask();
    api.failing = false;
    await play();
    expect(api.asked, hasLength(2));
    expect(backend.played, hasLength(1));
  });

  test('the same start is only asked about once', () async {
    await ask();
    await ask();
    expect(api.asked, hasLength(1));
  });

  test('a channel is never asked about', () async {
    await ask(item: _film(type: 'TvChannel'));
    expect(api.asked, isEmpty);
  });

  group('asking costs the server nothing for', () {
    test('a film it has read', () => expect(canAskAhead(_film(), 'file'), isTrue));

    test('but not for one it has yet to read', () {
      expect(
        canAskAhead(_film(source: {'Id': 'file', 'MediaStreams': []}), 'file'),
        isFalse,
      );
    });

    test('nor one it has to open first', () {
      expect(
        canAskAhead(
          _film(
            source: {
              'Id': 'file',
              'MediaStreams': _streams,
              'RequiresOpening': true,
            },
          ),
          'file',
        ),
        isFalse,
      );
    });

    test('nor anything but a film or an episode', () {
      expect(canAskAhead(_film(type: 'TvChannel'), 'file'), isFalse);
      expect(canAskAhead(_film(type: 'Trailer'), 'file'), isFalse);
    });
  });
}
