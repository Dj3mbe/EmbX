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

class _PluginSync extends Mock implements PluginSyncService {}

/// A film, the collections the server lists it in, and which were read.
class _ItemsApi extends Fake implements ItemsApi {
  Map<String, String> filmIds = {'Tmdb': '100'};

  /// The TMDB id of each collection, or null for a list of the server's own.
  Map<String, String?> collections = {};
  final films = <String, List<String>>{};
  final read = <String>[];

  @override
  Future<Map<String, dynamic>> getItem(
    String itemId, {
    String? fields,
    String? mediaSourceId,
  }) async => {
    'Id': itemId,
    'Name': itemId,
    'Type': 'Movie',
    'ProviderIds': filmIds,
  };

  @override
  Future<List<Map<String, dynamic>>> getAncestors(String itemId) async =>
      const [];

  @override
  Future<List<Map<String, dynamic>>?> getCollectionsContaining(
    String itemId, {
    String? fields,
  }) async => [
    for (final MapEntry(:key, :value) in collections.entries)
      {
        'Id': key,
        'Name': key,
        'Type': 'BoxSet',
        if (value != null) 'ProviderIds': {'Tmdb': value},
      },
  ];

  @override
  dynamic noSuchMethod(Invocation call) {
    if (call.memberName != #getItems) return super.noSuchMethod(call);
    final id = call.namedArguments[#parentId] as String?;
    if (!films.containsKey(id)) {
      return Future.value(<String, dynamic>{'Items': const []});
    }
    read.add(id!);
    return Future.value(<String, dynamic>{
      'Items': [
        for (final film in films[id]!)
          {'Id': film, 'Name': film, 'Type': 'Movie'},
      ],
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Client client;
  late _ItemsApi api;

  setUp(() async {
    await GetIt.instance.reset();
    userDataSync.reset();
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    GetIt.instance
      ..registerSingleton<UserPreferences>(UserPreferences(store))
      ..registerSingleton<PluginSyncService>(_PluginSync());
    client = _Client();
    api = _ItemsApi();
    when(() => client.itemsApi).thenReturn(api);
    when(() => client.baseUrl).thenReturn('http://server');
  });

  tearDown(() async {
    userDataSync.reset();
    await GetIt.instance.reset();
  });

  Future<ItemDetailViewModel> open(String id) async {
    final tmdb = TmdbRepository(client);
    final vm = ItemDetailViewModel(
      itemId: id,
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: MdbListRepository(client, tmdb),
      tmdbRepository: tmdb,
    );
    await vm.load();
    await vm.loadParentCollections(scanAll: false, contents: false);
    return vm;
  }

  String? series(ItemDetailViewModel vm) =>
      filmSeriesOf(vm.item!, vm.parentCollections)?.id;
  List<String> names(ItemDetailViewModel vm) => [
    for (final collection in vm.parentCollections) collection.name,
  ];

  group("a film's collections", () {
    test("only the one TMDB names for it is read", () async {
      api
        ..filmIds = {'Tmdb': '100', 'TmdbCollection': '7'}
        ..collections = {'Trending': null, 'Studio': '9', 'Saga': '7'}
        ..films.addAll({
          'Trending': ['one', 'x', 'y'],
          'Studio': ['one', 'x'],
          'Saga': ['one', 'two', 'three'],
        });

      final vm = await open('one');
      addTearDown(vm.dispose);

      expect(api.read, ['Saga']);
      expect(series(vm), 'Saga');
      expect(names(vm), ['Trending', 'Studio', 'Saga']);
    });

    test('without that, the smallest TMDB one is its series', () async {
      api
        ..collections = {'Trending': null, 'Studio': '9', 'Saga': '7'}
        ..films.addAll({
          'Trending': ['one', 'x'],
          'Studio': ['one', 'x', 'y', 'z'],
          'Saga': ['one', 'two'],
        });

      final vm = await open('one');
      addTearDown(vm.dispose);

      expect(api.read, unorderedEquals(['Studio', 'Saga']));
      expect(series(vm), 'Saga');
    });

    test('its own holding it alone leaves the row to another', () async {
      api
        ..filmIds = {'Tmdb': '100', 'TmdbCollection': '7'}
        ..collections = {'Saga': '7', 'Studio': '9'}
        ..films.addAll({
          'Saga': ['one'],
          'Studio': ['one', 'x'],
        });

      final vm = await open('one');
      addTearDown(vm.dispose);

      expect(api.read, ['Saga', 'Studio']);
      expect(series(vm), 'Studio');
      expect(names(vm), ['Saga', 'Studio']);
    });

    test("lists of the server's own are named without being read", () async {
      api
        ..collections = {'Trending': null, 'Top 500': null}
        ..films.addAll({
          'Trending': ['one', 'x'],
          'Top 500': ['one', 'y'],
        });

      final vm = await open('one');
      addTearDown(vm.dispose);

      expect(api.read, isEmpty);
      expect(series(vm), isNull);
      expect(names(vm), ['Trending', 'Top 500']);
    });
  });
}
