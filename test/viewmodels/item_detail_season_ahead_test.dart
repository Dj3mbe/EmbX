import 'dart:async';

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

class _ItemsApi extends Mock implements ItemsApi {}

class _PluginSyncService extends Mock implements PluginSyncService {}

Map<String, dynamic> _episode(int season, int number, {bool played = false}) =>
    {
      'Id': 's${season}e$number',
      'Type': 'Episode',
      'SeriesId': 'show',
      'SeasonId': 's$season',
      'ParentIndexNumber': season,
      'IndexNumber': number,
      'UserData': {'Played': played},
    };

/// Pages are kept per user, so each test gets its own.
int _user = 0;

void main() {
  late _Client client;
  late _ItemsApi itemsApi;
  late int perSeason;
  late Completer<Map<String, dynamic>> whole;
  late List<String> seasonsAsked;

  setUp(() async {
    await GetIt.instance.reset();
    userDataSync.reset();
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    GetIt.instance
      ..registerSingleton<UserPreferences>(UserPreferences(store))
      ..registerSingleton<PluginSyncService>(_PluginSyncService());

    perSeason = 30;
    whole = Completer();
    seasonsAsked = [];
    client = _Client();
    itemsApi = _ItemsApi();
    when(() => client.itemsApi).thenReturn(itemsApi);
    when(() => client.baseUrl).thenReturn('http://server');
    when(() => client.userId).thenReturn('user-${++_user}');
    when(
      () => itemsApi.getItem('show', mediaSourceId: any(named: 'mediaSourceId')),
    ).thenAnswer((_) async => {'Id': 'show', 'Type': 'Series'});
    when(
      () => itemsApi.getSeasons('show', fields: any(named: 'fields')),
    ).thenAnswer(
      (_) async => {
        'Items': [
          for (final n in [1, 2, 3])
            {
              'Id': 's$n',
              'Type': 'Season',
              'IndexNumber': n,
              'ChildCount': perSeason,
            },
        ],
      },
    );
    when(
      () => itemsApi.getNextUp(
        seriesId: 'show',
        limit: 1,
        fields: any(named: 'fields'),
      ),
    ).thenAnswer((_) async => {'Items': [_episode(2, 2)]});
    when(
      () => itemsApi.getEpisodes('show', fields: any(named: 'fields')),
    ).thenAnswer((_) => whole.future);
    when(
      () => itemsApi.getEpisodes(
        'show',
        seasonId: any(named: 'seasonId', that: isNotNull),
        fields: any(named: 'fields'),
      ),
    ).thenAnswer((invocation) async {
      seasonsAsked.add(invocation.namedArguments[#seasonId] as String);
      return {
        'Items': [
          _episode(2, 1, played: true),
          // A special that aired in the season.
          _episode(0, 1),
          _episode(2, 2),
          _episode(2, 3),
        ],
      };
    });
  });

  tearDown(() async {
    userDataSync.reset();
    await GetIt.instance.reset();
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 100));

  Future<ItemDetailViewModel> open({bool seasonFirst = true}) async {
    final vm = ItemDetailViewModel(
      itemId: 'show',
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: MdbListRepository(client, TmdbRepository(client)),
      tmdbRepository: TmdbRepository(client),
    );
    addTearDown(vm.dispose);
    await vm.load();
    unawaited(vm.loadAllSeriesEpisodes(seasonFirst: seasonFirst));
    await settle();
    return vm;
  }

  test('a long show has the season up next before the whole list', () async {
    final vm = await open();
    expect(seasonsAsked, ['s2']);
    expect([for (final e in vm.seasonAhead) e.id], ['s2e1', 's2e2', 's2e3']);
    expect(vm.seriesEpisodes, isEmpty);
    expect(vm.seriesEpisodesLoaded, isFalse);

    whole.complete({
      'Items': [_episode(1, 1), _episode(2, 1, played: true), _episode(2, 2)],
    });
    await settle();
    expect(vm.seasonAhead, isEmpty);
    expect([for (final e in vm.seriesEpisodes) e.id], ['s1e1', 's2e1', 's2e2']);
  });

  test('a mark made meanwhile outlives an older whole list', () async {
    final vm = await open();
    userDataSync.publish('s2e2', {'Played': true, 'PlaybackPositionTicks': 0});
    expect(vm.seasonAhead[1].isPlayed, isTrue);

    whole.complete({
      'Items': [_episode(1, 1), _episode(2, 2)],
    });
    await settle();
    expect(vm.seriesEpisodes.last.isPlayed, isTrue);
  });

  test('a short show asks for its whole list only', () async {
    perSeason = 8;
    final vm = await open();
    expect(seasonsAsked, isEmpty);
    expect(vm.seasonAhead, isEmpty);
  });

  test('a page that doesn\'t ask for it gets the whole list only', () async {
    final vm = await open(seasonFirst: false);
    expect(seasonsAsked, isEmpty);
    expect(vm.seasonAhead, isEmpty);
  });

  test('leaving the page stops what it still waits for', () async {
    final scopes = <RequestScope?>[];
    when(
      () => itemsApi.getItem('show', mediaSourceId: any(named: 'mediaSourceId')),
    ).thenAnswer((_) async {
      scopes.add(currentRequestScope);
      return {'Id': 'show', 'Type': 'Series'};
    });
    when(
      () => itemsApi.getEpisodes('show', fields: any(named: 'fields')),
    ).thenAnswer((_) {
      scopes.add(currentRequestScope);
      return whole.future;
    });
    final vm = ItemDetailViewModel(
      itemId: 'show',
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: MdbListRepository(client, TmdbRepository(client)),
      tmdbRepository: TmdbRepository(client),
    );
    await vm.load();
    unawaited(vm.loadAllSeriesEpisodes());
    await settle();
    expect(scopes, hasLength(2));
    expect(scopes.every((s) => s!.stopsRunning && !s.isClosed), isTrue);

    var told = 0;
    vm.addListener(() => told++);
    vm.dispose();
    expect(scopes.every((s) => s!.isClosed), isTrue);
    whole.completeError(Exception('stopped'));
    await settle();
    expect(told, 0);
    expect(vm.state, ItemDetailState.ready);
  });
}
