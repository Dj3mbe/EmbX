import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playback_core/playback_core.dart';
import 'package:playback_emby/playback_emby.dart';
import 'package:server_core/server_core.dart';

/// Answers each question after its own delay, or runs out after three minutes.
class _PlaybackApi extends Fake implements PlaybackApi {
  _PlaybackApi(this.delays);

  /// How long each answer takes, null for a connection that fails at once.
  final List<Duration?> delays;
  final sourceIds = <Object?>[];
  final scopes = <RequestScope?>[];

  @override
  Future<Map<String, dynamic>> getPlaybackInfo(
    String itemId, {
    Map<String, dynamic>? requestBody,
    String? userId,
    int? startTimeTicks,
    bool waitForMediaProbe = false,
  }) async {
    final delay = delays[sourceIds.length];
    sourceIds.add(requestBody?['MediaSourceId']);
    scopes.add(currentRequestScope);
    final request = RequestOptions(path: '/PlaybackInfo');
    if (delay == null) {
      throw DioException(
        requestOptions: request,
        type: DioExceptionType.connectionTimeout,
      );
    }
    if (delay > playAnswerWait) {
      await Future<void>.delayed(playAnswerWait);
      throw DioException(
        requestOptions: request,
        type: DioExceptionType.receiveTimeout,
      );
    }
    await Future<void>.delayed(delay);
    return {
      'PlaySessionId': 'session',
      'MediaSources': [
        {
          'Id': 'only',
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
  }) => 'http://server/Videos/$itemId/stream';
}

class _Client extends Fake implements MediaServerClient {
  _Client(this.playbackApi);

  @override
  final PlaybackApi playbackApi;
  @override
  String get baseUrl => 'http://server';
  @override
  String? get accessToken => 'token';
  @override
  String? get userId => 'u1';
}

const _streams = <Map<String, dynamic>>[
  {'Type': 'Video', 'Codec': 'h264', 'Index': 0},
];

const _film = <String, dynamic>{
  'Id': 'film',
  'Type': 'Movie',
  'MediaSources': [
    {'Id': 'only', 'MediaStreams': _streams},
  ],
};

const _never = Duration(days: 1);

void main() {
  /// Presses Play [ahead] after the question asked ahead, or without one, and
  /// returns what came of it and how long after the press.
  (Object?, Duration) play(_PlaybackApi api, {Duration? ahead}) =>
      fakeAsync((async) {
        final start = DateTime(2026, 12, 29, 20);
        DateTime now() => start.add(async.elapsed);
        final resolver = EmbyMediaStreamResolver(
          _Client(api),
          answers: PlaybackAnswers(clock: now),
          clock: now,
        );
        if (ahead != null) {
          unawaited(resolver.askAhead(_film, mediaSourceId: 'only'));
          async.elapse(ahead);
        }
        final pressed = async.elapsed;
        Object? outcome;
        late Duration took;
        void done(Object? result) {
          outcome = result;
          took = async.elapsed - pressed;
        }

        resolver
            .resolve(_film, mediaSourceId: 'only')
            .then(done, onError: (Object e) => done(e));
        async.elapse(const Duration(minutes: 10));
        return (outcome, took);
      });

  test('a server that never answers is asked once', () {
    final api = _PlaybackApi([_never]);
    final (outcome, took) = play(api);
    expect(isNoAnswer(outcome!), isTrue);
    expect(took, playAnswerWait);
    expect(api.sourceIds, ['only']);
  });

  test('an answer after almost three minutes still plays', () {
    final api = _PlaybackApi([const Duration(seconds: 170)]);
    final (outcome, took) = play(api);
    expect(outcome, isA<StreamResolutionResult>());
    expect(took, const Duration(seconds: 170));
  });

  test('a connection that failed is still asked again without the id', () {
    final api = _PlaybackApi([null, Duration.zero]);
    final (outcome, _) = play(api);
    expect(outcome, isA<StreamResolutionResult>());
    expect(api.sourceIds, ['only', null]);
  });

  test('a question asked ahead that runs out leaves Play its full wait', () {
    final api = _PlaybackApi([_never, const Duration(seconds: 100)]);
    final (outcome, took) = play(api, ahead: const Duration(minutes: 2));
    expect(outcome, isA<StreamResolutionResult>());
    expect(took, const Duration(seconds: 160));
    expect(api.sourceIds, ['only', 'only']);
  });

  test('and Play still ends three minutes after the press', () {
    final api = _PlaybackApi([_never, _never]);
    final (outcome, took) = play(api, ahead: const Duration(minutes: 2));
    expect(isNoAnswer(outcome!), isTrue);
    expect(took, playAnswerWait);
    expect(api.sourceIds, hasLength(2));
    expect(api.scopes.last!.isClosed, isTrue);
  });
}
