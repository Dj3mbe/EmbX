import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/data/services/upcoming_episode_service.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server extends Mock implements MediaServerClient {}

class _Answers implements HttpClientAdapter {
  final asked = <Uri>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    asked.add(options.uri);
    return ResponseBody.fromString(
      jsonEncode({
        'next_episode_to_air': {
          'air_date': '2999-01-02',
          'season_number': 2,
          'episode_number': 4,
          'name': "Woe's Hollow",
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late UserPreferences prefs;
  late _Answers answers;
  late UpcomingEpisodeService service;

  setUp(() async {
    await GetIt.instance.reset();
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    final server = _Server();
    when(() => server.accessToken).thenReturn('token');
    when(() => server.baseUrl).thenReturn('http://server.test');
    when(() => server.deviceInfo).thenReturn(
      const DeviceInfo(
        id: 'device',
        name: 'TV',
        appName: 'EmbX',
        appVersion: '1.0',
      ),
    );
    GetIt.instance
      ..registerSingleton<UserPreferences>(prefs)
      ..registerSingleton<MediaServerClient>(server);
    answers = _Answers();
    service = UpcomingEpisodeService(dio: Dio()..httpClientAdapter = answers);
  });

  tearDown(() => GetIt.instance.reset());

  test('the server is never asked for an air date', () async {
    final info = await service.resolveUpcomingEpisode(
      seriesId: 'show',
      providerIds: const {'Tmdb': '95396'},
    );

    expect(info, isNull);
    expect(answers.asked, isEmpty);
  });

  test('a TMDB key names the next episode, asked once per show', () async {
    await prefs.set(UserPreferences.tmdbApiKey, 'key');

    for (var i = 0; i < 2; i++) {
      final info = await service.resolveUpcomingEpisode(
        seriesId: 'show',
        providerIds: const {'Tmdb': '95396'},
      );
      expect(info?.seasonNumber, 2);
      expect(info?.episodeNumber, 4);
      expect(info?.airDate, DateTime(2999, 1, 2));
      expect(info?.title, "Woe's Hollow");
    }

    expect(answers.asked.map((uri) => uri.path), ['/3/tv/95396']);
  });
}
