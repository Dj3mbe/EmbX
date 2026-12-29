import 'package:flutter_test/flutter_test.dart';
import 'package:playback_core/playback_core.dart';
import 'package:playback_emby/playback_emby.dart';
import 'package:server_core/server_core.dart';

class _PlaybackApi extends Fake implements PlaybackApi {
  var asked = 0;

  @override
  Future<Map<String, dynamic>> getPlaybackInfo(
    String itemId, {
    Map<String, dynamic>? requestBody,
    String? userId,
    int? startTimeTicks,
    bool waitForMediaProbe = false,
  }) async {
    asked++;
    return {'MediaSources': <dynamic>[], 'ErrorCode': 'RateLimitExceeded'};
  }
}

class _UsersApi extends Fake implements UsersApi {
  _UsersApi(this.limit);

  final int? limit;

  @override
  Future<ServerUser> getCurrentUser() async {
    final limit = this.limit;
    if (limit == null) throw Exception('offline');
    return ServerUser.fromJson({
      'Id': 'u1',
      'Policy': <String, dynamic>{'SimultaneousStreamLimit': limit},
    });
  }
}

class _Client extends Fake implements MediaServerClient {
  _Client(int? limit) : usersApi = _UsersApi(limit);

  @override
  final _PlaybackApi playbackApi = _PlaybackApi();
  @override
  final UsersApi usersApi;
  @override
  String get baseUrl => 'http://server';
  @override
  String? get accessToken => 'token';
  @override
  String? get userId => 'u1';
}

Future<PlaybackRefusedException> _refusal(_Client client) async {
  try {
    await EmbyMediaStreamResolver(client, answers: PlaybackAnswers()).resolve(
      <String, dynamic>{
        'Id': 'movie',
        'Type': 'Movie',
        'MediaSources': [
          {
            'Id': 'only',
            'MediaStreams': [
              {'Type': 'Video', 'Codec': 'h264', 'Index': 0},
            ],
          },
        ],
      },
      mediaSourceId: 'only',
    );
  } on PlaybackRefusedException catch (refusal) {
    return refusal;
  }
  fail('The start was not refused');
}

void main() {
  test("the message has the account's limit, and the server is asked once", () async {
    final client = _Client(3);
    final refusal = await _refusal(client);
    expect(refusal.reason, PlaybackRefusedException.tooManyStreamsReason);
    expect(
      refusal.message,
      'This account can play on 3 screens at a time, and they\'re all in use. '
      'Stop one and try again. If you just stopped a video, wait 30 seconds.',
    );
    expect(client.playbackApi.asked, 1);
  });

  test('without a limit the message has no number', () async {
    for (final limit in [0, null]) {
      expect(
        (await _refusal(_Client(limit))).message,
        'This account is playing on too many screens. '
        'Stop one and try again. If you just stopped a video, wait 30 seconds.',
      );
    }
  });
}
