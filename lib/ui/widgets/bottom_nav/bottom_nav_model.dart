import '../../../preference/bottom_nav_tabs.dart';
import '../../navigation/destinations.dart';

enum BottomNavItemKind { home, tab, you }

/// The libraries For You holds beside Favorites and the calendar.
const forYouLibraryTypes = {'boxsets', 'playlists'};

/// One cell on the bar. [slot] is the cell's place among the offered items,
/// which is what the theme's navbar colour cycle is keyed on.
class BottomNavBarItem {
  final BottomNavItemKind kind;
  final BottomNavTab? tab;
  final int slot;

  const BottomNavBarItem._(this.kind, this.tab, this.slot);

  const BottomNavBarItem.home() : this._(BottomNavItemKind.home, null, 0);

  const BottomNavBarItem.tab(BottomNavTab tab, int slot)
      : this._(BottomNavItemKind.tab, tab, slot);

  const BottomNavBarItem.you(int slot)
      : this._(BottomNavItemKind.you, null, slot);

  String get id => switch (kind) {
        BottomNavItemKind.home => 'home',
        BottomNavItemKind.you => 'you',
        BottomNavItemKind.tab => tab!.name,
      };

  @override
  bool operator ==(Object other) =>
      other is BottomNavBarItem &&
      other.kind == kind &&
      other.tab == tab &&
      other.slot == slot;

  @override
  int get hashCode => Object.hash(kind, tab, slot);

  @override
  String toString() => 'BottomNavBarItem($id, slot $slot)';
}

/// Home, the pinned tabs and You, with slots handed out over the offered pins
/// so a tab hidden for want of data doesn't recolour the ones after it.
///
/// [withoutSearch] is for Split, which gives Search a button of its own.
/// [isAvailable] hides pins whose data isn't there, like Libraries before any
/// library has loaded. The TV's menu fills the bar, so it leaves You out, and
/// on a server with neither movies nor shows Libraries takes their place.
List<BottomNavBarItem> resolveBarItems(
  BottomNavTabGates gates,
  String rawPins, {
  bool withoutSearch = false,
  bool Function(BottomNavTab tab)? isAvailable,
}) {
  final available = isAvailable ?? (_) => true;
  final tvMenu = gates.showsTvMenu(rawPins);
  var tabs = gates.resolvePins(rawPins);
  if (tvMenu &&
      !available(BottomNavTab.movies) &&
      !available(BottomNavTab.shows)) {
    tabs = [
      BottomNavTab.libraries,
      ...tabs.where((t) => t != BottomNavTab.movies && t != BottomNavTab.shows),
    ];
  }
  final pins = [
    for (final tab in tabs)
      if (!withoutSearch || tab != BottomNavTab.search) tab,
  ];
  final items = <BottomNavBarItem>[const BottomNavBarItem.home()];
  for (var i = 0; i < pins.length; i++) {
    if (!available(pins[i])) continue;
    items.add(BottomNavBarItem.tab(pins[i], i + 1));
  }
  if (!tvMenu) items.add(BottomNavBarItem.you(pins.length + 1));
  return items;
}

/// Where each tab's own screens live, for lighting it up as the active one.
/// [libraryType] is the collection type of the library [route] shows, if any.
bool bottomNavTabMatchesRoute(
  BottomNavTab tab,
  String route, {
  String? libraryType,
}) {
  bool under(String prefix) => route == prefix || route.startsWith('$prefix/');
  return switch (tab) {
    BottomNavTab.search => route == Destinations.search,
    BottomNavTab.libraries => under('/library') ||
        under('/library-view') ||
        under('/folder'),
    BottomNavTab.favorites => route == Destinations.allFavorites,
    BottomNavTab.genres => route == Destinations.allGenres,
    BottomNavTab.liveTv => under(Destinations.liveTv),
    BottomNavTab.calendar => under(Destinations.calendar),
    BottomNavTab.movies => libraryType == 'movies',
    BottomNavTab.shows => libraryType == 'tvshows',
    BottomNavTab.forYou => route == Destinations.allFavorites ||
        under(Destinations.calendar) ||
        forYouLibraryTypes.contains(libraryType),
  };
}

/// The index of the item to highlight, or null when the screen belongs to
/// none of them, like an item's detail page.
int? activeBarIndex(
  List<BottomNavBarItem> items,
  String? activeRoute, {
  required bool hubOpen,
  String? libraryType,
}) {
  final route = activeRoute ?? '';
  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    final active = switch (item.kind) {
      BottomNavItemKind.you => hubOpen,
      BottomNavItemKind.home => !hubOpen && route == Destinations.home,
      BottomNavItemKind.tab =>
        !hubOpen &&
            bottomNavTabMatchesRoute(
              item.tab!,
              route,
              libraryType: libraryType,
            ),
    };
    if (active) return i;
  }
  return null;
}

enum BottomNavHubAction {
  saved,
  shuffle,
  remoteControl,
}

/// A tile in the bottom navbar hub: a destination that isn't pinned, or an
/// action.
class BottomNavHubTile {
  final BottomNavTab? tab;
  final BottomNavHubAction? action;

  const BottomNavHubTile.tab(BottomNavTab this.tab) : action = null;
  const BottomNavHubTile.action(BottomNavHubAction this.action) : tab = null;

  @override
  bool operator ==(Object other) =>
      other is BottomNavHubTile && other.tab == tab && other.action == action;

  @override
  int get hashCode => Object.hash(tab, action);

  @override
  String toString() => 'BottomNavHubTile(${tab?.name ?? action?.name})';
}

/// Tiles for the bottom navbar hub, in the order they are drawn: saved media
/// first because it matters most offline, then every destination that is
/// offered but not on the bar, then the actions.
///
/// [alsoOnBar] names tabs the bar shows outside its tab row, like Split's
/// search button.
List<BottomNavHubTile> resolveHubTiles({
  required BottomNavTabGates gates,
  required List<BottomNavBarItem> barItems,
  required bool Function(BottomNavTab tab) isAvailable,
  required bool savedAvailable,
  required bool shuffle,
  bool remoteControl = true,
  Set<BottomNavTab> alsoOnBar = const {},
}) {
  final onBar = {
    ...alsoOnBar,
    for (final item in barItems)
      if (item.tab != null) item.tab!,
  };
  // Libraries lists what Movies and TV Shows open, and For You holds these two.
  final covered = {
    BottomNavTab.movies,
    BottomNavTab.shows,
    BottomNavTab.forYou,
    if (onBar.contains(BottomNavTab.forYou)) ...{
      BottomNavTab.favorites,
      BottomNavTab.calendar,
    },
  };
  return [
    if (savedAvailable) const BottomNavHubTile.action(BottomNavHubAction.saved),
    for (final tab in BottomNavTab.values)
      if (!onBar.contains(tab) &&
          !covered.contains(tab) &&
          gates.offers(tab) &&
          isAvailable(tab))
        BottomNavHubTile.tab(tab),
    if (shuffle) const BottomNavHubTile.action(BottomNavHubAction.shuffle),
    if (remoteControl)
      const BottomNavHubTile.action(BottomNavHubAction.remoteControl),
  ];
}
