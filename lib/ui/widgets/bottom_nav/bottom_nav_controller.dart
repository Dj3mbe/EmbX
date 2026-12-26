import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';

import '../../../auth/repositories/server_repository.dart';
import '../../../auth/repositories/session_repository.dart';
import '../../../auth/repositories/user_repository.dart';
import '../../../data/models/aggregated_library.dart';
import '../../../data/repositories/multi_server_repository.dart';
import '../../../data/repositories/user_views_repository.dart';
import '../../../data/services/library_scope_service.dart';
import '../../../data/services/plugin_sync_service.dart';
import '../../../data/services/saved_media_presence.dart';
import '../../../data/services/server_messages_service.dart';
import '../../../preference/bottom_nav_tabs.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/live_tv_library.dart';
import '../../../util/signed_in_server_features.dart';
import '../../../util/user_image_url.dart';
import '../downloads_nav_slot.dart';
import 'bottom_nav_model.dart';

/// Everything the bottom navbar knows beyond its own layout: which tabs are
/// on offer, the libraries behind the Libraries tab, the signed in user and
/// the unread count. Each bar owns one.
class BottomNavController extends ChangeNotifier {
  BottomNavController() {
    _prefs.addListener(_onPrefsChanged);
    _viewsRepo.addListener(_scheduleLibrariesReload);
    _pluginSync?.addListener(_onPrefsChanged);
    _messages?.addListener(notifyListeners);
    _savedMedia?.addListener(notifyListeners);
    _userSub = _userRepo.currentUserStream.listen((_) {
      _loadUser();
      notifyListeners();
    });
    _signature = _prefsSignature();
    _librarySource = _librarySourceSignature();
    _loadUser();
    if (_lastLibraries case (final source, final libraries)
        when source == _librariesKey) {
      _libraries = libraries;
      _librariesLoaded = true;
    }
    _loading = _loadLibraries();
  }

  // Each screen builds a bar of its own. Starting from what the last one held
  // keeps its tabs from appearing one by one.
  static (String, List<AggregatedLibrary>)? _lastLibraries;

  final _prefs = GetIt.instance<UserPreferences>();
  final _userRepo = GetIt.instance<UserRepository>();
  final _viewsRepo = GetIt.instance<UserViewsRepository>();
  final PluginSyncService? _pluginSync = _maybe<PluginSyncService>();
  final ServerMessagesService? _messages = _maybe<ServerMessagesService>();
  final SavedMediaPresence? _savedMedia = _maybe<SavedMediaPresence>();

  static T? _maybe<T extends Object>() =>
      GetIt.instance.isRegistered<T>() ? GetIt.instance<T>() : null;

  StreamSubscription? _userSub;
  Timer? _librariesReloadDebounce;
  String _signature = '';
  late String _librarySource;
  bool _disposed = false;

  List<AggregatedLibrary> _libraries = const [];
  bool _librariesLoaded = false;
  Future<void> _loading = Future.value();
  String? _userImageUrl;
  String _userName = '';
  bool _hubOpen = false;

  String? get userImageUrl => _userImageUrl;
  String get userName => _userName;

  /// Name of the server the user is signed in to, when it is known.
  String? get serverName {
    try {
      final serverId = _maybe<SessionRepository>()?.activeServerId;
      if (serverId == null) return null;
      for (final server in _maybe<ServerRepository>()?.servers ?? const []) {
        if (server.id == serverId) return server.name;
      }
    } catch (_) {}
    return null;
  }

  bool get hubOpen => _hubOpen;
  set hubOpen(bool value) {
    if (_hubOpen == value) return;
    _hubOpen = value;
    notifyListeners();
  }

  BottomNavbarStyle get style => _prefs.get(UserPreferences.bottomNavbarStyle);
  bool get kidsMode => _prefs.get(UserPreferences.kidsModeEnabled);

  BottomNavTabGates get gates => BottomNavTabGates.fromPreferences(
        _prefs,
        calendarAvailable: _pluginSync?.calendarAvailable ?? false,
      );

  bool get _hasLiveTvLibrary => _libraries.any(isLiveTvLibrary);

  /// The libraries behind the Libraries tab. Live TV drops out of the list
  /// once it has a tab or tile of its own.
  List<AggregatedLibrary> get navLibraries => librariesForNav(
        _libraries,
        gates.offers(BottomNavTab.liveTv) && _hasLiveTvLibrary,
        hideLiveTv: kidsMode,
      );

  /// The libraries [tab] opens, once they have loaded.
  Future<List<AggregatedLibrary>> librariesFor(BottomNavTab tab) async {
    if (!_librariesLoaded) await _loading;
    if (!_librariesLoaded) await (_loading = _loadLibraries());
    return _librariesOf(tab);
  }

  List<AggregatedLibrary> _librariesOf(BottomNavTab tab) {
    bool holds(AggregatedLibrary library) {
      final type = library.collectionType.toLowerCase();
      return switch (tab) {
        BottomNavTab.movies => type == 'movies',
        BottomNavTab.shows => type == 'tvshows',
        BottomNavTab.forYou => forYouLibraryTypes.contains(type),
        _ => false,
      };
    }

    return [
      for (final library in _libraries)
        if (holds(library)) library,
    ];
  }

  bool get showsFavorites => _prefs.get(UserPreferences.showFavoritesButton);

  /// The collection type of the library [route] shows, or null.
  String? libraryTypeAt(String? route) {
    final path = Uri.tryParse(route ?? '')?.pathSegments ?? const [];
    if (path.length < 2 || path.first != 'library') return null;
    for (final library in _libraries) {
      if (library.id == path[1]) return library.collectionType.toLowerCase();
    }
    return null;
  }

