import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:playback_core/playback_core.dart';

import '../../auth/repositories/session_repository.dart';
import '../../auth/repositories/user_repository.dart';
import '../../data/models/aggregated_item.dart';
import '../../data/services/connectivity_service.dart';
import '../../data/services/plugin_sync_service.dart';
import '../../data/services/remote_search_session.dart';
import '../../data/services/retro_artwork/retro_artwork_activity_gate.dart';
import '../../di/injection.dart';
import '../../di/providers.dart';
import '../../playback/apple_player_ui.dart';
import '../../playback/external_player_policy.dart';
import '../../preference/user_preferences.dart';
import '../../preference/preference_constants.dart';
import '../../preview/preview_mode.dart';
import '../../preview/preview_scenes.dart';
import '../../util/platform_detection.dart';
import '../screens/admin/admin_nav.dart';
import '../screens/admin/admin_routes.dart';
import '../../util/signed_in_server_features.dart';
import '../screens/auth/emby_connect_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/server_screen.dart';
import '../screens/auth/server_select_screen.dart';
import '../screens/auth/startup_screen.dart';
import '../screens/browse/all_genres_screen.dart';
import '../screens/browse/collection_screen.dart';
import '../screens/browse/favorites_screen.dart';
import '../screens/notifications/kids_ask_screen.dart';
import '../screens/notifications/notification_history_screen.dart';
import '../screens/browse/folder_browse_screen.dart';
import '../screens/browse/library_browse_screen.dart';
import '../screens/browse/library_genres_screen.dart';
import '../screens/browse/library_letters_screen.dart';
import '../screens/browse/library_suggestions_screen.dart';
import '../screens/browse/music_category_screen.dart';
import '../screens/browse/music_library_screen.dart';
import '../widgets/book/book_navigation.dart';
import '../widgets/music/music_navigation.dart';
import '../../data/models/tmdb_item_ref.dart';
import '../screens/detail/item_detail_screen.dart';
import '../screens/detail/layout/detail_layout.dart';
import '../screens/detail/item_list_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/home/kids_home_screen.dart';
import '../screens/playback/audio_player_screen.dart';
import '../screens/playback/external_player_host_screen.dart';
import '../screens/playback/next_up_screen.dart';
import '../screens/playback/photo_player_screen.dart';
import '../screens/playback/still_watching_screen.dart';
import '../screens/playback/video_player_screen.dart';
import '../screens/playback/appletv_player_host_screen.dart';
import '../screens/search/kids_shows_screen.dart';
import '../screens/search/search_screen.dart';
import '../screens/settings/settings_side_panel.dart';
import '../screens/setup/setup_wizard_gate.dart';
import '../screens/setup/setup_wizard_screen.dart';
import 'destinations.dart';
import 'focus_route_observer.dart';
import 'route_lifecycle_observer.dart';

const _authRoutes = {
  Destinations.startup,
  Destinations.serverSelect,
  Destinations.embyConnect,
  Destinations.server,
  Destinations.login,
};

/// Whether first-run setup still has something to ask about.
///
/// Runs on every navigation, so it does no more than read preferences. It
/// answers false for anything it can't decide cheaply, since letting somebody
/// through to Home costs nothing next to stranding them outside it.
bool _shouldRunSetupWizard() {
  try {
    final client = SetupWizardGate.activeClient();
    if (client == null) return false;
    return GetIt.instance<SetupWizardGate>().shouldRun(client);
  } catch (_) {
    return false;
  }
}

/// The admin area has no TV layout. The settings tile is hidden there and on
/// servers it doesn't cover, and this stops deep links too.
bool _adminAvailable() => !PlatformDetection.isTV && adminServerSupported();

/// Surfaces that genuinely need the server. Everything else works offline
/// against the downloads catalog.
bool _isOfflineBlocked(String path) {
  return path.startsWith('/live-tv') ||
      path.startsWith('/seerr') ||
      path.startsWith('/admin') ||
      path.startsWith('/games');
}

bool _shouldRedirectVideoToExternalPlayer(String path) {
  if (path != Destinations.videoPlayer) {
    return false;
  }

  final manager = GetIt.instance<PlaybackManager>();
  if (manager.consumeSkipExternalRoutingOnce()) {
    return false;
  }

  return ExternalPlayerPolicy.coversQueue([manager.queueService.currentItem]);
}

