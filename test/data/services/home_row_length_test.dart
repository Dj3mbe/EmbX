import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/models/home_row.dart';
import 'package:embx/data/services/row_data_source.dart';
import 'package:flutter_test/flutter_test.dart';

HomeRow _row(String id, HomeRowType type, int count, {int? total}) => HomeRow(
  id: id,
  title: id,
  rowType: type,
  items: [
    for (var i = 0; i < count; i++)
      AggregatedItem(id: '$i', serverId: 'srv', rawData: const {}),
  ],
  totalCount: total ?? count,
);

void main() {
  const library = 'pluginDynamic:library:*:latest:7756';
  const released = 'pluginDynamic:library:*:released:4';
  const pinned = 'pluginDynamic:collections:*:collection:7374196';

  test('each kind of row opens its own page', () {
    HomeRowPage? pageOf(String id, HomeRowType type) => _row(id, type, 1).page;

    expect(pageOf('resume', HomeRowType.resume), HomeRowPage.titles);
    expect(
      pageOf('tmdb_trending_tv_daily', HomeRowType.pluginDynamic),
      HomeRowPage.titles,
    );
    expect(pageOf(library, HomeRowType.latestMedia), HomeRowPage.titles);
    expect(
      pageOf('sinceYouWatched1', HomeRowType.latestMedia),
      HomeRowPage.titles,
    );
    expect(pageOf(pinned, HomeRowType.collections), HomeRowPage.collection);
    expect(
      pageOf('collections', HomeRowType.collections),
      HomeRowPage.collections,
    );
    for (final (id, type) in const [
      ('libraryTiles', HomeRowType.libraryTiles),
      ('rewatch', HomeRowType.latestMedia),
      ('mergedtype_latest_movies', HomeRowType.latestMedia),
      ('genres', HomeRowType.genres),
    ]) {
      expect(pageOf(id, type), isNull, reason: id);
    }
  });

  test('a library row knows its library and list', () {
    final latest = homeRowSource(_row(library, HomeRowType.latestMedia, 1))!;
    expect((latest.id, latest.isReleased), ('7756', false));
    final recent = homeRowSource(_row(released, HomeRowType.latestMedia, 1))!;
    expect((recent.id, recent.isReleased), ('4', true));
  });

  test('a row with a full page stops at 20', () {
    final row = _row(pinned, HomeRowType.collections, 34, total: 250);
    expect(row.capped.items, hasLength(20));
    expect(row.canGrow, isFalse);
    expect(row.offersExploreAll, isTrue);
  });

  test('the Collections row grows, but only its start is saved', () {
    final row = _row('collections', HomeRowType.collections, 60, total: 3000);
    expect(row.capped.items, hasLength(60));
    expect(row.canGrow, isTrue);
    expect(row.saved.items, hasLength(20));
    expect(row.saved.hasMore, isTrue);
  });

  test('a row without a full page is left whole', () {
    final row = _row('libraryTiles', HomeRowType.libraryTiles, 28);
    expect(row.capped.items, hasLength(28));
    expect(row.saved.items, hasLength(28));
    expect(row.offersExploreAll, isFalse);
  });

  test('a Since You Watched row saved at 15 grows to 20, then stops', () {
    HomeRow since(int count) => _row(
      'sinceYouWatched1',
      HomeRowType.latestMedia,
      count,
      total: 45,
    );

    expect(since(15).canGrow, isTrue);
    expect(since(15).offersExploreAll, isFalse);
    expect(since(20).canGrow, isFalse);
    expect(since(35).capped.items, hasLength(20));
    expect(since(35).offersExploreAll, isTrue);
  });

  test('Continue Watching offers more only when there is more', () {
    HomeRow resume(int count, {int? total}) =>
        _row('resume', HomeRowType.resume, count, total: total);

    expect(resume(12, total: 14).offersExploreAll, isFalse);
    expect(resume(20).offersExploreAll, isFalse);
    expect(resume(20, total: 31).offersExploreAll, isTrue);
    expect(resume(27).offersExploreAll, isTrue);
  });
}
