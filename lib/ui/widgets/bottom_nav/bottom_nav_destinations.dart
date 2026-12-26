import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/app_localizations.dart';
import '../../../preference/bottom_nav_tabs.dart';
import '../../../preference/preference_constants.dart';
import '../../navigation/destinations.dart';
import '../../navigation/home_refresh_bus.dart';
import '../../screens/downloads/downloads_panel.dart';
import '../adaptive/sf_symbol.dart';
import '../remote_control_dialog.dart';
import '../shuffle_overlay.dart';
import '../user_menu_dialog.dart';
import 'bottom_nav_model.dart';
import 'bottom_nav_tab.dart';

String bottomNavTabLabel(AppLocalizations l10n, BottomNavTab tab) =>
    switch (tab) {
      BottomNavTab.search => l10n.search,
      BottomNavTab.libraries => l10n.libraries,
      BottomNavTab.favorites => l10n.favorites,
      BottomNavTab.genres => l10n.genres,
      BottomNavTab.liveTv => l10n.liveTv,
      BottomNavTab.calendar => l10n.calendar,
      BottomNavTab.movies => l10n.movies,
      BottomNavTab.shows => l10n.tvShows,
      BottomNavTab.forYou => l10n.siloSectionForYou,
    };

String bottomNavHubActionLabel(
  AppLocalizations l10n,
  BottomNavHubAction action,
) =>
    switch (action) {
      BottomNavHubAction.saved => l10n.savedMedia,
      BottomNavHubAction.shuffle => l10n.shufflePickSurprise,
      BottomNavHubAction.remoteControl => l10n.remoteControl,
    };

String bottomNavbarStyleLabel(
  AppLocalizations l10n,
  BottomNavbarStyle style,
) =>
    switch (style) {
      BottomNavbarStyle.dock => l10n.bottomNavbarStyleDock,
      BottomNavbarStyle.split => l10n.bottomNavbarStyleSplit,
      BottomNavbarStyle.strip => l10n.bottomNavbarStyleStrip,
    };

String bottomNavbarStyleHint(AppLocalizations l10n, BottomNavbarStyle style) =>
    switch (style) {
      BottomNavbarStyle.dock => l10n.setupNavbarStyleDockHint,
      BottomNavbarStyle.split => l10n.setupNavbarStyleSplitHint,
      BottomNavbarStyle.strip => l10n.setupNavbarStyleStripHint,
    };

IconData bottomNavHubActionIcon(BottomNavHubAction action) => switch (action) {
      BottomNavHubAction.saved => Icons.download_for_offline,
      BottomNavHubAction.shuffle => Symbols.featured_seasonal_and_gifts_rounded,
      BottomNavHubAction.remoteControl => Icons.settings_remote_rounded,
    };

/// Filled when active and outlined when not, the way both platforms mark
/// the current tab. Genres keeps the artwork the other navbars use, so only
/// its colour changes.
Widget bottomNavTabIconWidget(
  BottomNavTab tab, {
  required bool active,
  required double size,
  required Color color,
}) {
  Widget adaptive(IconData filled, IconData outlined) =>
      AdaptiveIcon(active ? filled : outlined, size: size, color: color);

  return switch (tab) {
    BottomNavTab.search =>
      adaptive(Icons.search_rounded, Icons.search_rounded),
    BottomNavTab.libraries =>
      adaptive(Icons.video_library_rounded, Icons.video_library_outlined),
    BottomNavTab.favorites =>
      adaptive(Icons.favorite_rounded, Icons.favorite_border_rounded),
    BottomNavTab.liveTv =>
      adaptive(Icons.live_tv_rounded, Icons.live_tv_outlined),
    BottomNavTab.genres => Image.asset(
        'assets/icons/genres.png',
        width: size,
        height: size,
        color: color,
        fit: BoxFit.contain,
      ),
    BottomNavTab.calendar =>
      adaptive(Icons.calendar_month_rounded, Icons.calendar_month_outlined),
    BottomNavTab.movies => adaptive(Icons.movie_rounded, Icons.movie_outlined),
    BottomNavTab.shows => adaptive(Icons.tv_rounded, Icons.tv_outlined),
    BottomNavTab.forYou =>
      adaptive(Icons.auto_awesome_rounded, Icons.auto_awesome_outlined),
  };
}

/// What a bar style draws for [item]. The bar and the setup wizard's
/// previews share it, so the previews show the real tabs.
BottomNavItemView bottomNavItemView(
  BottomNavBarItem item,
  AppLocalizations l10n, {
  required Widget Function(bool active, double size, Color color) avatar,
  int badge = 0,
}) {
  return switch (item.kind) {
    BottomNavItemKind.home => BottomNavItemView(
        id: item.id,
        label: l10n.home,
        slot: item.slot,
        icon: (active, size, color) => AdaptiveIcon(
          active ? Icons.home_rounded : Icons.home_outlined,
          size: size,
          color: color,
        ),
      ),
    BottomNavItemKind.tab => BottomNavItemView(
        id: item.id,
        label: bottomNavTabLabel(l10n, item.tab!),
        slot: item.slot,
        icon: (active, size, color) => bottomNavTabIconWidget(
          item.tab!,
          active: active,
          size: size,
          color: color,
        ),
      ),
    BottomNavItemKind.you => BottomNavItemView(
        id: item.id,
        label: l10n.navYou,
        slot: item.slot,
        badge: badge,
        icon: avatar,
      ),
  };
}

/// Opens [tab]'s screen. The tabs made of libraries have no screen of their
/// own and are handled by the caller, which owns the library list. [replace]
/// takes the place of the tab that is open.
void openBottomNavTab(
  BuildContext context,
  BottomNavTab tab, {
  bool replace = false,
}) {
  final route = switch (tab) {
    BottomNavTab.search => Destinations.search,
    BottomNavTab.favorites => Destinations.allFavorites,
    BottomNavTab.genres => Destinations.allGenres,
    BottomNavTab.liveTv => Destinations.liveTvGuide,
    BottomNavTab.calendar => Destinations.calendar,
    BottomNavTab.libraries ||
    BottomNavTab.movies ||
    BottomNavTab.shows ||
    BottomNavTab.forYou => null,
  };
  if (route == null) return;
  context.navigateTopLevel(route, replace: replace);
}

/// Home refreshes when tapped where it already is, and asks for a refresh on
/// arrival otherwise.
void openBottomNavHome(BuildContext context, {required bool alreadyHome}) {
  if (alreadyHome) {
    homeRefreshBus.request(newMediaBar: true);
    return;
  }
  homeRefreshBus.requestAfterNavigation();
  context.go(Destinations.home);
}

void runBottomNavHubAction(BuildContext context, BottomNavHubAction action) {
  switch (action) {
    case BottomNavHubAction.saved:
      showDownloadsDialog(context);
    case BottomNavHubAction.shuffle:
      showShuffleOverlay(context);
    case BottomNavHubAction.remoteControl:
      showRemoteControlDialog(context);
  }
}
