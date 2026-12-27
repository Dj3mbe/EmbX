import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import '../../util/platform_detection.dart';

extension NavigationX on BuildContext {
  void popOrHome() {
    final router = GoRouter.of(this);

    if (!mounted) return;

    if (router.canPop()) {
      try {
        router.pop();
        return;
      } catch (_) {}
    }
    router.go(Destinations.home);
  }

  /// [replace] opens [route] in place of the page on top, so moving between
  /// tabs doesn't pile pages up.
  void navigateTopLevel(String route, {bool replace = false}) {
    final router = GoRouter.of(this);
    if (!mounted) return;

    if (PlatformDetection.isWeb) {
      router.go(route);
      return;
    }
    // On a TV a top bar page always sits straight on Home, as BK's do, so Back
    // goes Home instead of through every page visited. Both steps land in one
    // frame, so Home is never drawn in between.
    if (PlatformDetection.isTV &&
        router.routerDelegate.currentConfiguration.matches.length > 1) {
      router.go(Destinations.home);
    }
    if (replace && router.canPop()) {
      router.pushReplacement(route);
    } else {
      router.push(route);
    }
  }
}

class Destinations {
  const Destinations._();

  // Auth
  static const startup = '/';
  static const serverSelect = '/server-select';
  static const embyConnect = '/emby-connect';
  static const webDiagnostics = '/_diag';

  static String webDiagnosticsRoute({
    String? reason,
    String? targetUrl,
    String? detail,
  }) {
    final trimmedDetail = (detail ?? '').trim();
    final safeDetail = trimmedDetail.length > 220
        ? '${trimmedDetail.substring(0, 220)}...'
        : trimmedDetail;

    final params = <String, String>{
      if (reason != null && reason.isNotEmpty) 'reason': reason,
      if (targetUrl != null && targetUrl.isNotEmpty) 'url': targetUrl,
      if (safeDetail.isNotEmpty) 'detail': safeDetail,
    };
    if (params.isEmpty) {
      return webDiagnostics;
    }
    return Uri(path: webDiagnostics, queryParameters: params).toString();
  }

  static const server = '/server';
  static const login = '/login';

  /// First-run setup. Sits between login and home the first time a user lands
  /// on a server, and is reachable again from About afterwards.
  static const setup = '/setup';

  // General
  static const home = '/home';

  static const search = '/search';

  /// Voice search, for when My Shows stands in for search in Kids Mode.
  static const searchVoice = '/search?typing=1&voice=1';

  // Browsing
  static const libraryBrowse = '/library/:libraryId';
  static const allGenres = '/genres';
  static const allFavorites = '/favorites';

  /// The shows on the server by air date.
  static const calendar = '/calendar';
  static const calendarMonth = '/calendar/month';

  /// The notification history. A quiet hours summary push opens it.
  static const notifications = '/notifications';
  static const kidsAsk = '/kids-ask/:id';

  static const kidsShows = '/kids/shows';
  static const kidsMovies = '/kids/movies';

  static const folderBrowse = '/folder/:folderId';
  static const collectionBrowse = '/collection/:collectionId';

  /// A Home or library row's Explore all page, opened with the row as extra.
  static const rowTitles = '/row';
  static const libraryViewRoute = '/library-view/:libraryId';
  static const genreBrowse = '/genre/:genreName';
  static const studioBrowse = '/studio/:studioName';

  // Item details
  static const itemDetail = '/item/:itemId';

  // Live TV
  static const liveTv = '/live-tv';
  static const liveTvGuide = '/live-tv/guide';
  static const liveTvSchedule = '/live-tv/schedule';
  static const liveTvRecordings = '/live-tv/recordings';
  static const liveTvSeriesRecordings = '/live-tv/series-recordings';
  static const liveTvPlayer = '/live-tv/player';

  // Playback
  static const videoPlayer = '/player/video';
  static const externalPlayer = '/player/external';
  static const photoPlayer = '/player/photo/:itemId';
  static const trailerPlayer = '/player/trailer';
  static const nextUp = '/player/next-up/:itemId';
  static const stillWatching = '/player/still-watching/:itemId';

