import 'dart:async';

import 'package:app_links/app_links.dart';

import '../../ui/navigation/destinations.dart';
import '../../util/platform_detection.dart';

/// Routes OS-registered `embx://` deep links into the app. tvOS and web
/// are gated off, they have no app_links backend.
class DeepLinkService {
  StreamSubscription<Uri>? _subscription;

  static bool get _enabled =>
      !PlatformDetection.isWeb && !PlatformDetection.isAppleTV;

  /// Starts listening for `embx://` links, including the one the app was
  /// launched with. [onRoute] receives an in-app route path.
  void startListener(void Function(String route) onRoute) {
    if (!_enabled) return;
    _subscription?.cancel();
    // uriLinkStream replays the launch link before live ones, so this is both
    // the cold-start and the warm path.
    _subscription = AppLinks().uriLinkStream.listen(
      (uri) {
        final route = routeForDeepLink(uri);
        if (route != null) onRoute(route);
      },
      onError: (_) {},
    );
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
  }

  /// Resolves an `embx://` (or older `moonfin://`) deep link into an in-app route path, or null if
  /// the link isn't recognized.
  ///
  /// Recognized forms:
  ///  - `embx://item?id=<itemId>[&serverId=<serverId>][&userId=<userId>]`
  ///  - `embx://play?id=<itemId>[&serverId=<serverId>][&userId=<userId>]`
  ///    (starts playback)
  ///  - `embx://home[?serverId=<serverId>][&userId=<userId>]` (opens Home,
  ///    as that user when one is given)
  ///  - `embx://search[?query=<text>]` (opens search, with the query text
  ///    when there is one)
  ///  - `embx://library?id=<libraryId>` (opens the library the way its
  ///    sidebar entry does)
  ///  - `embx://favorites` and `embx://settings`
  ///  - `embx://live-tv`, `embx://live-tv/guide` and
  ///    `embx://live-tv/recordings`, for remapping remote buttons the
  ///    system keeps from apps (Guide, DVR). A plain link opens the guide, as
  ///    the Live TV button does.
  ///
  /// `userId` optionally pins a stored user, skipping the profile picker on a
  /// cold start and switching to that user when another one is signed in. It
  /// is only honored for users already signed in on this device, and never
  /// bypasses a PIN, an always-authenticate setting or Kids Mode. On a home
  /// link those ask for the PIN or the login rather than staying on the
  /// signed-in user.
  static String? routeForDeepLink(Uri uri) {
    if (uri.scheme != 'embx' && uri.scheme != 'moonfin') return null;
    if (uri.host == 'search') {
      final searchQuery = uri.queryParameters['query'];
      if (searchQuery == null || searchQuery.isEmpty) {
        return Destinations.search;
      }
      return '/search?query=${Uri.encodeComponent(searchQuery)}';
    }
    if (uri.host == 'favorites') return Destinations.allFavorites;
    if (uri.host == 'settings') return Destinations.settings;
    if (uri.host == 'live-tv') {
      return switch (uri.path) {
        '' || '/' || '/guide' => Destinations.liveTvGuide,
        '/recordings' => Destinations.liveTvRecordings,
        _ => null,
      };
    }
    final isHome = uri.host == 'home';
    final id = uri.queryParameters['id'];
    if (!isHome && (id == null || id.isEmpty)) return null;
    // The navigator looks the library up to pick its screen.
    if (uri.host == 'library') {
      return Destinations.library(Uri.encodeComponent(id!));
    }
    final serverId = uri.queryParameters['serverId'];
    final userId = uri.queryParameters['userId'];
    final params = <String, String>{
      if (serverId != null && serverId.isNotEmpty) 'serverId': serverId,
      if (userId != null && userId.isNotEmpty) 'userId': userId,
      if (uri.host == 'play') 'autoPlay': 'true',
    };
    final query = params.entries
        .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final path = isHome ? Destinations.home : '/item/${Uri.encodeComponent(id!)}';
    return query.isEmpty ? path : '$path?$query';
  }
}
