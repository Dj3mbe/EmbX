import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/models/home_row.dart';
import 'package:embx/data/repositories/multi_server_repository.dart';
import 'package:embx/data/services/custom_external_lists_service.dart';
import 'package:embx/data/services/home_row_cache_store.dart';
import 'package:embx/data/services/plugin_sync_service.dart';
import 'package:embx/data/services/row_data_source.dart';
import 'package:embx/data/viewmodels/media_bar_view_model.dart';
import 'package:embx/preference/home_section_config.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/home/home_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _MediaBar extends Mock implements MediaBarViewModel {}

class _MultiServer extends Mock implements MultiServerRepository {}

class _PluginSync extends Mock implements PluginSyncService {}

class _Lists extends Mock implements CustomExternalListsService {}

class _NoCache extends Mock implements HomeRowCacheStore {}

/// Answers every row with one film, and counts how often each was asked for.
class _Rows implements RowDataSource {
  final asked = <String, int>{};

  /// Rows that come back with nothing in them.
  final empty = <String>{};

  @override
  dynamic noSuchMethod(Invocation call) {
    if (call.memberName != #loadDynamicSection) return super.noSuchMethod(call);
    final id = call.namedArguments[#rowId] as String;
    final section = call.namedArguments[#section] as String;
    final times = asked.update(section, (n) => n + 1, ifAbsent: () => 1);
    return Future.value(
      HomeRow(
        id: id,
        title: section,
        rowType: HomeRowType.pluginDynamic,
        items: [
          if (!empty.contains(section))
            AggregatedItem(
              id: '$section-$times',
              serverId: 'server',
              rawData: const {'Type': 'Movie'},
            ),
        ],
      ),
    );
  }
}

const _server = 'http://server.test';

HomeSectionConfig _row(
  String name,
  HomeSectionPluginSource source,
  int order,
) => HomeSectionConfig.pluginDynamic(
  serverId: _server,
  pluginSection: name,
  pluginAdditionalData: '{"source":"$name"}',
  pluginDisplayText: name,
  pluginSource: source,
  order: order,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late UserPreferences prefs;
  late _Rows rows;
  late HomeViewModel home;

  setUpAll(
    () => registerFallbackValue(
      _row('fallback', HomeSectionPluginSource.custom, 0),
    ),
  );

  setUp(() async {
    await GetIt.instance.reset();
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    await prefs.set(UserPreferences.displayGenresRows, true);
    await prefs.setHomeSectionsConfig([
      _row('above', HomeSectionPluginSource.genres, 0),
      _row('mine', HomeSectionPluginSource.custom, 1),
      _row('below', HomeSectionPluginSource.genres, 2),
    ]);

    final lists = _Lists();
    when(() => lists.fetchCustomRow(any(), forceRefresh: true)).thenAnswer(
      (_) async => [
        ImdbExternalListItem(imdbId: 'tt1', title: 'Film', type: 'Movie'),
      ],
    );
    GetIt.instance
      ..registerSingleton<UserPreferences>(prefs)
      ..registerSingleton<PluginSyncService>(_PluginSync())
      ..registerSingleton<CustomExternalListsService>(lists);

    final client = _Client();
    when(() => client.baseUrl).thenReturn(_server);
    when(() => client.userId).thenReturn('user');
    final mediaBar = _MediaBar();
    when(() => mediaBar.load(force: any(named: 'force')))
        .thenAnswer((_) async {});
    final cache = _NoCache();
    when(() => cache.read(any())).thenAnswer((_) async => null);
    when(() => cache.write(any(), any())).thenAnswer((_) async {});
    rows = _Rows();
    home = HomeViewModel(
      dataSource: rows,
      prefs: prefs,
      client: client,
      mediaBarViewModel: mediaBar,
      multiServerRepo: _MultiServer(),
      cacheStore: cache,
      dailyRefreshDelay: const Duration(milliseconds: 50),
    );
  });

  tearDown(() => GetIt.instance.reset());

  List<String> shown() => [
    for (final row in home.rows)
      if (!row.isLoading) row.items.map((item) => item.id).join(),
  ];

  test('the daily refresh loads only the rows of outside lists', () async {
    await home.load();
    expect(shown(), ['above-1', 'mine-1', 'below-1']);

    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(shown(), ['above-1', 'mine-2', 'below-1']);
    expect(rows.asked, {'above': 1, 'mine': 2, 'below': 1});
  });

  test('a list that was empty comes back in its place', () async {
    rows.empty.add('mine');
    await home.load();
    expect(shown(), ['above-1', 'below-1']);

    rows.empty.clear();
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(shown(), ['above-1', 'mine-2', 'below-1']);
    expect(rows.asked, {'above': 1, 'mine': 2, 'below': 1});
  });

  test('a second start on the same day refreshes nothing', () async {
    await prefs.set(
      UserPreferences.lastExternalRowsRefreshTime,
      DateTime.now().millisecondsSinceEpoch,
    );

    await home.load();
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(rows.asked, {'above': 1, 'mine': 1, 'below': 1});
  });
}