  // Admin
  static const admin = '/admin';
  static const adminUsers = '/admin/users';
  static const adminUsersAdd = '/admin/users/add';
  static const adminUsersEdit = '/admin/users/:userId';
  static const adminLibraries = '/admin/libraries';
  static const adminLibrariesAdd = '/admin/libraries/add';
  static const adminLibrariesEdit = '/admin/libraries/:libraryId';
  static const adminSettings = '/admin/settings';
  static const adminSettingsMetadata = '/admin/settings/metadata';
  static const adminSettingsNfo = '/admin/settings/nfo';
  static const adminSettingsPlayback = '/admin/settings/playback';
  static const adminSettingsStreaming = '/admin/settings/streaming';
  static const adminSettingsNetworking = '/admin/settings/networking';
  static const adminSettingsBranding = '/admin/settings/branding';
  static const adminTasks = '/admin/tasks';
  static const adminTasksDetail = '/admin/tasks/:taskId';
  static const adminPlugins = '/admin/plugins';
  static const adminPluginsDetail = '/admin/plugins/:pluginId';
  static const adminActivity = '/admin/activity';
  static const adminDevices = '/admin/devices';
  static const adminKeys = '/admin/keys';
  static const adminBackups = '/admin/backups';
  static const adminLogs = '/admin/logs';
  static const adminLogsFile = '/admin/logs/:fileName';
  static const adminLiveTv = '/admin/live-tv';
  static const adminLiveTvChannels = '/admin/live-tv-channels';
  static const adminAnalytics = '/admin/analytics';
  static const adminAnalyticsItems = '/admin/analytics/items';
  static const adminMetadataEdit = '/admin/metadata/:itemId';
  static const adminPremiere = '/admin/premiere';
  static const adminDatabase = '/admin/database';
  static const adminCinemaIntros = '/admin/cinema-intros';
  static const adminDlna = '/admin/dlna';
  static const adminCameraUpload = '/admin/camera-upload';
  static const adminConversions = '/admin/conversions';
  static const adminGroup = '/admin/group/:groupId';

  // Settings
  static const settings = '/settings';

  /// [kind] is the collection type of a library with a Recommended page, which
  /// it then opens on unless [browse] or Home Sections says otherwise.
  static String library(
    String libraryId, {
    List<String>? includeItemTypes,
    bool favorites = false,
    String? serverId,
    String? kind,
    bool browse = false,
  }) {
    final base = '/library/$libraryId';
    final params = <String>[];
    if (includeItemTypes != null && includeItemTypes.isNotEmpty) {
      final types = includeItemTypes.map(Uri.encodeComponent).join(',');
      params.add('types=$types');
    }
    if (favorites) params.add('favorites=1');
    if (kind != null) params.add('kind=$kind');
    if (browse) params.add('view=browse');
    if (serverId != null && serverId.isNotEmpty) {
      params.add('serverId=${Uri.encodeQueryComponent(serverId)}');
    }
    if (params.isEmpty) return base;
    return '$base?${params.join('&')}';
  }

  static String libraryView(String libraryId) => '/library-view/$libraryId';
  static String libraryGenresOf(String libraryId) =>
      '/library/$libraryId/genres';
  static String libraryLettersOf(String libraryId) =>
      '/library/$libraryId/letters';
  /// [seasonContext] names the season the viewer was browsing, which is not
  /// always the item's own season: a special inlined by
  /// DisplaySpecialsWithinSeasons is listed under a regular season while still
  /// living in Specials. Carrying it keeps the episode list and the play queue
  /// on the season that was on screen. [full] opens the full page where Quick
  /// Look would open its drawer. [fromStart] has [autoPlay] skip the resume
  /// point.
  static String item(
    String itemId, {
    String? serverId,
    bool autoPlay = false,
    bool fromStart = false,
    String? seasonContext,
    bool full = false,
    String? libraryId,
  }) {
    // Encoded, so an id holding a slash or a question mark stays one segment.
    final base = '/${Uri(pathSegments: ['item', itemId]).path}';
    final params = <String>[
      if (serverId != null) 'serverId=$serverId',
      if (autoPlay) 'autoPlay=true',
      if (autoPlay && fromStart) 'fromStart=true',
      if (seasonContext != null && seasonContext.isNotEmpty)
        'seasonContext=${Uri.encodeQueryComponent(seasonContext)}',
      if (full) 'full=true',
      if (libraryId != null) 'libraryId=$libraryId',
    ];
    return params.isEmpty ? base : '$base?${params.join('&')}';
  }

  static String itemListOf(String itemId) => '/item/$itemId/list';

  static String genre(
    String genreName, {
    required String genreId,
    String? parentId,
    String? includeType,
    String? serverId,
  }) {
    final base = '/genre/${Uri.encodeComponent(genreName)}';
    final params = <String>['genreId=$genreId'];
    if (parentId != null) params.add('parentId=$parentId');
    if (includeType != null) params.add('includeType=$includeType');
    if (serverId != null && serverId.isNotEmpty) {
      params.add('serverId=${Uri.encodeComponent(serverId)}');
    }
    return '$base?${params.join('&')}';
  }

  static String studio(String studioName, {String? serverId}) {
    final base = '/studio/${Uri.encodeComponent(studioName)}';
    return serverId != null && serverId.isNotEmpty
        ? '$base?serverId=${Uri.encodeComponent(serverId)}'
        : base;
  }