CustomTransitionPage<T> _opaqueFullScreenPage<T>({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    // Name the page so PlayerRouteObserver recognizes fullscreen player routes.
    // go_router only auto-names builder-based routes, not pageBuilder ones.
    name: state.name ?? state.uri.path,
    opaque: true,
    // No barrier on Windows. The route is opaque with a zero-length
    // transition, so the barrier is never visible - but it paints an opaque
    // black ModalBarrier under the page, which would paint out the video
    // behind the transparent player screen native HDR output relies on.
    barrierColor: PlatformDetection.isWindows ? null : Colors.black,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        child,
    child: child,
  );
}

/// A title's page. Quick Look opens it as a drawer over the screen it was
/// picked on, unless the full page was asked for, and anything else gets the
/// page go_router builds for a plain route.
Page<void> _detailPage(
  GoRouterState state,
  Widget Function({bool quickLook}) screen,
) {
  final prefs = GetIt.instance<UserPreferences>();
  final quickLook =
      prefs.effectiveDetailScreenStyle == DetailScreenStyle.quickLook &&
      activeDetailsLayout(prefs) == null &&
      state.uri.queryParameters['full'] != 'true';
  if (!quickLook) {
    return MaterialPage<void>(
      key: state.pageKey,
      name: state.name ?? state.path,
      arguments: <String, String>{
        ...state.pathParameters,
        ...state.uri.queryParameters,
      },
      restorationId: state.pageKey.value,
      child: screen(),
    );
  }
  return CustomTransitionPage<void>(
    key: state.pageKey,
    name: state.name ?? state.path,
    opaque: false,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        child,
    child: screen(quickLook: true),
  );
}

