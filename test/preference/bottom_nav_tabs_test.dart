import 'package:embx/preference/bottom_nav_tabs.dart';
import 'package:embx/ui/widgets/bottom_nav/bottom_nav_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const gates = BottomNavTabGates();
  List<String> bar(
    String raw, {
    BottomNavTabGates on = gates,
    Set<BottomNavTab> missing = const {},
    bool withoutSearch = false,
  }) => [
    for (final item in resolveBarItems(
      on,
      raw,
      withoutSearch: withoutSearch,
      isAvailable: (tab) => !missing.contains(tab),
    ))
      item.id,
  ];

  test('nothing pinned shows the TV menu, without You', () {
    expect(bar(''), ['home', 'movies', 'shows', 'forYou', 'search']);
    expect(bar('', withoutSearch: true), ['home', 'movies', 'shows', 'forYou']);
  });

  test('a server without one kind of library leaves that tab out', () {
    expect(bar('', missing: {BottomNavTab.shows}), [
      'home',
      'movies',
      'forYou',
      'search',
    ]);
    expect(
      bar('', missing: {BottomNavTab.movies, BottomNavTab.shows}),
      ['home', 'libraries', 'forYou', 'search'],
    );
  });

  test('pinned tabs stay as they were, with You', () {
    expect(bar('search,libraries,favorites'), [
      'home',
      'search',
      'libraries',
      'favorites',
      'you',
    ]);
  });

  test('Kids Mode and hidden libraries keep the earlier bar', () {
    expect(bar('', on: const BottomNavTabGates(kidsMode: true)), [
      'home',
      'search',
      'favorites',
      'genres',
      'you',
    ]);
    expect(bar('', on: const BottomNavTabGates(showLibraries: false)), [
      'home',
      'search',
      'favorites',
      'genres',
      'you',
    ]);
  });

  test('You reaches every library while the bar shows the TV menu', () {
    final tiles = resolveHubTiles(
      gates: gates,
      barItems: resolveBarItems(gates, ''),
      isAvailable: (_) => true,
      savedAvailable: false,
      shuffle: false,
      remoteControl: false,
    );
    expect(tiles, const [
      BottomNavHubTile.tab(BottomNavTab.libraries),
      BottomNavHubTile.tab(BottomNavTab.genres),
    ]);
  });

  test('a library lights up the tab that opened it', () {
    final items = resolveBarItems(gates, '');
    int? at(String route, [String? type]) =>
        activeBarIndex(items, route, hubOpen: false, libraryType: type);
    expect(at('/library/4', 'movies'), 1);
    expect(at('/library/7', 'tvshows'), 2);
    expect(at('/library/9', 'boxsets'), 3);
    expect(at('/favorites'), 3);
    expect(at('/library/8', 'music'), isNull);
    expect(at('/item/1'), isNull);
  });
}
