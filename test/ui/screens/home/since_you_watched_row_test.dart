import 'package:embx/preference/phone_fixed_settings.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/models/home_row.dart';
import 'package:embx/data/repositories/multi_server_repository.dart';
import 'package:embx/data/services/row_data_source.dart';
import 'package:embx/data/services/user_data_sync.dart';
import 'package:embx/data/viewmodels/media_bar_view_model.dart';
import 'package:embx/preference/preference_constants.dart';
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

Map<String, dynamic> _film(String id) => {
  'Id': id,
  'Name': id,
  'Type': 'Movie',
};

/// One film watched, and [similar] more like it.
class _Items implements ItemsApi {
  _Items(this.similar);

  final int similar;
  var requests = 0;

  @override
  Object? noSuchMethod(Invocation call) {
    requests++;
    final films = call.memberName == #getSimilarItems
        ? [for (var i = 0; i < similar; i++) _film('film$i')]
        : [_film('watched')];
    return Future<Map<String, dynamic>>.value({
      'Items': films,
      'TotalRecordCount': films.length,
    });
  }
}

void main() {
  // The phone itself ignores these older looks.
  setUp(() => PhoneFixedSettings.enabled = false);
  tearDown(() => PhoneFixedSettings.enabled = true);

  TestWidgetsFlutterBinding.ensureInitialized();

  late UserPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    await prefs.set(
      UserPreferences.sinceYouWatchedSource,
      SinceYouWatchedSource.server,
    );
    GetIt.instance.registerSingleton<UserPreferences>(prefs);
  });

  tearDown(() async {
    userDataSync.reset();
    RowDataSource.clearRecommendationCache();
    await GetIt.instance.reset();
  });

  // Each account has its own saved rows, so each test takes one.
  ({HomeViewModel home, RowDataSource source}) homeOf(
    String account,
    _Items items,
  ) {
    final client = _Client();
    when(() => client.itemsApi).thenReturn(items);
    when(() => client.baseUrl).thenReturn('srv');
    when(() => client.userId).thenReturn(account);
    final source = RowDataSource(client);
    return (
      source: source,
      home: HomeViewModel(
        dataSource: source,
        prefs: prefs,
        client: client,
        mediaBarViewModel: _MediaBar(),
        multiServerRepo: _MultiServer(),
      ),
    );
  }

  test('the row stops at 20 and Explore all holds the saved list', () async {
    final items = _Items(100);
    final (:home, :source) = homeOf('long', items);

    final row = await source.loadSinceYouWatchedRow('srv', 1);
    expect(row.title, 'Since you watched "watched"');
    expect(row.items, hasLength(20));
    expect(row.canGrow, isFalse);
    expect(row.offersExploreAll, isTrue);

    final asked = items.requests;
    final full = await home.loadFullRow(row);
    expect(full, hasLength(45));
    expect(
      full.take(20).map((film) => film.id),
      row.items.map((film) => film.id),
    );
    expect(items.requests, asked);
  });

  test('the next start brings the same list back', () async {
    final items = _Items(100);
    final first = homeOf('again', items);
    await first.source.loadSinceYouWatchedRow('srv', 1);
    final asked = items.requests;
    RowDataSource.clearRecommendationCache();

    final next = homeOf('again', items);
    // Home's own saved row, before its section has loaded.
    final shown = HomeRow(
      id: 'sinceYouWatched1',
      title: 'Since you watched "watched"',
      rowType: HomeRowType.latestMedia,
      items: [
        for (var i = 0; i < 20; i++)
          AggregatedItem(id: 'film$i', serverId: 'srv', rawData: _film('film$i')),
      ],
      totalCount: 45,
    );
    expect(shown.offersExploreAll, isTrue);
    expect(await next.home.loadFullRow(shown), hasLength(45));

    final row = await next.source.loadSinceYouWatchedRow('srv', 1);
    expect(row.items, hasLength(20));
    expect(row.totalCount, 45);
    expect(items.requests, asked);
  });

  test('a title watched since then shows its tick', () async {
    final (:home, :source) = homeOf('ticks', _Items(30));
    final row = await source.loadSinceYouWatchedRow('srv', 1);
    userDataSync.publish('film25', {'Played': true});

    final full = await home.loadFullRow(row);
    expect(full[25].isPlayed, isTrue);
    expect(full[24].isPlayed, isFalse);
  });

  test('a row that shows its whole list has no card', () async {
    final (home: _, :source) = homeOf('short', _Items(20));
    final row = await source.loadSinceYouWatchedRow('srv', 1);
    expect(row.items, hasLength(20));
    expect(row.offersExploreAll, isFalse);
  });
}