final appRouter = GoRouter(
  initialLocation: Destinations.startup,
  observers: [
    FocusRouteObserver(),
    RetroArtworkRouteObserver.instance,
    routeLifecycleObserver,
    pageRouteLifecycleObserver,
    PlayerRouteObserver.instance,
  ],
  redirect: (context, state) {
    final path = state.uri.path;
    if (_authRoutes.contains(path)) return null;
    // The old Folders screen, for a bookmark or a link from an older app.
    if (path == '/folders') return Destinations.home;

    final session = GetIt.instance<SessionRepository>();
    if (session.activeUserId == null) {
      return Destinations.startup;
    }

    // Has to sit above every other rule and below the signed-out one: the
    // wizard needs a user to set up, and nothing else is worth showing until
    // it has had its turn. Exempting its own path is what stops it redirecting
    // to itself forever. The theme preview is never set up.
    if (path != Destinations.setup &&
        !PreviewMode.active &&
        _shouldRunSetupWizard()) {
      return Destinations.setup;
    }

    if (path.startsWith('/admin')) {
      final user = getIt<UserRepository>().currentUser;
      // Silo is administered from its own web app, so a deep link to
      // Moonfin's admin screens (Jellyfin/Emby admin APIs) would only fail.
      if (user == null ||
          !user.isAdministrator ||
          !_adminAvailable() ||
          !activeServerSupports((f) => f.supportsAdmin)) {
        return Destinations.home;
      }
    }

    // The hard gate for Kids Mode. Hiding a nav entry is presentation, but a
    // deep link reaches these screens without one.
    if (getIt<UserPreferences>().get(UserPreferences.kidsModeEnabled) &&
        (path.startsWith('/admin') ||
            path.startsWith('/seerr') ||
            path.startsWith('/live-tv'))) {
      return Destinations.home;
    }

    final connectivity = GetIt.instance<ConnectivityService>();
    if (!connectivity.canReachServer && _isOfflineBlocked(path)) {
      return Destinations.home;
    }

    if (_shouldRedirectVideoToExternalPlayer(path)) {
      return Destinations.externalPlayer;
    }

    return null;
  },
  routes: [
    // Auth
    GoRoute(
      path: Destinations.startup,
      builder: (context, state) {
        final bootstrap = state.uri.queryParameters['bootstrap'] == '1';
        return StartupScreen(bootstrapActiveSession: bootstrap);
      },
    ),
    GoRoute(
      path: Destinations.serverSelect,
      builder: (context, state) => const ServerSelectScreen(),
    ),
    GoRoute(
      path: Destinations.setup,
      builder: (context, state) => const SetupWizardScreen(),
    ),
    GoRoute(
      path: Destinations.embyConnect,
      builder: (context, state) => const EmbyConnectScreen(),
    ),
    GoRoute(
      path: Destinations.server,
      builder: (context, state) {
        final serverId = state.uri.queryParameters['serverId'] ?? '';
        return ServerScreen(serverId: serverId);
      },
    ),
    GoRoute(
      path: Destinations.login,
      builder: (context, state) {
        final serverId = state.uri.queryParameters['serverId'] ?? '';
        final username = state.uri.queryParameters['username'];
        final hasPassword =
            state.uri.queryParameters['hasPassword']?.toLowerCase() != 'false';
        return LoginScreen(
          serverId: serverId,
          prefillUsername: username,
          hasPassword: hasPassword,
          backToServerList: state.uri.queryParameters['noUsers'] == 'true',
          resetPin: state.uri.queryParameters['resetPin'] == '1',
        );
      },
    ),

    if (PreviewMode.active)
      GoRoute(
        path: PreviewScenes.playerRoute,
        builder: (context, state) => const PreviewPlayerScene(),
      ),

    // General
    GoRoute(
      path: Destinations.home,
      builder: (context, state) {
        final key = ValueKey(
          GetIt.instance<SessionRepository>().activeUserId ?? '',
        );
        return Consumer(
          builder: (context, ref, _) => ref.watch(kidsModeProvider)
              ? KidsHomeScreen(key: key)
              : HomeScreen(key: key),
        );
      },
    ),
    GoRoute(
      path: Destinations.search,
      builder: (context, state) {
        final params = state.uri.queryParameters;
        final search = SearchScreen(
          // A link to search while it's open reuses this page, so the URI key
          // gives the screen a fresh state that reads the new query.
          key: state.extra is RemoteSearchSession
              ? ObjectKey(state.extra)
              : ValueKey(state.uri.toString()),
          remoteSearch: state.extra is RemoteSearchSession
              ? state.extra as RemoteSearchSession
              : null,
          initialQuery: params['query'],
          scopedLibraryId: params['libraryId'],
          preferRequests: params['tab'] == 'requests',
          startVoice: params['voice'] == '1',
        );
        // In Kids Mode a plain trip to search from the nav bar opens My Shows.
        // A query, a library or a remote search still means search, and so
        // does turning the mode off while My Shows is open.
        if (params.isNotEmpty || state.extra != null) return search;
        return Consumer(
          builder: (context, ref, _) =>
              ref.watch(kidsModeProvider) ? const KidsShowsScreen() : search,
        );
      },
    ),

    // Browsing
    GoRoute(
      path: Destinations.libraryBrowse,
      builder: (context, state) {
        final libraryId = state.pathParameters['libraryId']!;
        final typesParam = state.uri.queryParameters['types'];
        final includeItemTypes = typesParam
            ?.split(',')
            .map(Uri.decodeComponent)
            .toList();
        return LibraryBrowseScreen(
          libraryId: libraryId,
          serverId: state.uri.queryParameters['serverId'],
          includeItemTypes: includeItemTypes,
          favoritesOnly: state.uri.queryParameters['favorites'] == '1',
        );
      },
      routes: [
        GoRoute(
          path: 'genres',
          builder: (context, state) {
            final libraryId = state.pathParameters['libraryId']!;
            return LibraryGenresScreen(libraryId: libraryId);
          },
        ),
        GoRoute(
          path: 'letters',
          builder: (context, state) {
            final libraryId = state.pathParameters['libraryId']!;
            return LibraryLettersScreen(libraryId: libraryId);
          },
        ),
        GoRoute(
          path: 'suggestions',
          builder: (context, state) {
            final libraryId = state.pathParameters['libraryId']!;
            return LibrarySuggestionsScreen(libraryId: libraryId);
          },
        ),
      ],
    ),
    GoRoute(
      path: Destinations.allGenres,
      builder: (context, state) => const AllGenresScreen(),
    ),
    GoRoute(
      path: Destinations.allFavorites,
      builder: (context, state) => const FavoritesScreen(),
    ),
    GoRoute(
      path: Destinations.notifications,
      builder: (context, state) => const NotificationHistoryScreen(),
    ),
    GoRoute(
      path: Destinations.kidsAsk,
      builder: (context, state) =>
          KidsAskScreen(id: state.pathParameters['id']!),
    ),
    GoRoute(
      path: Destinations.kidsShows,
      builder: (context, state) =>
          const KidsShowsScreen(activeRoute: Destinations.home),
    ),
    GoRoute(
      path: Destinations.kidsMovies,
      builder: (context, state) =>
          const KidsShowsScreen(movies: true, activeRoute: Destinations.home),
    ),
    GoRoute(
      path: Destinations.folderBrowse,
      builder: (context, state) {
        final folderId = state.pathParameters['folderId']!;
        final serverId = state.uri.queryParameters['serverId'];
        return FolderBrowseScreen(folderId: folderId, serverId: serverId);
      },
    ),
    GoRoute(
      path: Destinations.collectionBrowse,
      builder: (context, state) {
        final collectionId = state.pathParameters['collectionId']!;
        return CollectionScreen(collectionId: collectionId);
      },
    ),
    GoRoute(
      path: Destinations.musicBrowse,
      builder: (context, state) {
        final libraryId = state.pathParameters['libraryId']!;
        return MusicLibraryScreen(libraryId: libraryId);
      },
    ),
    GoRoute(
      path: Destinations.musicCategoryBrowse,
      redirect: (context, state) =>
          MusicCategoryKind.parse(state.pathParameters['category']) == null
          ? Destinations.musicLibrary(state.pathParameters['libraryId']!)
          : null,
      builder: (context, state) => MusicCategoryScreen(
        libraryId: state.pathParameters['libraryId']!,
        kind: MusicCategoryKind.parse(state.pathParameters['category'])!,
        show: state.uri.queryParameters['show'],
      ),
    ),
    GoRoute(
      path: Destinations.genreBrowse,
      builder: (context, state) {
        // go_router already decodes path parameters; decoding again crashes on
        // accented/non-ASCII or '%' genre names ("Comédie" for example).
        final genreName = state.pathParameters['genreName']!;
        final genreId = state.uri.queryParameters['genreId']!;
        final parentId = state.uri.queryParameters['parentId'];
        final includeType = state.uri.queryParameters['includeType'];
        final serverId = state.uri.queryParameters['serverId'];
        return LibraryBrowseScreen(
          libraryId: parentId ?? '',
          serverId: serverId,
          genreId: genreId,
          genreName: genreName,
          includeItemTypes: includeType != null ? [includeType] : null,
        );
      },
    ),
    GoRoute(
      path: Destinations.studioBrowse,
      builder: (context, state) {
        final studioName = state.pathParameters['studioName']!;
        final serverId = state.uri.queryParameters['serverId'];
        return LibraryBrowseScreen(
          libraryId: '',
          serverId: serverId,
          studioName: studioName,
        );
      },
    ),

    // Item details
    GoRoute(
      path: Destinations.itemDetail,
      pageBuilder: (_, state) => _detailPage(state, ({quickLook = false}) {
        final itemId = state.pathParameters['itemId']!;
        final serverId = state.uri.queryParameters['serverId'];
        final autoPlay = state.uri.queryParameters['autoPlay'] == 'true';
        final contextSeasonId = state.uri.queryParameters['seasonContext'];
        final libraryId = state.uri.queryParameters['libraryId'];
        return ItemDetailScreen(
          // The browsed season decides which episode list this screen loads, so
          // a change of context has to remount rather than reuse the view model.
          // So does another server's copy, which can share the item id.
          key: ValueKey('$itemId|${serverId ?? ''}|${contextSeasonId ?? ''}'),
          itemId: itemId,
          serverId: serverId,
          autoPlay: autoPlay,
          contextSeasonId: contextSeasonId,
          quickLook: quickLook,
          libraryId: libraryId,
          // Autoplay starts from the full item, so it waits for it.
          cardItem: autoPlay || state.extra is! AggregatedItem
              ? null
              : state.extra as AggregatedItem,
        );
      }),
      routes: [
        GoRoute(
          path: 'list',
          builder: (context, state) {
            final itemId = state.pathParameters['itemId']!;
            return ItemListScreen(itemId: itemId);
          },
        ),
      ],
    ),

    // Games

    // Live TV

    // Playback
    GoRoute(
      path: Destinations.videoPlayer,
      pageBuilder: (context, state) => _opaqueFullScreenPage<void>(
        state: state,
        child: useNativeApplePlayerForRoute(state.pageKey)
            ? const AppleTvPlayerHostScreen()
            : const VideoPlayerScreen(),
      ),
    ),
    GoRoute(
      path: Destinations.externalPlayer,
      pageBuilder: (context, state) => _opaqueFullScreenPage<void>(
        state: state,
        child: const ExternalPlayerHostScreen(),
      ),
    ),
    GoRoute(
      path: Destinations.audioPlayer,
      builder: (context, state) => const AudioPlayerScreen(),
    ),
    GoRoute(
      path: Destinations.photoPlayer,
      builder: (context, state) {
        final itemId = state.pathParameters['itemId']!;
        return PhotoPlayerScreen(itemId: itemId);
      },
    ),
    GoRoute(
      path: Destinations.nextUp,
      builder: (context, state) {
        final itemId = state.pathParameters['itemId']!;
        return NextUpScreen(itemId: itemId);
      },
    ),
    GoRoute(
      path: Destinations.stillWatching,
      builder: (context, state) {
        final itemId = state.pathParameters['itemId']!;
        return StillWatchingScreen(itemId: itemId);
      },
    ),

    // Admin
    adminShellRoute,

    // Settings
    GoRoute(
      path: Destinations.settings,
      builder: (context, state) => const SettingsSidePanel(),
    ),

    // Seerr
    // A collection or a person only in Seerr opens on the same details page
    // as anything else, which the picker draws.
  ],
);

