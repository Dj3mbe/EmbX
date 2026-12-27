import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/models/aggregated_library.dart';
import 'package:embx/data/models/home_row.dart';
import 'package:embx/data/repositories/tmdb_repository.dart';
import 'package:embx/data/repositories/user_views_repository.dart';
import 'package:embx/data/services/library_scope_service.dart';
import 'package:embx/data/services/row_data_source.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/home/home_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _Views extends Mock implements UserViewsRepository {}

/// A collection of 40 films. Films 3 and 20 are in the cams library, and film
/// 5 is a second copy of film 4.
class _Server implements ItemsApi {
  final pages = <int>[];
  final hiddenLookups = <String>[];

  static const cams = {3, 20};

  static Map<String, dynamic> film(int n) => {
    'Id': 'film$n',
    'Name': 'Film $n',
    'Type': 'Movie',
    'ProviderIds': {'Tmdb': '${n == 5 ? 1004 : 1000 + n}', 'Imdb': 'tt$n'},
  };

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #getItems) {
      return super.noSuchMethod(invocation);
    }
    final asked = invocation.namedArguments;
    if (asked[#parentId] == 'cams') {
      final keys = asked[#anyProviderIdEquals] as String;
      hiddenLookups.add(keys);
      return Future<Map<String, dynamic>>.value({
        'Items': [
          for (final n in cams)
            if (keys.split(',').contains('tmdb.${1000 + n}')) film(n),
        ],
      });
    }
    final matched = asked[#anyProviderIdEquals] as String?;
    if (matched != null) {
      return Future<Map<String, dynamic>>.value({
        'Items': [
          for (var n = 0; n < 40; n++)
            if (matched.split(',').contains('tmdb.${1000 + n}')) film(n),
        ],
      });
    }
    final start = asked[#startIndex] as int? ?? 0;
    pages.add(start);
    return Future<Map<String, dynamic>>.value({
      'TotalRecordCount': 40,
      'Items': [
        for (var n = start; n < 40 && n < start + (asked[#limit] as int); n++)
          film(n),
      ],
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Server server;
  late _Client client;

  Future<void> setUpServer({required bool hideCams}) async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    server = _Server();
    client = _Client();
    when(() => client.itemsApi).thenReturn(server);
    when(() => client.userId).thenReturn('viewer');
    final views = _Views();
    when(
      views.getMyMediaExcludes,
    ).thenAnswer((_) async => {if (hideCams) 'cams'});
    when(views.getAllViewsIncludingHidden).thenAnswer(
      (_) async => const [
        AggregatedLibrary(
          id: 'cams',
          name: 'Movies (Cams)',
          collectionType: 'movies',
          serverId: 'srv',
        ),
      ],
    );
    GetIt.instance
      ..registerSingleton<UserPreferences>(UserPreferences(store))
      ..registerSingleton<LibraryScopeService>(
        LibraryScopeService(client, views),
      );
  }

  tearDown(() => GetIt.instance.reset());

  Future<HomeRow> load(String serverId) =>
      RowDataSource(client).loadDynamicSection(
        rowId: 'pluginDynamic:collections:$serverId:collection:box',
        section: 'collection',
        title: 'Trending Movies',
        serverId: serverId,
        additionalData: 'box',
      );

  List<String> ids(Iterable<int> films) => [for (final n in films) 'film$n'];

  test('a collection row leaves out a hidden library, asked once a day', () async {
    await setUpServer(hideCams: true);
    final row = await load('srv-hidden');

    expect(
      [for (final film in row.items) film.id],
      ids([0, 1, 2, 4, for (var n = 6; n < 20; n++) n]),
    );
    // 18 cards, and the 20 films the server hasn't sent yet.
    expect(row.totalCount, 18 + 20);
    expect(server.hiddenLookups, hasLength(1));

    await load('srv-hidden');
    expect(server.hiddenLookups, hasLength(1));
  });

  test('the next page follows on from the server\'s list', () async {
    await setUpServer(hideCams: true);
    final row = await load('srv-paged');
    server.pages.clear();
    final offset = HomeViewModel.collectionPagingOffset(row.items.length);

    final (items, total) = await RowDataSource(
      client,
    ).loadMore(row: row, serverId: 'srv-paged', offset: offset);

    expect(server.pages, [20]);
    expect(
      [for (final film in items.skip(row.items.length)) film.id],
      ids([for (var n = 21; n < 40; n++) n]),
    );
    expect(total, 40);
  });

  test('nothing is asked and nothing goes with no library hidden', () async {
    await setUpServer(hideCams: false);
    final row = await load('srv-open');

    expect(row.items, hasLength(14));
    expect(server.hiddenLookups, isEmpty);
    expect(server.pages, [0]);
  });

  test('a chart row carries the list\'s posters only when it shows them', () async {
    await setUpServer(hideCams: true);
    final list = [
      for (final n in [1, 3])
        AggregatedItem(
          id: '${1000 + n}',
          serverId: 'tmdb',
          rawData: {
            'Type': 'Movie',
            'PosterPath': '/poster$n.jpg',
            'ProviderIds': {'Tmdb': '${1000 + n}'},
          },
        ),
    ];
    final source = RowDataSource(client);

    final clean = await source.withLibraryCopies(
      'srv-chart',
      list,
      keepPosters: true,
    );
    expect(clean.single.id, 'film1');
    expect(clean.single.rawData[tmdbPosterKey], '/poster1.jpg');

    final plain = await source.withLibraryCopies('srv-chart', list);
    expect(plain.single.rawData, isNot(contains(tmdbPosterKey)));
  });

  test('a chart is only read as far as the row needs once it is known', () async {
    await setUpServer(hideCams: false);
    final list = [
      for (var n = 0; n < 40; n++)
        AggregatedItem(
          id: '${1000 + n}',
          serverId: 'tmdb',
          rawData: {
            'Type': 'Movie',
            'ProviderIds': {'Tmdb': '${1000 + n}'},
          },
        ),
    ];
    final source = RowDataSource(client);

    final first = await source.withLibraryCopies(
      'srv-start',
      list,
      startOnly: true,
    );
    expect(first, hasLength(39), reason: 'nothing is known yet');

    final next = await source.withLibraryCopies(
      'srv-start',
      list,
      startOnly: true,
    );
    expect(
      [for (final film in next) film.id],
      ids([0, 1, 2, 3, 4, for (var n = 6; n < 26; n++) n]),
    );

    expect(await source.withLibraryCopies('srv-start', list), hasLength(39));
  });

  test('a page starts after the whole pages the cards came from', () {
    expect(HomeViewModel.collectionPagingOffset(0), 20);
    expect(HomeViewModel.collectionPagingOffset(18), 20);
    expect(HomeViewModel.collectionPagingOffset(20), 20);
    expect(HomeViewModel.collectionPagingOffset(27), 40);
  });
}
