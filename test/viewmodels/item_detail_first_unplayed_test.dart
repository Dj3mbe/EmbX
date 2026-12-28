import 'package:embx/data/repositories/item_mutation_repository.dart';
import 'package:embx/data/repositories/mdblist_repository.dart';
import 'package:embx/data/repositories/tmdb_repository.dart';
import 'package:embx/data/services/plugin_sync_service.dart';
import 'package:embx/data/services/user_data_sync.dart';
import 'package:embx/data/viewmodels/item_detail_view_model.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _PluginSyncService extends Mock implements PluginSyncService {}

/// A show Emby has no next up for, with [specials] and [seasons] of two
/// episodes each.
class _Show implements ItemsApi {
  int specials = 0;
  List<int> seasons = const [1, 2];
  Set<int> watched = const {};
  final seasonsAsked = <String>[];

  Map<String, dynamic> _episode(int season, int number) => {
    'Id': 's${season}e$number',
    'Type': 'Episode',
    'SeriesId': 'show',
    'SeasonId': 's$season',
    'ParentIndexNumber': season,
    'IndexNumber': number,
    'UserData': {'Played': watched.contains(season)},
  };

  List<Map<String, dynamic>> get _specials => [
    for (var n = 1; n <= specials; n++) _episode(0, n),
  ];

  @override
  Future<Map<String, dynamic>> getItem(
    String itemId, {
    String? mediaSourceId,
    String? fields,
  }) async => itemId == 'show'
      ? {'Id': 'show', 'Type': 'Series'}
      : {
          'Id': itemId,
          'MediaSources': [
            {'Id': 'hd'},
            {'Id': '4k'},
          ],
        };

  @override
  Future<Map<String, dynamic>> getSeasons(
    String seriesId, {
    String? fields,
  }) async => {
    'Items': [
      for (final n in [if (specials > 0) 0, ...seasons])
        {
          'Id': 's$n',
          'Type': 'Season',
          'IndexNumber': n,
          'UserData': {'Played': watched.contains(n)},
        },
    ],
  };

  @override
  Future<Map<String, dynamic>> getEpisodes(
    String seriesId, {
    String? seasonId,
    String? fields,
  }) async {
    seasonsAsked.add(seasonId!);
    final season = int.parse(seasonId.substring(1));
    return {
      'Items': [
        // A special that aired in the season.
        _episode(0, 1),
        _episode(season, 1),
        _episode(season, 2),
      ],
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final nextUp = invocation.memberName == #getNextUp;
    if (!nextUp && invocation.memberName != #getItems) {
      return super.noSuchMethod(invocation);
    }
    if (nextUp ||
        '${invocation.namedArguments[#filters]}' != '[IsUnplayed]') {
      return Future<Map<String, dynamic>>.value({'Items': const []});
    }
    return Future<Map<String, dynamic>>.value({
      'Items': [
        ..._specials,
        for (final season in seasons)
          if (!watched.contains(season))
            for (final number in [1, 2]) _episode(season, number),
      ].take(invocation.namedArguments[#limit] as int).toList(),
    });
  }
}

/// Pages are kept per user, so each test gets its own.
int _user = 0;

void main() {
  late _Show show;
  late _Client client;

  setUp(() async {
    await GetIt.instance.reset();
    userDataSync.reset();
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    GetIt.instance
      ..registerSingleton<UserPreferences>(UserPreferences(store))
      ..registerSingleton<PluginSyncService>(_PluginSyncService());
    show = _Show();
    client = _Client();
    when(() => client.itemsApi).thenReturn(show);
    when(() => client.baseUrl).thenReturn('http://server');
    when(() => client.userId).thenReturn('first-unplayed-${++_user}');
  });

  tearDown(() async {
    userDataSync.reset();
    await GetIt.instance.reset();
  });

  Future<ItemDetailViewModel> open() async {
    final vm = ItemDetailViewModel(
      itemId: 'show',
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: MdbListRepository(client, TmdbRepository(client)),
      tmdbRepository: TmdbRepository(client),
    );
    addTearDown(vm.dispose);
    await vm.load();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return vm;
  }

  test('a new show with many specials starts on its first episode', () async {
    show.specials = 12;
    final vm = await open();
    expect(vm.playEpisode?.id, 's1e1');
    expect(vm.playEpisode?.mediaSources, hasLength(2));
    expect(vm.playSeason?.id, 's1');
    expect(show.seasonsAsked, ['s1']);
  });

  test('seasons already watched are passed over', () async {
    show
      ..specials = 3
      ..seasons = const [2, 1, 3]
      ..watched = const {1};
    final vm = await open();
    expect(vm.playEpisode?.id, 's2e1');
  });

  test('a show with a special or two asks for nothing more', () async {
    show.specials = 2;
    final vm = await open();
    expect(vm.playEpisode?.id, 's1e1');
    expect(show.seasonsAsked, isEmpty);
  });

  test('a finished show with specials left asks for nothing more', () async {
    show
      ..specials = 12
      ..watched = const {1, 2};
    final vm = await open();
    expect(vm.playEpisode, isNull);
    expect(show.seasonsAsked, isEmpty);
  });

  test('a show of nothing but specials is as it was', () async {
    show
      ..specials = 12
      ..seasons = const [];
    final vm = await open();
    expect(vm.playEpisode, isNull);
    expect(show.seasonsAsked, isEmpty);
  });
}