class PlayerRouteObserver extends NavigatorObserver {
  static final instance = PlayerRouteObserver();
  final ValueNotifier<bool> isPlayerActive = ValueNotifier<bool>(false);
  final List<Route<dynamic>> _playerRoutes = [];

  /// The name of the topmost player route, while one is on screen.
  String? get activePlayerRoute =>
      _playerRoutes.isEmpty ? null : _playerRoutes.last.settings.name;

  bool _isPlayer(Route<dynamic> route) {
    final name = route.settings.name;
    return name != null && Destinations.isPlayerRoute(name);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isPlayer(route)) {
      _playerRoutes.add(route);
      isPlayerActive.value = true;
    }
  }

  // The page key is what the route's page builder latched the iOS player
  // choice against, so the choice ends with the route.
  void _released(Route<dynamic> route) {
    final settings = route.settings;
    releaseApplePlayerRoute(settings is Page ? settings.key : null);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isPlayer(route)) {
      _playerRoutes.remove(route);
      isPlayerActive.value = _playerRoutes.isNotEmpty;
      _released(route);
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isPlayer(route)) {
      _playerRoutes.remove(route);
      isPlayerActive.value = _playerRoutes.isNotEmpty;
      _released(route);
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null && _isPlayer(oldRoute)) {
      _playerRoutes.remove(oldRoute);
      _released(oldRoute);
    }
    if (newRoute != null && _isPlayer(newRoute)) {
      _playerRoutes.add(newRoute);
    }
    isPlayerActive.value = _playerRoutes.isNotEmpty;
  }
}

