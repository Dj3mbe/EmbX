import 'package:dio/dio.dart';
import 'package:server_emby/src/api/emby_items_api.dart';
import 'package:test/test.dart';

class _FakeServer extends Interceptor {
  _FakeServer(this.handle);

  final void Function(RequestOptions options, RequestInterceptorHandler handler)
  handle;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) =>
      handle(options, handler);
}

(Dio, RequestOptions? Function()) _recordingDio({
  Object? data = const <String, dynamic>{},
}) {
  RequestOptions? request;
  final dio = Dio()
    ..interceptors.add(
      _FakeServer((options, handler) {
        request = options;
        handler.resolve(Response(requestOptions: options, data: data));
      }),
    );
  return (dio, () => request);
}

void main() {
  test('genres drop the ItemCounts field Emby has no name for', () async {
    final (dio, request) = _recordingDio();

    await EmbyItemsApi(dio, () => 'user-1').getGenres(
      fields: 'ItemCounts,PrimaryImageAspectRatio',
      recursive: true,
    );

    expect(request()?.path, '/Genres');
    expect(request()?.queryParameters['Fields'], 'PrimaryImageAspectRatio');
  });

  test('filters list the parental ratings the older answer leaves out', () async {
    final dio = Dio()
      ..interceptors.add(
        _FakeServer(
          (options, handler) => handler.resolve(
            Response(
              requestOptions: options,
              data: switch (options.path) {
                '/OfficialRatings' => {
                  'Items': [
                    {'Name': 'PG-13'},
                    {'Name': 'TV-MA'},
                  ],
                },
                _ => const <String, dynamic>{},
              },
            ),
          ),
        ),
      );

    final filters = await EmbyItemsApi(dio, () => 'user-1').getQueryFilters();

    expect(filters.officialRatings, ['PG-13', 'TV-MA']);
  });

  test('resume items send MediaTypes instead of a type list', () async {
    final (dio, request) = _recordingDio();

    await EmbyItemsApi(
      dio,
      () => 'user-1',
    ).getResumeItems(mediaTypes: 'Audio', limit: 12);

    expect(request()?.path, '/Users/user-1/Items/Resume');
    expect(request()?.queryParameters['MediaTypes'], 'Audio');
    expect(request()?.queryParameters.containsKey('IncludeItemTypes'), isFalse);
  });

  test('audio languages read the code from the name or the id', () async {
    final (dio, request) = _recordingDio(
      data: {
        'Items': [
          {'Name': 'kor', 'Id': '12'},
          {'Name': 'Japanese', 'Id': 'jpn'},
          {'Name': 'Unknown', 'Id': '7'},
        ],
      },
    );

    final languages = await EmbyItemsApi(
      dio,
      () => 'user-1',
    ).audioLanguages(itemType: 'Movie', parentId: '4');

    expect(languages, ['kor', 'jpn']);
    expect(request()?.path, '/StreamLanguages');
    expect(request()?.queryParameters['StreamType'], 'Audio');
  });

  test('shows in a language come from their episodes, once each', () async {
    final (dio, request) = _recordingDio(
      data: {
        'Items': [
          {'Id': '1', 'SeriesId': '90'},
          {'Id': '2', 'SeriesId': '90'},
          {'Id': '3', 'SeriesId': '91'},
        ],
      },
    );

    final shows = await EmbyItemsApi(
      dio,
      () => 'user-1',
    ).seriesWithAudio(['kor'], parentId: '4');

    expect(shows, ['90', '91']);
    expect(request()?.queryParameters['AudioLanguages'], 'kor');
    expect(request()?.queryParameters['IncludeItemTypes'], 'Episode');
  });

  test('studios drop ItemCounts too', () async {
    final (dio, request) = _recordingDio();

    await EmbyItemsApi(
      dio,
      () => 'user-1',
    ).getStudios(fields: 'ChildCount,ItemCounts,PrimaryImageTag');

    expect(request()?.queryParameters['Fields'], 'ChildCount,PrimaryImageTag');
  });

  test('a request asking only for it sends no Fields at all', () async {
    final (dio, request) = _recordingDio();

    await EmbyItemsApi(dio, () => 'user-1').getGenres(fields: 'ItemCounts');

    expect(request()?.queryParameters.containsKey('Fields'), isFalse);
  });

  test('fields Emby does know are passed through untouched', () async {
    final (dio, request) = _recordingDio();

    await EmbyItemsApi(
      dio,
      () => 'user-1',
    ).getGenres(fields: 'PrimaryImageTag,ImageTags');

    expect(request()?.queryParameters['Fields'], 'PrimaryImageTag,ImageTags');
  });

  test('asking for UserData also asks Emby for the last played date', () async {
    final (dio, request) = _recordingDio();
    final api = EmbyItemsApi(dio, () => 'user-1');

    await api.getResumeItems(fields: 'DateCreated,UserData');
    expect(
      request()?.queryParameters['Fields'],
      'DateCreated,UserData,UserDataLastPlayedDate',
    );

    await api.getNextUp(fields: 'UserData,ItemCounts');
    expect(
      request()?.queryParameters['Fields'],
      'UserData,UserDataLastPlayedDate',
    );

    await api.getItems(fields: 'UserData,UserDataLastPlayedDate');
    expect(
      request()?.queryParameters['Fields'],
      'UserData,UserDataLastPlayedDate',
    );
  });

  test('grouping into collections uses the name Emby reads', () async {
    final (dio, request) = _recordingDio();

    await EmbyItemsApi(dio, () => 'user-1').getItems(collapseBoxSetItems: true);

    expect(request()?.queryParameters['GroupItemsIntoCollections'], isTrue);
    expect(
      request()?.queryParameters.containsKey('CollapseBoxSetItems'),
      isFalse,
    );
  });

  // Emby's docs mark MediaSourceId as required on both routes.
  group('remote subtitles', () {
    test('a search and a download name the version', () async {
      final (searchDio, search) = _recordingDio(data: const []);
      await EmbyItemsApi(searchDio, () => 'user-1').searchRemoteSubtitles(
        '28866',
        language: 'eng',
        mediaSourceId: 'mediasource_1',
      );
      expect(search()?.queryParameters['MediaSourceId'], 'mediasource_1');

      final (downloadDio, download) = _recordingDio(data: const {});
      await EmbyItemsApi(downloadDio, () => 'user-1').downloadRemoteSubtitle(
        '28866',
        'e02a34f5_en_srt',
        mediaSourceId: 'mediasource_1',
      );
      expect(download()?.queryParameters['MediaSourceId'], 'mediasource_1');
    });

    test('a download answers the index the server gave it', () async {
      final (dio, _) = _recordingDio(data: const {'NewIndex': 7});
      expect(
        await EmbyItemsApi(dio, () => 'user-1').downloadRemoteSubtitle('1', 'a'),
        7,
      );
      final (older, _) = _recordingDio(data: '');
      expect(
        await EmbyItemsApi(older, () => 'user-1').downloadRemoteSubtitle('1', 'a'),
        isNull,
      );
    });

    test('a search without a version leaves it out', () async {
      final (dio, request) = _recordingDio(data: const []);

      await EmbyItemsApi(
        dio,
        () => 'user-1',
      ).searchRemoteSubtitles('28866', language: 'eng');

      expect(request()?.path, '/Items/28866/RemoteSearch/Subtitles/eng');
      expect(request()?.method, 'GET');
      expect(request()?.queryParameters.containsKey('MediaSourceId'), isFalse);
      expect(request()?.queryParameters.containsKey('IsPerfectMatch'), isFalse);
    });

    test('a perfect match request carries the flag', () async {
      final (dio, request) = _recordingDio(data: const []);

      await EmbyItemsApi(
        dio,
        () => 'user-1',
      ).searchRemoteSubtitles('28866', language: 'eng', isPerfectMatch: true);

      expect(request()?.queryParameters['IsPerfectMatch'], isTrue);
    });

    test('results come back as the bare list Emby sends', () async {
      final (dio, _) = _recordingDio(
        data: const [
          {
            'Id': 'e02a34f5_en_srt',
            'ProviderName': 'Open Subtitles',
            'Format': 'srt',
          },
        ],
      );

      final results = await EmbyItemsApi(
        dio,
        () => 'user-1',
      ).searchRemoteSubtitles('28866', language: 'eng');

      expect(results, hasLength(1));
      expect(results.first['Id'], 'e02a34f5_en_srt');
      expect(results.first['ProviderName'], 'Open Subtitles');
      expect(results.first['Format'], 'srt');
    });

    test('a download posts to the subtitle it was given', () async {
      final (dio, request) = _recordingDio();

      await EmbyItemsApi(
        dio,
        () => 'user-1',
      ).downloadRemoteSubtitle('28866', 'e02a34f5_en_srt');

      expect(
        request()?.path,
        '/Items/28866/RemoteSearch/Subtitles/e02a34f5_en_srt',
      );
      expect(request()?.method, 'POST');
    });
  });

  test('seasons ask for the child count', () async {
    final (dio, request) = _recordingDio();

    await EmbyItemsApi(
      dio,
      () => 'user-1',
    ).getSeasons('series-1', fields: 'ChildCount');

    expect(request()?.path, '/Shows/series-1/Seasons');
    expect(request()?.queryParameters['Fields'], 'ChildCount');
    expect(request()?.queryParameters['UserId'], 'user-1');
  });

  test('seasons send no Fields when none are asked for', () async {
    final (dio, request) = _recordingDio();

    await EmbyItemsApi(dio, () => 'user-1').getSeasons('series-1');

    expect(request()?.queryParameters.containsKey('Fields'), isFalse);
    expect(request()?.queryParameters['UserId'], 'user-1');
  });

  // Verified against Emby 4.10.2.0: a season of 6 episodes held in two
  // versions answers 12 items without UserId and 6 with it.
  test('episodes name the user so Emby folds versions together', () async {
    final (dio, request) = _recordingDio();

    await EmbyItemsApi(
      dio,
      () => 'user-1',
    ).getEpisodes('series-1', seasonId: 'season-1');

    expect(request()?.path, '/Shows/series-1/Episodes');
    expect(request()?.queryParameters['SeasonId'], 'season-1');
    expect(request()?.queryParameters['UserId'], 'user-1');
  });

  test('collection removal deletes with the joined Ids param', () async {
    final (dio, request) = _recordingDio();

    await EmbyItemsApi(
      dio,
      () => 'user-1',
    ).removeFromCollection('boxset-1', ['a', 'b']);

    expect(request()?.method, 'DELETE');
    expect(request()?.path, '/Collections/boxset-1/Items');
    expect(request()?.queryParameters['Ids'], 'a,b');
  });

  // Verified against Emby 4.10.0.40.
  test('an unscoped next up asks for the legacy list and nothing else',
      () async {
    final requests = <RequestOptions>[];
    final dio = Dio()
      ..interceptors.add(
        _FakeServer((options, handler) {
          requests.add(options);
          handler.resolve(
            Response(
              requestOptions: options,
              data: const {'Items': <dynamic>[], 'TotalRecordCount': 0},
            ),
          );
        }),
      );

    final result = await EmbyItemsApi(dio, () => 'user-1').getNextUp(limit: 15);

    expect(requests, hasLength(1));
    expect(requests.single.path, '/Shows/NextUp');
    expect(requests.single.queryParameters['LegacyNextUp'], isTrue);
    expect(result['Items'], isEmpty);
  });

  // Issue #1700: without a user, Emby lists a series once per folder and a
  // movie once per version, and ignores the user's parental controls.
  test('recently released asks as the user', () async {
    final (dio, request) = _recordingDio();

    await EmbyItemsApi(dio, () => 'user-1').getRecentlyReleasedItems();

    expect(request()?.path, '/Users/user-1/Items');
  });

  test('a next up scoped to a series is asked as is', () async {
    final (dio, request) = _recordingDio(
      data: const {'Items': <dynamic>[], 'TotalRecordCount': 0},
    );

    await EmbyItemsApi(
      dio,
      () => 'user-1',
    ).getNextUp(seriesId: 'series-1', limit: 1);

    expect(request()?.path, '/Shows/NextUp');
    expect(request()?.queryParameters['SeriesId'], 'series-1');
    expect(
      request()?.queryParameters.containsKey('LegacyNextUp'),
      isFalse,
    );
  });

  test('a new playlist sends its items as a comma list', () async {
    final (dio, request) = _recordingDio();

    await EmbyItemsApi(
      dio,
      () => 'user-1',
    ).createPlaylist(name: 'Mix', itemIds: ['a', 'b']);

    expect(request()?.method, 'POST');
    expect(request()?.path, '/Playlists');
    expect(request()?.queryParameters, {'Name': 'Mix', 'Ids': 'a,b'});
  });

  test('a rename posts the whole item back with the new name', () async {
    final (dio, request) = _recordingDio(
      data: const {'Id': 'pl-1', 'Name': 'Old', 'Type': 'Playlist'},
    );

    await EmbyItemsApi(dio, () => 'user-1').renamePlaylist('pl-1', 'New');

    expect(request()?.method, 'POST');
    expect(request()?.path, '/Items/pl-1');
    expect(request()?.data, {'Id': 'pl-1', 'Name': 'New', 'Type': 'Playlist'});
  });
}
