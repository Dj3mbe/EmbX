import 'dart:ui';

import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/repositories/item_mutation_repository.dart';
import 'package:embx/data/repositories/mdblist_repository.dart';
import 'package:embx/data/repositories/tmdb_repository.dart';
import 'package:embx/data/services/media_server_client_factory.dart';
import 'package:embx/data/services/plugin_sync_service.dart';
import 'package:embx/data/viewmodels/item_detail_view_model.dart';
import 'package:embx/playback/pc_auto_version.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/navigation/playback_launcher.dart';
import 'package:embx/ui/screens/detail/item_detail_screen.dart';
import 'package:embx/util/pc_monitor.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _Clients extends Mock implements MediaServerClientFactory {}

class _PluginSyncService extends Mock implements PluginSyncService {}

Map<String, dynamic> _file(String id, int width, int height, [int? bitrate]) =>
    {
      'Id': id,
      'Bitrate': ?bitrate,
      'MediaStreams': [
        {'Type': 'Video', 'Width': width, 'Height': height},
        {'Type': 'Audio', 'Index': 1, 'Language': 'eng', 'IsDefault': true},
      ],
    };

final _uhd = _file('uhd', 3840, 2076);
final _hd = _file('hd', 1920, 1036);

var _test = 0;

/// Films of this test's own, since a page seen before opens on what it held.
String _own(String id) => '$id-$_test';

Map<String, dynamic> _film(String id, List<Map<String, dynamic>> files) => {
  'Id': _own(id),
  'Type': 'Movie',
  'Name': 'A film',
  'ProviderIds': {'Tmdb': '767'},
  'MediaSources': files,
};

/// A 4K library and an HD one that hold the same film as separate items.
class _Items implements ItemsApi {
  _Items(this.films);

  final Map<String, Map<String, dynamic>> films;
  int searches = 0;

