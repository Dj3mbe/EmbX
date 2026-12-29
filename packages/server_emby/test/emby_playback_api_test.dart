import 'package:dio/dio.dart';
import 'package:server_emby/src/api/emby_playback_api.dart';
import 'package:test/test.dart';

/// Intercepts requests before they hit the network so we can assert on the
/// exact body sent and reply with a chosen status, mimicking how a strict
/// Jellyfin/Emby-compatible server (e.g. remux) responds.
class _FakeServer extends Interceptor {
  _FakeServer(this.handle);

  final void Function(RequestOptions options, RequestInterceptorHandler h)
  handle;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler h) =>
      handle(options, h);
}

void main() {
  group('EmbyPlaybackApi.getPlaybackInfo body-rejection fallback', () {
    test(
      '422 on full body retries without DeviceProfile and returns the 200 body',
      () async {
        final bodies = <Map<String, dynamic>>[];
        final dio = Dio()
          ..interceptors.add(
            _FakeServer((options, h) {
              final data = Map<String, dynamic>.from(
                options.data as Map<String, dynamic>,
              );
              bodies.add(data);
              if (data.containsKey('DeviceProfile')) {
                h.reject(
                  DioException(
                    requestOptions: options,
                    type: DioExceptionType.badResponse,
                    response: Response(
                      requestOptions: options,
                      statusCode: 422,
                      data: {'error': 'failed to deserialize device_profile'},
                    ),
                  ),
                );
              } else {
                h.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 200,
                    data: {
                      'MediaSources': <dynamic>[],
                      'PlaySessionId': 'session-1',
                    },
                  ),
                );
              }
            }),
          );

        final api = EmbyPlaybackApi(dio, () => 'http://remux.local');
        final result = await api.getPlaybackInfo(
          'channel-1',
          userId: 'user-1',
          requestBody: <String, dynamic>{
            'DeviceProfile': {'CodecProfiles': <dynamic>[]},
            'AutoOpenLiveStream': true,
            'EnableDirectPlay': true,
          },
        );

        expect(result['PlaySessionId'], 'session-1');
        expect(bodies.length, 2);
        expect(bodies[0].containsKey('DeviceProfile'), isTrue);
        expect(bodies[1].containsKey('DeviceProfile'), isFalse);
        expect(bodies[1]['AutoOpenLiveStream'], isTrue);
        expect(bodies[1]['UserId'], 'user-1');
      },
    );

    test('non-body-rejection status (401) is rethrown, no retry', () async {
      var attempts = 0;
      final dio = Dio()
        ..interceptors.add(
          _FakeServer((options, h) {
            attempts++;
            h.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.badResponse,
                response: Response(
                  requestOptions: options,
                  statusCode: 401,
                ),
              ),
            );
          }),
        );

      final api = EmbyPlaybackApi(dio, () => 'http://emby.local');

      await expectLater(
        api.getPlaybackInfo(
          'item-1',
          userId: 'user-1',
          requestBody: <String, dynamic>{'DeviceProfile': <String, dynamic>{}},
        ),
        throwsA(isA<DioException>()),
      );
      expect(attempts, 1);
    });

    test('200 on the first try returns immediately with no retry', () async {
      var requests = 0;
      final dio = Dio()
        ..interceptors.add(
          _FakeServer((options, h) {
            requests++;
            h.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'PlaySessionId': 'ok'},
              ),
            );
          }),
        );

      final api = EmbyPlaybackApi(dio, () => 'http://emby.local');
      final result = await api.getPlaybackInfo(
        'item-1',
        userId: 'user-1',
        requestBody: <String, dynamic>{
          'DeviceProfile': <String, dynamic>{},
          'AutoOpenLiveStream': true,
        },
      );

      // Happy path is untouched: one request, DeviceProfile intact, no fallback.
      expect(result['PlaySessionId'], 'ok');
      expect(requests, 1);
    });
  });

  group('EmbyPlaybackApi.getPlaybackInfo without an answer in time', () {
    /// Asks a server that sends [statuses] in turn, null for no answer, and
    /// returns how often it was asked and what came of it.
    Future<(int, Object?)> ask(List<int?> statuses) async {
      final waits = <Duration?>[];
      final dio = Dio(BaseOptions(receiveTimeout: const Duration(seconds: 5)))
        ..interceptors.add(
          _FakeServer((options, h) {
            final status = statuses[waits.length];
            waits.add(options.receiveTimeout);
            h.reject(
              status == null
                  ? DioException.receiveTimeout(
                      timeout: options.receiveTimeout!,
                      requestOptions: options,
                    )
                  : DioException(
                      requestOptions: options,
                      type: DioExceptionType.badResponse,
                      response: Response(
                        requestOptions: options,
                        statusCode: status,
                      ),
                    ),
            );
          }),
        );
      Object? failure;
      try {
        await EmbyPlaybackApi(dio, () => 'http://emby.local').getPlaybackInfo(
          'item-1',
          requestBody: <String, dynamic>{'DeviceProfile': <String, dynamic>{}},
        );
      } catch (e) {
        failure = e;
      }
      expect(waits, everyElement(const Duration(minutes: 3)));
      return (waits.length, failure);
    }

    final noAnswer = isA<DioException>().having(
      (e) => e.type,
      'type',
      DioExceptionType.receiveTimeout,
    );

    test('it is asked once', () async {
      final (asked, failure) = await ask([null]);
      expect(asked, 1);
      expect(failure, noAnswer);
    });

    test('nor is it asked again after refusing the profile', () async {
      final (asked, failure) = await ask([500, null]);
      expect(asked, 2);
      expect(failure, noAnswer);
    });

    test('the last ask says so too', () async {
      final (asked, failure) = await ask([500, 500, null]);
      expect(asked, 3);
      expect(failure, noAnswer);
    });

    test('three refusals end as before', () async {
      final (asked, failure) = await ask([500, 500, 500]);
      expect(asked, 3);
      expect(failure, isNot(isA<DioException>()));
    });
  });

  group('stopActiveEncodings', () {
    test('issues DELETE /Videos/ActiveEncodings with both params', () async {
      RequestOptions? captured;
      final dio = Dio()
        ..interceptors.add(
          _FakeServer((options, h) {
            captured = options;
            h.resolve(Response(requestOptions: options, statusCode: 204));
          }),
        );

      final api = EmbyPlaybackApi(dio, () => 'http://emby.local');
      await api.stopActiveEncodings(
        deviceId: 'device-1',
        playSessionId: 'session-1',
      );

      expect(captured!.method, 'DELETE');
      expect(captured!.path, '/Videos/ActiveEncodings');
      expect(captured!.queryParameters, {
        'deviceId': 'device-1',
        'playSessionId': 'session-1',
      });
    });

    test('omits playSessionId when null or empty', () async {
      final queries = <Map<String, dynamic>>[];
      final dio = Dio()
        ..interceptors.add(
          _FakeServer((options, h) {
            queries.add(options.queryParameters);
            h.resolve(Response(requestOptions: options, statusCode: 204));
          }),
        );

      final api = EmbyPlaybackApi(dio, () => 'http://emby.local');
      await api.stopActiveEncodings(deviceId: 'device-1');
      await api.stopActiveEncodings(deviceId: 'device-1', playSessionId: '');

      expect(queries, [
        {'deviceId': 'device-1'},
        {'deviceId': 'device-1'},
      ]);
    });
  });

  group('play reports', () {
    late List<(String, Map<String, dynamic>)> sent;
    late EmbyPlaybackApi api;

    setUp(() {
      sent = [];
      final dio = Dio()
        ..interceptors.add(
          _FakeServer((options, h) {
            sent.add((options.path, options.data as Map<String, dynamic>));
            h.resolve(Response(requestOptions: options, statusCode: 204));
          }),
        );
      api = EmbyPlaybackApi(dio, () => 'http://emby.local');
    });

    test('a downloaded file plays under a made-up session id', () async {
      await api.reportPlaybackStart({'ItemId': '28862', 'PositionTicks': 0});
      await api.reportPlaybackProgress({
        'ItemId': '28862',
        'PositionTicks': 10,
      });
      await api.reportPlaybackStopped({'ItemId': '28862', 'PositionTicks': 20});

      expect(sent.map((r) => r.$1), [
        '/Sessions/Playing',
        '/Sessions/Playing/Progress',
        '/Sessions/Playing/Stopped',
      ]);
      expect(
        sent.map((r) => r.$2['PlaySessionId']),
        everyElement('embx-28862'),
      );
    });

    test('a stop with no start before it opens the play first', () async {
      await api.reportPlaybackStopped({'ItemId': '28862', 'PositionTicks': 20});

      expect(sent.map((r) => r.$1), [
        '/Sessions/Playing',
        '/Sessions/Playing/Stopped',
      ]);
      expect(sent.first.$2['PositionTicks'], 20);
      expect(
        sent.map((r) => r.$2['PlaySessionId']),
        everyElement('embx-28862'),
      );
    });

    test("leaves a server's own session id alone", () async {
      await api.reportPlaybackStopped({
        'ItemId': '28862',
        'PlaySessionId': 'server-session',
      });

      expect(sent.map((r) => r.$1), ['/Sessions/Playing/Stopped']);
      expect(sent.single.$2, {
        'ItemId': '28862',
        'PlaySessionId': 'server-session',
      });
    });
  });
}