/// Drives the one global artwork coverage blocker from the effective top route.
/// Hidden game screens never clear the blocker themselves, so popping or
/// disposing a lower screen cannot reopen artwork work under gameplay/dialogs.
class RetroArtworkRouteObserver extends NavigatorObserver {
  RetroArtworkRouteObserver({RetroArtworkActivityGate? activityGate})
    : _activityGate = activityGate;

  static final instance = RetroArtworkRouteObserver();

  final RetroArtworkActivityGate? _activityGate;
  final List<Route<dynamic>> _routes = <Route<dynamic>>[];

  RetroArtworkActivityGate? get _gate {
    if (_activityGate != null) return _activityGate;
    if (!GetIt.instance.isRegistered<RetroArtworkActivityGate>()) return null;
    return GetIt.instance<RetroArtworkActivityGate>();
  }

  bool _isArtworkRoute(Route<dynamic>? route) {
    final name = route?.settings.name;
    return name != null &&
        (name.startsWith('/games/') || name.startsWith('/game/'));
  }

  /// Non-opaque routes (dialogs, popups, bottom sheets -- e.g. the "Choose
  /// player" picker) sit on top of the screen beneath without hiding it, so
  /// they must not flip coverage themselves. Only an opaque route (a real
  /// page navigation, including into gameplay) actually covers the artwork
  /// screen.
  bool _isOpaque(Route<dynamic> route) =>
      route is! ModalRoute<dynamic> || route.opaque;

  void _sync() {
    Route<dynamic>? topmostOpaque;
    for (final route in _routes.reversed) {
      if (_isOpaque(route)) {
        topmostOpaque = route;
        break;
      }
    }
    _gate?.setRouteCovered(
      topmostOpaque == null || !_isArtworkRoute(topmostOpaque),
      owner: this,
    );
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.add(route);
    _sync();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _sync();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _sync();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final oldIndex = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (oldIndex >= 0) {
      if (newRoute == null) {
        _routes.removeAt(oldIndex);
      } else {
        _routes[oldIndex] = newRoute;
      }
    } else if (newRoute != null) {
      _routes.add(newRoute);
    }
    _sync();
  }
}
