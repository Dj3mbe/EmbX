import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/data/repositories/item_mutation_repository.dart';
import 'package:embx/data/repositories/mdblist_repository.dart';
import 'package:embx/data/repositories/tmdb_repository.dart';
import 'package:embx/data/services/plugin_sync_service.dart';
import 'package:embx/data/services/user_data_sync.dart';
import 'package:embx/data/viewmodels/item_detail_view_model.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _ItemsApi extends Mock implements ItemsApi {}

class _PluginSyncService extends Mock implements PluginSyncService {}

Map<String, dynamic> _episode(String id, int index) => {
  'Id': id,
  'Type': 'Episode',
  'SeriesId': 'show',
  'ParentIndexNumber': 1,
  'IndexNumber': index,
};

void main() {
  late _Client client;
  late _ItemsApi itemsApi;
  late Future<Map<String, dynamic>> Function() item;

  setUp(() async {
    await GetIt.instance.reset();
    userDataSync.reset();
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    GetIt.instance.registerSingleton<UserPreferences>(UserPreferences(store));
    GetIt.instance.registerSingleton<PluginSyncService>(_PluginSyncService());

    client = _Client();
    itemsApi = _ItemsApi();
    when(() => client.itemsApi).thenReturn(itemsApi);
    when(() => client.baseUrl).thenReturn('http://server');
    when(
      () => itemsApi.getItem(
        any(),
        mediaSourceId: any(named: 'mediaSourceId'),
      ),
    ).thenAnswer((_) => item());
  });

  tearDown(() async {
    userDataSync.reset();
    await GetIt.instance.reset();
  });

  Map<String, dynamic> movie(int ticks) => {
    'Id': 'movie',
    'Type': 'Movie',
    'UserData': {'PlaybackPositionTicks': ticks},
  };

  Future<ItemDetailViewModel> open(String id) async {
    final vm = ItemDetailViewModel(
      itemId: id,
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: MdbListRepository(client, TmdbRepository(client)),
      tmdbRepository: TmdbRepository(client),
    );
    addTearDown(vm.dispose);
    await vm.load();
    await pumpEventQueue();
    return vm;
  }

  test('a page stays up behind a return from the player', () async {
    item = () async => movie(0);
    final vm = await open('movie');
    final states = <ItemDetailState>{};
    vm.addListener(() => states.add(vm.state));

    final answer = Completer<Map<String, dynamic>>();
    item = () => answer.future;
    unawaited(vm.load(keepPage: true));
    expect(vm.state, ItemDetailState.ready);
    expect(vm.refreshing, isNotNull);

    answer.complete(movie(50));
    await vm.refreshing;
    expect(vm.item?.playbackPositionTicks, 50);
    expect(vm.refreshing, isNull);
    expect(states, {ItemDetailState.ready});
  });

  test('it stays up when the server can\'t be reached', () async {
    item = () async => movie(0);
    final vm = await open('movie');

    item = () async => throw Exception('connection dropped');
    await vm.load(keepPage: true);
    expect(vm.state, ItemDetailState.ready);
    expect(vm.item?.id, 'movie');
    expect(vm.refreshing, isNull);
  });

  test('any other reload still starts over', () async {
    item = () async => movie(0);
    final vm = await open('movie');

    final answer = Completer<Map<String, dynamic>>();
    item = () => answer.future;
    unawaited(vm.load());
    expect(vm.state, ItemDetailState.loading);
    answer.completeError(Exception('connection dropped'));
    await pumpEventQueue();
    expect(vm.state, ItemDetailState.error);
  });

  test('a show is refreshed once Play is on the next episode', () async {
    item = () async => {'Id': 'show', 'Type': 'Series'};
    var nextUp = _episode('e3', 3);
    when(
      () => itemsApi.getNextUp(
        seriesId: 'show',
        limit: 1,
        fields: any(named: 'fields'),
      ),
    ).thenAnswer((_) async => {
      'Items': [nextUp],
    });
    final vm = await open('show');
    expect(vm.playEpisode?.id, 'e3');

    nextUp = _episode('e4', 4);
    unawaited(vm.load(keepPage: true));
    expect(vm.playEpisode?.id, 'e3');
    await vm.refreshing;
    expect(vm.playEpisode?.id, 'e4');
  });
}
