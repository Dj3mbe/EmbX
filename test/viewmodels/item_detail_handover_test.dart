import 'dart:async';

import 'package:embx/data/repositories/item_mutation_repository.dart';
import 'package:embx/data/repositories/mdblist_repository.dart';
import 'package:embx/data/repositories/tmdb_repository.dart';
import 'package:embx/data/services/blocked_content_gate.dart';
import 'package:embx/data/services/plugin_sync_service.dart';
import 'package:embx/data/services/title_handover.dart';
import 'package:embx/data/services/user_data_sync.dart';
import 'package:embx/data/utils/blocked_ratings.dart';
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

void main() {
  late _Client client;
  late _ItemsApi itemsApi;
  late UserPreferences prefs;
  late List<Completer<Map<String, dynamic>>> asked;
  var film = 0;

  setUp(() async {
    await GetIt.instance.reset();
    userDataSync.reset();
    resetParentalFilterCache();
    TitleHandover.clear();
    TitleHandover.clock = DateTime.now;
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    GetIt.instance.registerSingleton<UserPreferences>(prefs);
    GetIt.instance.registerSingleton<PluginSyncService>(_PluginSyncService());

    client = _Client();
    itemsApi = _ItemsApi();
    asked = [];
    // A page left is kept, so each test opens a film of its own.
    film++;
    when(() => client.itemsApi).thenReturn(itemsApi);
    when(() => client.baseUrl).thenReturn('http://server');
    when(() => client.userId).thenReturn('viewer');
    when(
      () => itemsApi.getItem(
        any(),
        mediaSourceId: any(named: 'mediaSourceId'),
      ),
    ).thenAnswer((_) {
      final answer = Completer<Map<String, dynamic>>();
      asked.add(answer);
      return answer.future;
    });
    GetIt.instance.registerSingleton<BlockedContentGate>(
      BlockedContentGate(client, prefs),
    );
  });

  tearDown(() async {
    userDataSync.reset();
    resetParentalFilterCache();
    TitleHandover.clock = DateTime.now;
    await GetIt.instance.reset();
  });

  Map<String, dynamic> movie({int ticks = 0, String? rating}) => {
    'Id': 'film$film',
    'Type': 'Movie',
    'OfficialRating': ?rating,
    'UserData': {'PlaybackPositionTicks': ticks},
    'MediaSources': [
      {'Id': 'file'},
    ],
  };

  void homeRead(Map<String, dynamic> raw, {String user = 'viewer'}) =>
      TitleHandover.give(
        userId: user,
        serverId: 'srv',
        itemId: 'film$film',
        raw: raw,
      );

  ItemDetailViewModel page() {
    final vm = ItemDetailViewModel(
      itemId: 'film$film',
      serverId: 'srv',
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: MdbListRepository(client, TmdbRepository(client)),
      tmdbRepository: TmdbRepository(client),
    );
    addTearDown(vm.dispose);
    return vm;
  }

  test('the page opens on what Home read, ready to press', () async {
    homeRead(movie(ticks: 10));
    final vm = page();
    unawaited(vm.load());

    expect(vm.state, ItemDetailState.ready);
    expect(vm.isCardCopy, isFalse);
    expect(vm.item?.mediaSources, hasLength(1));
    expect(asked, hasLength(1));
    expect(vm.refreshing, isNotNull);

    asked.single.complete(movie(ticks: 50));
    await vm.refreshing;
    expect(vm.item?.playbackPositionTicks, 50);
    expect(vm.refreshing, isNull);
  });

  test('its buttons settle before the server has answered again', () async {
    homeRead(movie());
    final vm = page();
    unawaited(vm.load());

    await Future<void>.delayed(
      ItemDetailViewModel.actionsWaitCap + const Duration(milliseconds: 100),
    );
    expect(vm.actionsSettled, isTrue);
    expect(asked.single.isCompleted, isFalse);
  });

  test('it stays up when the server can\'t be reached', () async {
    homeRead(movie());
    final vm = page();
    final loading = vm.load();
    asked.single.completeError(Exception('connection dropped'));
    await loading;

    expect(vm.state, ItemDetailState.ready);
    expect(vm.item?.id, 'film$film');
    expect(vm.refreshing, isNull);
  });

  test('an old answer is not used', () async {
    final read = DateTime(2026, 12, 27, 20);
    TitleHandover.clock = () => read;
    homeRead(movie());
    TitleHandover.clock = () => read.add(const Duration(seconds: 61));
    final vm = page();
    unawaited(vm.load());

    expect(vm.state, ItemDetailState.loading);
  });

  test('nor is one read for somebody else', () async {
    homeRead(movie(), user: 'other');
    final vm = page();
    unawaited(vm.load());

    expect(vm.state, ItemDetailState.loading);
  });

  test('a blocked title never opens on it', () async {
    await prefs.set(UserPreferences.blockedParentalRatings, 'TV-MA');
    homeRead(movie(rating: 'TV-MA'));
    final vm = page();
    final loading = vm.load();
    expect(vm.state, ItemDetailState.loading);

    asked.single.complete(movie(rating: 'TV-MA'));
    await loading;
    expect(vm.state, ItemDetailState.blocked);
  });

  test('an unrated title waits for the server while ratings are blocked', () async {
    await prefs.set(UserPreferences.blockedParentalRatings, 'TV-MA');
    homeRead(movie());
    final vm = page();
    unawaited(vm.load());

    expect(vm.state, ItemDetailState.loading);
  });

  test('a version picked meanwhile is not put back', () async {
    homeRead(movie());
    final vm = page();
    unawaited(vm.load());
    unawaited(vm.load(mediaSourceId: 'other', keepPage: true));
    expect(asked, hasLength(2));

    asked.last.complete({
      ...movie(),
      'MediaSources': [
        {'Id': 'other'},
      ],
    });
    await pumpEventQueue();
    asked.first.complete(movie());
    await pumpEventQueue();

    expect(vm.item?.mediaSources.single['Id'], 'other');
  });
}