  /// Whether the bar shows the TV's menu, with You at the top of Home.
  bool get showsTvMenu =>
      gates.showsTvMenu(_prefs.get(UserPreferences.bottomNavbarTabs));

  /// Offered is decided by settings alone, available also needs the data.
  /// Movies and TV Shows count as there until the libraries say otherwise.
  bool isAvailable(BottomNavTab tab) => switch (tab) {
        BottomNavTab.libraries => navLibraries.isNotEmpty,
        BottomNavTab.liveTv => _hasLiveTvLibrary,
        BottomNavTab.movies ||
        BottomNavTab.shows => !_librariesLoaded || _librariesOf(tab).isNotEmpty,
        _ => true,
      };

  List<BottomNavBarItem> barItems() => resolveBarItems(
        gates,
        _prefs.get(UserPreferences.bottomNavbarTabs),
        withoutSearch: style == BottomNavbarStyle.split,
        isAvailable: isAvailable,
      );

  List<BottomNavHubTile> hubTiles() {
    return resolveHubTiles(
      gates: gates,
      barItems: barItems(),
      isAvailable: isAvailable,
      savedAvailable:
          DownloadsNavSlot.isOffered() && DownloadsNavSlot.hasSavedMedia(),
      shuffle: _prefs.get(UserPreferences.showShuffleButton),
      remoteControl: activeServerSupports((f) => f.supportsRemoteControl),
      alsoOnBar: style == BottomNavbarStyle.split
          ? const {BottomNavTab.search}
          : const {},
    );
  }

  /// Whether the bottom navbar hub lists server messages: the user turned the
  /// button on and the server has something to say.
  bool get messagesVisible =>
      _prefs.get(UserPreferences.showServerMessagesButton) &&
      (_messages?.hasAnything ?? false);

  /// Unread count for the avatar and the hub row. Zero while the messages
  /// entry is hidden, so the avatar never nags about something unreachable.
  int get unreadMessages =>
      messagesVisible ? (_messages?.badgeCount ?? 0) : 0;

  /// What the avatar counts: everything waiting behind the bottom navbar hub.
  int get hubBadge => unreadMessages;

  // Rebuilding the bar on every preference write in the app would be wasted
  // work, so only the settings the bar reads are compared.
  String _prefsSignature() => [
        _prefs.get(UserPreferences.bottomNavbarStyle).name,
        _prefs.get(UserPreferences.bottomNavbarTabs),
        _prefs.get(UserPreferences.kidsModeEnabled),
        _prefs.get(UserPreferences.showLibrariesInToolbar),
        _prefs.get(UserPreferences.showFavoritesButton),
        _prefs.get(UserPreferences.showGenresButton),
        _prefs.get(UserPreferences.showLiveTvButton),
        _prefs.get(UserPreferences.showCalendarButton),
        _prefs.get(UserPreferences.showShuffleButton),
        _prefs.get(UserPreferences.showServerMessagesButton),
        _prefs.get(UserPreferences.showDownloadsButton),
        _librarySourceSignature(),
        _prefs.get(UserPreferences.navbarColor),
        _prefs.get(UserPreferences.navbarOpacity),
        _pluginSync?.calendarAvailable ?? false,
      ].join('|');

  void _onPrefsChanged() {
    final next = _prefsSignature();
    if (next == _signature) return;
    _signature = next;
    final librarySource = _librarySourceSignature();
    if (librarySource != _librarySource) {
      _librarySource = librarySource;
      _scheduleLibrariesReload();
    }
    notifyListeners();
  }

  // Only the multi-server and merge switches change which libraries show.
  String _librarySourceSignature() =>
      '${_prefs.get(UserPreferences.enableMultiServerLibraries)}|'
      '${_prefs.effectiveMergeLibrariesByType}';

  String get _librariesKey =>
      '${_prefs.activeProfileScopeSuffix()}|$_librarySource';

  // Collapses a burst of change notifications, like the settings sync
  // applying a whole profile, into a single library reload.
  void _scheduleLibrariesReload() {
    _librariesReloadDebounce?.cancel();
    _librariesReloadDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!_disposed) _loading = _loadLibraries();
    });
  }

  void _loadUser() {
    final user = _userRepo.currentUser;
    _userName = user?.name ?? '';
    if (user == null) {
      _userImageUrl = null;
      return;
    }
    try {
      _userImageUrl = taggedUserImageUrl(
        GetIt.instance<MediaServerClient>(),
        user,
      );
    } catch (_) {
      _userImageUrl = null;
    }
  }

  Future<void> _loadLibraries() async {
    final key = _librariesKey;
    try {
      final useMultiServer = _prefs.get(
        UserPreferences.enableMultiServerLibraries,
      );
      final libs = useMultiServer
          ? await GetIt.instance<MultiServerRepository>()
              .getAggregatedLibraries()
          : await _viewsRepo.getUserViews();

      final filtered = useMultiServer
          ? await GetIt.instance<LibraryScopeService>()
              .withoutHiddenLibraries(libs)
          : libs;

      _lastLibraries = (key, filtered);
      if (_disposed) return;
      if (_librariesLoaded && _sameLibraries(_libraries, filtered)) return;
      _libraries = filtered;
      _librariesLoaded = true;
      notifyListeners();
    } catch (_) {}
  }

  static bool _sameLibraries(
    List<AggregatedLibrary> a,
    List<AggregatedLibrary> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    _prefs.removeListener(_onPrefsChanged);
    try {
      _viewsRepo.removeListener(_scheduleLibrariesReload);
      _pluginSync?.removeListener(_onPrefsChanged);
      _messages?.removeListener(notifyListeners);
      _savedMedia?.removeListener(notifyListeners);
    } catch (_) {}
    _userSub?.cancel();
    _librariesReloadDebounce?.cancel();
    super.dispose();
  }
}
