import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/services/custom_external_lists_service.dart';
import 'package:embx/data/services/row_data_source.dart';
import 'package:embx/preference/home_section_config.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.path);

  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

/// TMDB, with one list of titles for each page.
class _Tmdb implements HttpClientAdapter {
  _Tmdb(this.pages);

  final List<List<Map<String, Object>>> pages;
  var requests = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests++;
    final page = int.parse(options.uri.queryParameters['page']!);
    return ResponseBody.fromString(
      jsonEncode({'results': pages[page - 1]}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// A library that has every film asked for. Films 7 and 8 are one title that
/// goes by two TMDB numbers.
class _Library implements ItemsApi {
  var requests = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #getItems) {
      return super.noSuchMethod(invocation);
    }
    requests++;
    final asked =
        invocation.namedArguments[#anyProviderIdEquals] as String? ?? '';
    return Future<Map<String, dynamic>>.value({
      'Items': [
        for (final key in asked.split(','))
          if (key.startsWith('tmdb.'))
            {
              'Id': key == 'tmdb.8' ? 'film7' : 'film${key.substring(5)}',
              'Name': 'Film',
              'Type': 'Movie',
              'ProviderIds': {'Tmdb': key.substring(5)},
            },
      ],
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory folder;
  late _Client client;
  late _Library library;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('embx_charts');
    PathProviderPlatform.instance = _FakePathProvider(folder.path);
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    final prefs = UserPreferences(store);
    await prefs.set(UserPreferences.tmdbApiKey, 'key');
    client = _Client();
    library = _Library();
    when(() => client.itemsApi).thenReturn(library);
    when(() => client.userId).thenReturn('viewer');
    GetIt.instance
      ..registerSingleton<UserPreferences>(prefs)
      ..registerSingleton<MediaServerClient>(client);
  });

  tearDown(() async {
    await GetIt.instance.reset();
    folder.deleteSync(recursive: true);
  });

  HomeSectionConfig chart(String path) => HomeSectionConfig.pluginDynamic(
    serverId: 'tmdb',
    pluginSection: 'chart',
    pluginSource: HomeSectionPluginSource.custom,
    pluginAdditionalData: jsonEncode({'source': 'tmdb_chart', 'type': path}),
  );

  CustomExternalListsService service(_Tmdb tmdb) => CustomExternalListsService(
    cacheScope: () => 'viewer',
    dio: Dio()..httpClientAdapter = tmdb,
  );

  test('a show ending one page and starting the next is listed once', () async {
    final tmdb = _Tmdb([
      [
        {'id': 1, 'name': 'First'},
        {'id': 2, 'name': 'The Body'},
      ],
      [
        {'id': 2, 'name': 'The Body'},
        {'id': 3, 'name': 'Last'},
      ],
    ]);
    final lists = service(tmdb);
    final config = chart('trending/tv/day');

    final items = await lists.fetchCustomRow(config, throwOnError: true);
    expect([for (final item in items) item.tmdbId], ['1', '2', '3']);
    expect(tmdb.requests, 2);

    final kept = await lists.loadCustomRowFromCache(config);
    expect([for (final item in kept) item.tmdbId], ['1', '2', '3']);
  });

  test('a film and a show with the same number both stay', () async {
    final items = await service(
      _Tmdb([
        [
          {'id': 5, 'title': 'A film', 'media_type': 'movie'},
          {'id': 5, 'name': 'A show', 'media_type': 'tv'},
        ],
        [
          {'id': 5, 'title': 'A film', 'media_type': 'movie'},
        ],
      ]),
    ).fetchCustomRow(chart('trending/all/day'), throwOnError: true);

    expect([for (final item in items) item.type], ['Movie', 'Series']);
  });

  AggregatedItem listed(int tmdbId) => AggregatedItem(
    id: '$tmdbId',
    serverId: 'seerr',
    rawData: {
      'Type': 'Movie',
      'ProviderIds': {'Tmdb': '$tmdbId'},
    },
  );

  test('a list kept with a repeat shows one card, in the first place', () async {
    final cards = await RowDataSource(client).withLibraryCopies('srv', [
      for (final id in [1, 2, 2, 3, 1]) listed(id),
    ]);

    expect([for (final card in cards) card.id], ['film1', 'film2', 'film3']);
    expect(library.requests, 1);
  });

  test('two numbers for one library title show one card', () async {
    final cards = await RowDataSource(client).withLibraryCopies('srv', [
      for (final id in [7, 8, 9]) listed(id),
    ]);

    expect([for (final card in cards) card.id], ['film7', 'film9']);
  });
}