  @override
  Object? noSuchMethod(Invocation call) {
    switch (call.memberName) {
      case #getItem:
        final film = films[call.positionalArguments.first];
        return film == null
            ? Future<Map<String, dynamic>>.error('no answer')
            : Future<Map<String, dynamic>>.value(film);
      case #getItems:
        if (call.namedArguments[#anyProviderIdEquals] != null) searches++;
        return Future<Map<String, dynamic>>.value({
          'Items': films.values.toList(),
        });
      case #getSpecialFeatures || #getAdditionalParts || #getLocalTrailers:
        return Future<List<Map<String, dynamic>>>.value(const []);
    }
    return Future<Map<String, dynamic>>.error('no answer');
  }
}

void main() {
  const fullHd = Size(1920, 1080);
  const fourK = Size(3840, 2160);

  late UserPreferences prefs;
  late _Client client;

  void onPc({Size? monitor = fullHd}) {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    PlatformDetection.setTvMode(true);
    PcAutoVersion.monitorSize = () => monitor;
  }

  setUp(() async {
    _test++;
    TestWidgetsFlutterBinding.ensureInitialized();
    await GetIt.instance.reset();
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    client = _Client();
    when(() => client.baseUrl).thenReturn('srv');
    final clients = _Clients();
    when(() => clients.getClientIfExists(any())).thenReturn(client);
    GetIt.instance
      ..registerSingleton<UserPreferences>(prefs)
      ..registerSingleton<MediaServerClient>(client)
      ..registerSingleton<MediaServerClientFactory>(clients)
      ..registerSingleton<PluginSyncService>(_PluginSyncService());
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    PcAutoVersion.monitorSize = pcMonitorSize;
    PlatformDetection.setTvMode(false);
    PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic);
    await GetIt.instance.reset();
  });

  Future<(ItemDetailViewModel, _Items)> page(
    List<Map<String, dynamic>> films,
  ) async {
    final items = _Items({for (final film in films) film['Id'] as String: film});
    when(() => client.itemsApi).thenReturn(items);
    final tmdb = TmdbRepository(client);
    final vm = ItemDetailViewModel(
      itemId: films.first['Id'] as String,
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: MdbListRepository(client, tmdb),
      tmdbRepository: tmdb,
    );
    addTearDown(vm.dispose);
    await vm.load();
    await vm.otherCopiesLookup;
    return (vm, items);
  }

  Future<PlayOtherVersionException?> play(
    ItemDetailViewModel vm, {
    String? source,
    Duration from = Duration.zero,
  }) async {
    try {
      await playFittingVersion(
        vm,
        vm.item!,
        mediaSourceId: source,
        startPosition: from,
      );
    } on PlayOtherVersionException catch (other) {
      return other;
    }
    return null;
  }

  group('Auto passes over 4K', () {
    test('on a monitor that is smaller', () {
      onPc();
      expect(PcAutoVersion.avoids4k, isTrue);
      onPc(monitor: const Size(2560, 1600));
      expect(PcAutoVersion.avoids4k, isTrue);
      onPc(monitor: const Size(3440, 1440));
      expect(PcAutoVersion.avoids4k, isTrue);
    });

    test('not on a 4K one, upright or not, or one Windows says nothing of', () {
      onPc(monitor: fourK);
      expect(PcAutoVersion.avoids4k, isFalse);
      onPc(monitor: fourK.flipped);
      expect(PcAutoVersion.avoids4k, isFalse);
      onPc(monitor: null);
      expect(PcAutoVersion.avoids4k, isFalse);
    });

    test('not when Settings names a resolution', () async {
      onPc();
      await prefs.set(
        UserPreferences.maxVideoResolution,
        MaxVideoResolution.res2160p,
      );
      expect(PcAutoVersion.avoids4k, isFalse);
    });

    test('never on a TV or a phone', () {
      onPc();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(PcAutoVersion.avoids4k, isFalse);
      PlatformDetection.setTvMode(false);
      PlatformDetection.setInterfaceLayout(InterfaceLayout.phone);
      expect(PcAutoVersion.avoids4k, isFalse);
    });
  });

  test('the best copy under 4K is the largest, then the least squeezed', () {
    final small = _file('small', 1280, 720);
    final rich = _file('rich', 1920, 1036, 20);
    final thin = _file('thin', 1920, 1036, 5);
    String? best(List<Map<String, dynamic>> files) =>
        PcAutoVersion.bestUnder4k(files)?['Id'] as String?;
    expect(best([_uhd, small, thin, rich]), 'rich');
    expect(best([_uhd, small]), 'small');
    expect(best([_uhd, {'Id': 'unknown'}]), isNull);
  });

  group("a film's page", () {
    test('is on the HD file of an item with both', () async {
      onPc();
      final (vm, items) = await page([
        _film('film', [_uhd, _hd]),
      ]);
      expect(vm.pcSourceId('uhd'), 'hd');
      expect(items.searches, 0);
      expect(await play(vm, source: 'hd'), isNull);
    });

    test("is on the other library's HD copy, and plays that", () async {
      onPc();
      final (vm, items) = await page([
        _film('4k', [_uhd]),
        _film('1080', [_hd]),
      ]);
      expect(vm.pcSourceId('uhd'), 'hd');
      expect(vm.crossSource('hd')?['Id'], 'hd');
      expect(items.searches, 1);

      final other = await play(
        vm,
        source: 'hd',
        from: const Duration(minutes: 9),
      );
      expect(other?.mediaSourceId, 'hd');
      expect((other?.queue.single as AggregatedItem).id, _own('1080'));
      expect(other?.startPosition, const Duration(minutes: 9));
      expect(items.searches, 1);
    });

    test('stays on 4K when that is the only copy', () async {
      onPc();
      final (vm, _) = await page([
        _film('4k', [_uhd]),
      ]);
      expect(vm.pcSourceId('uhd'), 'uhd');
      expect(await play(vm, source: 'uhd'), isNull);
    });

    test('stays on 4K once it is picked', () async {
      onPc();
      final (vm, _) = await page([
        _film('4k', [_uhd]),
        _film('1080', [_hd]),
      ]);
      vm.pickedMediaSourceId = 'uhd';
      expect(vm.pcSourceId('uhd'), 'uhd');
      expect(await play(vm, source: 'uhd'), isNull);
    });

    test('stays on 4K on a 4K monitor, without a lookup', () async {
      onPc(monitor: fourK);
      final (vm, items) = await page([
        _film('4k', [_uhd]),
        _film('1080', [_hd]),
      ]);
      expect(vm.pcSourceId('uhd'), 'uhd');
      expect(items.searches, 0);
      expect(await play(vm, source: 'uhd'), isNull);
    });

    test('looks for nothing on a TV', () async {
      onPc();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final (vm, items) = await page([
        _film('4k', [_uhd]),
        _film('1080', [_hd]),
      ]);
      expect(vm.crossLibraryCopies, isEmpty);
      expect(items.searches, 0);
      expect(await play(vm, source: 'uhd'), isNull);
    });
  });
}