  static String folder(String folderId, {String? serverId}) {
    final base = '/folder/$folderId';
    return serverId != null && serverId.isNotEmpty
        ? '$base?serverId=${Uri.encodeComponent(serverId)}'
        : base;
  }

  static String collection(String collectionId, {String? serverId}) {
    final base = '/collection/$collectionId';
    return serverId != null && serverId.isNotEmpty
        ? '$base?serverId=${Uri.encodeQueryComponent(serverId)}'
        : base;
  }

  static String photo(String itemId) => '/player/photo/$itemId';
  static String trailer({String? videoId, String? url}) {
    final params = <String, String>{
      if (videoId != null && videoId.isNotEmpty) 'videoId': videoId,
      if (url != null && url.isNotEmpty) 'url': url,
    };
    return Uri(path: trailerPlayer, queryParameters: params).toString();
  }

  static bool isLiveTvChannelType(String? type) =>
      type == 'TvChannel' || type == 'LiveTvChannel';

  static bool isLiveTvProgramType(String? type) =>
      type == 'Program' || type == 'LiveTvProgram';

  static bool isFolderType(String? type) =>
      type == 'Folder' || type == 'CollectionFolder' || type == 'UserView';

  static String liveTvChannel(String channelId) =>
      '$liveTvPlayer?channelId=${Uri.encodeQueryComponent(channelId)}';

  static String itemOrPhoto(
    String itemId, {
    String? serverId,
    String? type,
    String? channelId,
  }) {
    if (type == 'Photo') return photo(itemId);
    // Channels have no detail screen worth landing on, so go straight to
    // the live player, which resolves the lineup from the id.
    if (isLiveTvChannelType(type)) return liveTvChannel(itemId);
    // A program is only its channel's current airing. Its own id carries no
    // media sources, and asking the server for PlaybackInfo on one fails with
    // a 500, so tune the channel instead.
    if (isLiveTvProgramType(type) && channelId != null && channelId.isNotEmpty) {
      return liveTvChannel(channelId);
    }
    // Folders open their contents rather than a detail screen.
    if (isFolderType(type)) return folder(itemId, serverId: serverId);
    // A collection has its own page on a TV and a phone, and opens as the
    // same sortable grid a library does elsewhere.
    if (type == 'BoxSet') {
      if (PlatformDetection.isTV || PlatformDetection.useMobileUi) {
        return collection(itemId, serverId: serverId);
      }
      return library(
        itemId,
        includeItemTypes: const ['Movie', 'Series'],
        serverId: serverId,
      );
    }
    return item(itemId, serverId: serverId);
  }

  static String nextUpFor(String itemId) => '/player/next-up/$itemId';
  static String stillWatchingFor(String itemId) =>
      '/player/still-watching/$itemId';
  static String searchWith(String query) =>
      '/search?query=${Uri.encodeComponent(query)}';
  static String searchInLibrary(String libraryId, {String? query}) {
    final params = <String, String>{'libraryId': libraryId};
    if (query != null && query.trim().isNotEmpty) {
      params['query'] = query.trim();
    }
    return Uri(path: search, queryParameters: params).toString();
  }

  static String adminUser(String userId) => '/admin/users/$userId';
  static String adminLibrary(String libraryId) => '/admin/libraries/$libraryId';
  static String adminTask(String taskId) => '/admin/tasks/$taskId';
  static String adminPlugin(String pluginId) => '/admin/plugins/$pluginId';
  static String adminLogFile(String fileName) =>
      '/admin/logs/${Uri.encodeComponent(fileName)}';
  static String adminMetadata(String itemId) => '/admin/metadata/$itemId';
  static String adminGroupPath(String groupId) => '/admin/group/$groupId';

  /// Whether [path] is one of the full-screen player routes: video and its
  /// overlays, photos, trailers or live TV.
  static bool isPlayerRoute(String path) =>
      path.startsWith('/player/') || path == liveTvPlayer;

  /// The video player turns Escape into leaving fullscreen, so it needs the
  /// global handlers to stand aside. Every other playback screen relies on
  /// being popped from there, so treating the whole group alike leaves Escape
  /// doing nothing in a photo or a trailer.
  static bool routeReadsBackKey(String path) => path == videoPlayer;

  /// The player routes that play through the shared playback manager, so
  /// opening one replaces whatever it was playing. The trailer and photo
  /// screens bring their own players.
  static bool playsThroughPlaybackManager(String path) =>
      path == videoPlayer || path == externalPlayer || path == liveTvPlayer;

  /// Where signing out or switching user lands, with nobody signed in yet.
  static bool isSignedOutRoute(String path) =>
      path == startup ||
      path == serverSelect ||
      path == server ||
      path == login;
}
