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

void main() {
  late _Client client;
  late _ItemsApi itemsApi;

  setUp(() async {
    await GetIt.instance.reset();
    userDataSync.reset();
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    GetIt.instance.registerSingleton<UserPreferences>(UserPreferences(store));
    final pluginSync = _PluginSyncService();
    GetIt.instance.registerSingleton<PluginSyncService>(pluginSync);

    client = _Client();
    itemsApi = _ItemsApi();
    when(() => client.itemsApi).thenReturn(itemsApi);
    when(() => client.baseUrl).thenReturn('http://server');
    when(
      () => itemsApi.getItem(
        any(),
        mediaSourceId: any(named: 'mediaSourceId'),
      ),
    ).thenAnswer((_) async => {'Id': 'series-1', 'Type': 'Series'});
  });

  tearDown(() async {
    userDataSync.reset();
    await GetIt.instance.reset();
  });

  void answerNextUp(Future<Map<String, dynamic>> Function() answer) {
    when(
      () => itemsApi.getNextUp(
        seriesId: any(named: 'seriesId'),
        limit: 1,
        fields: any(named: 'fields'),
      ),
    ).thenAnswer((_) => answer());
  }

  Future<ItemDetailViewModel> loadSeries([String id = 'series-1']) async {
    final vm = ItemDetailViewModel(
      itemId: id,
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: MdbListRepository(client, TmdbRepository(client)),
      tmdbRepository: TmdbRepository(client),
    );
    addTearDown(vm.dispose);
    await vm.load();
    return vm;
  }

  test('the action row shows once its wait runs out', () async {
    // Next Up never answers, like a server that's slow to.
    answerNextUp(() => Completer<Map<String, dynamic>>().future);
    final vm = await loadSeries();
    expect(vm.actionsSettled, isFalse);

    await Future<void>.delayed(
      ItemDetailViewModel.showWaitCap + const Duration(milliseconds: 100),
    );

    expect(vm.actionsSettled, isTrue);
  });

  test('a series waits for its seasons, which decide Shuffle', () async {
    answerNextUp(() async => {'Items': <dynamic>[]});
    final seasons = Completer<Map<String, dynamic>>();
    when(
      () => itemsApi.getSeasons('series-2', fields: any(named: 'fields')),
    ).thenAnswer((_) => seasons.future);
    // The first show's page is kept, so it would open complete.
    final vm = await loadSeries('series-2');
    await pumpEventQueue();
    expect(vm.actionsSettled, isFalse);

    seasons.complete({'Items': <dynamic>[]});
    await pumpEventQueue();

    expect(vm.actionsSettled, isTrue);
  });
}
