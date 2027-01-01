import '../util/platform_detection.dart';
import 'user_preferences.dart';

/// Destinations that can be pinned between Home and You on the mobile bottom
/// navbar. The names are the wire format of [UserPreferences.bottomNavbarTabs],
/// so renaming one breaks every synced profile that holds it.
enum BottomNavTab {
  search,
  libraries,
  favorites,
  genres,
  liveTv,
  calendar,
  movies,
  shows,
  forYou,
}

const int kMaxPinnedBottomNavTabs = 3;

/// The TV's menu, which the bar shows until the viewer pins their own tabs.
/// It fills the bar, so You sits at the top of Home instead.
const List<BottomNavTab> tvMenuTabs = [
  BottomNavTab.movies,
  BottomNavTab.shows,
  BottomNavTab.forYou,
  BottomNavTab.search,
];

// Libraries sits second so a user on default settings keeps it on the bar.
const List<BottomNavTab> _autoOrder = [
  BottomNavTab.search,
  BottomNavTab.libraries,
  BottomNavTab.favorites,
  BottomNavTab.liveTv,
  BottomNavTab.genres,
  BottomNavTab.calendar,
];

final Map<String, BottomNavTab> _byName = {
  for (final tab in BottomNavTab.values) tab.name.toLowerCase(): tab,
};

/// Reads a stored pin list. Unknown names, which a newer client may have
/// synced, are dropped along with duplicates and anything past the limit.
List<BottomNavTab> parsePinnedBottomNavTabs(String raw) {
  final pins = <BottomNavTab>[];
  for (final part in raw.split(',')) {
    final tab = _byName[part.trim().toLowerCase()];
    if (tab == null || pins.contains(tab)) continue;
    pins.add(tab);
    if (pins.length == kMaxPinnedBottomNavTabs) break;
  }
  return pins;
}

String serializePinnedBottomNavTabs(Iterable<BottomNavTab> tabs) =>
    tabs.take(kMaxPinnedBottomNavTabs).map((t) => t.name).join(',');

/// Whether [raw] leaves the pins to be picked automatically. A list whose
/// names are all unknown counts, so a profile from a newer client falls back
/// to something sensible instead of an empty bar.
bool isAutomaticBottomNavTabs(String raw) =>
    parsePinnedBottomNavTabs(raw).isEmpty;

/// The settings that decide whether a [BottomNavTab] is on offer at all. Only
/// preferences and plugin state feed it, never loaded data, so the pins and
/// their colours don't shift while libraries are still loading.
class BottomNavTabGates {
  final bool kidsMode;
  final bool showLibraries;
  final bool showFavorites;
  final bool showGenres;
  final bool showLiveTv;
  final bool showCalendar;
  final bool calendarAvailable;

  const BottomNavTabGates({
    this.kidsMode = false,
    this.showLibraries = true,
    this.showFavorites = true,
    this.showGenres = true,
    this.showLiveTv = false,
    this.showCalendar = true,
    this.calendarAvailable = false,
  });

  factory BottomNavTabGates.fromPreferences(
    UserPreferences prefs, {
    bool calendarAvailable = false,
  }) {
    final phone = PlatformDetection.useMobileUi;
    return BottomNavTabGates(
      kidsMode: prefs.get(UserPreferences.kidsModeEnabled),
      showLibraries: prefs.get(UserPreferences.showLibrariesInToolbar),
      showFavorites:
          prefs.get(UserPreferences.showFavoritesButton) ||
          // A phone has no switch for it. Pinning it is what brings it out.
          phone &&
              parsePinnedBottomNavTabs(
                prefs.get(UserPreferences.bottomNavbarTabs),
              ).contains(BottomNavTab.favorites),
      // The TV's menu has neither, so a phone hasn't either.
      showGenres: !phone && prefs.get(UserPreferences.showGenresButton),
      showLiveTv: !phone && prefs.get(UserPreferences.showLiveTvButton),
      showCalendar: prefs.get(UserPreferences.showCalendarButton),
      calendarAvailable: calendarAvailable,
    );
  }

  /// What a phone's Settings offers to pin, on a server with or without the
  /// calendar.
  factory BottomNavTabGates.forPinning({required bool calendarAvailable}) =>
      BottomNavTabGates(
        showGenres: false,
        calendarAvailable: calendarAvailable,
      );

  // Kids Mode drops Libraries (the My Media row stands in), Live TV (its route
  // bounces home) and the calendar.
  bool offers(BottomNavTab tab) => switch (tab) {
        BottomNavTab.search => true,
        BottomNavTab.libraries ||
        BottomNavTab.movies ||
        BottomNavTab.shows ||
        BottomNavTab.forYou => !kidsMode && showLibraries,
        BottomNavTab.favorites => showFavorites,
        BottomNavTab.genres => showGenres,
        BottomNavTab.liveTv => !kidsMode && showLiveTv,
        BottomNavTab.calendar => !kidsMode && showCalendar && calendarAvailable,
      };

  /// Whether the bar shows the TV's menu: nothing pinned, and libraries
  /// allowed on the bar.
  bool showsTvMenu(String raw) =>
      isAutomaticBottomNavTabs(raw) && offers(BottomNavTab.movies);

  /// The tabs the bar shows between Home and You. Automatic pins are the TV's
  /// menu, or where that can't be shown they follow the nav button switches,
  /// without anything being stored. Explicit pins are
  /// only filtered, never topped up, so turning a button off doesn't slip an
  /// unchosen tab onto the bar.
  List<BottomNavTab> resolvePins(String raw) {
    final explicit = parsePinnedBottomNavTabs(raw);
    if (explicit.isNotEmpty) return explicit.where(offers).toList();
    if (showsTvMenu(raw)) return tvMenuTabs;
    return _autoOrder.where(offers).take(kMaxPinnedBottomNavTabs).toList();
  }
}
