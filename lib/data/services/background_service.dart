import 'dart:async';
import 'dart:math';

import 'package:get_it/get_it.dart';

import '../../data/models/aggregated_item.dart';
import '../../preference/user_preferences.dart';
import '../../ui/widgets/image_source.dart';
import 'clean_backdrop_service.dart';
import 'connectivity_service.dart';
import 'media_server_client_factory.dart';

enum BlurContext { details, browsing, none }

class BackgroundService {
  static const backdropMaxWidth = 1920;

  // Item types whose art is a cover, not a backdrop, so the backdrop layer
  // falls back to their primary image.
  static const _audioTypes = {
    'Audio',
    'AudioBook',
    'MusicAlbum',
    'MusicArtist',
    'AlbumArtist',
  };

  // Decode width for a blurred backdrop, alongside backdropMaxWidth for the
  // unblurred case. The classic detail and library screens decode at these
  // explicit widths.
  static const backdropBlurredDecodeWidth = 640;
  static const slideshowDuration = Duration(seconds: 30);
  static const _detailsIntervalsMs = {5000, 10000, 15000, 30000};
  static const transitionDuration = Duration(milliseconds: 800);

  BackgroundService({Random? random}) : _random = random ?? Random();

  final Random _random;
  final _backgroundController = StreamController<String?>.broadcast();
  final _blurContextController = StreamController<BlurContext>.broadcast();

  List<String> _backgrounds = [];
  int _currentIndex = 0;
  Timer? _slideshowTimer;
  String? _currentUrl;
  BlurContext _blurContext = BlurContext.none;
  // Counts backdrop requests, so a late TMDB answer never overrides a newer one.
  int _request = 0;

  /// Numbers the latest request, so a page can tell its own backdrop from
  /// another page's.
  int get request => _request;

  String? get currentUrl => _currentUrl;
  BlurContext get blurContext => _blurContext;
  Stream<String?> get backgroundStream => _backgroundController.stream;
  Stream<BlurContext> get blurContextStream => _blurContextController.stream;

  void setBackground(
    AggregatedItem? item, {
    BlurContext context = BlurContext.details,
  }) {
    _blurContext = context;
    if (item == null) return clearBackgrounds();
    final request = ++_request;

    _blurContextController.add(context);
    final urls = backdropUrlsFor(item);
    if (context == BlurContext.browsing) {
      // Home shows one clean picture: a title's landscape Thumb is plain art,
      // where later backdrops often carry a server's rating overlays.
      // TMDB's textless backdrop comes first, since the server's art can
      // carry a third party's overlay. The last backdrop stays up until it
      // answers, and the show page then opens on the same picture.
      final thumb = _thumbUrlFor(item);
      final server = [?thumb, ?urls.firstOrNull].take(1).toList();
      final apiKey = _prefs?.effectiveTmdbApiKey ?? '';
      if (apiKey.isEmpty) return _loadBackgrounds(server);
      CleanBackdropService.instance.forItem(item, apiKey).then((art) {
        if (request != _request) return;
        final clean = art?.backdrop;
        _loadBackgrounds(clean != null ? [clean] : server);
      });
      return;
    }
    _loadBackgrounds(urls);
  }

  /// The item's landscape Thumb, or its series' for an episode.
  String? _thumbUrlFor(AggregatedItem item) {
    final client = GetIt.instance<MediaServerClientFactory>()
        .clientForServerOrActive(item.serverId);
    final ownTag = item.thumbImageTag;
    if (ownTag != null && item.type != 'Episode') {
      return client.imageApi.getThumbImageUrl(
        item.id,
        maxWidth: backdropMaxWidth,
        tag: ownTag,
      );
    }
    final parentId = item.rawData['ParentThumbItemId']?.toString();
    final parentTag = item.rawData['ParentThumbImageTag'] as String?;
    if (parentId != null && parentTag != null) {
      return client.imageApi.getThumbImageUrl(
        parentId,
        maxWidth: backdropMaxWidth,
        tag: parentTag,
      );
    }
    return null;
  }

  /// The clean picture [setBackground] shows behind [item] on Home, for a page
  /// that draws it itself.
  Future<String?> browsingArtFor(AggregatedItem item) async {
    final server = _thumbUrlFor(item) ?? backdropUrlsFor(item).firstOrNull;
    final apiKey = _prefs?.effectiveTmdbApiKey ?? '';
    if (apiKey.isEmpty) return server;
    final art = await CleanBackdropService.instance.forItem(item, apiKey);
    return art?.backdrop ?? server;
  }

  /// The artwork [setBackground] would show behind [item], best first.
  List<String> backdropUrlsFor(AggregatedItem item) {
    final client = GetIt.instance<MediaServerClientFactory>()
        .clientForServerOrActive(item.serverId);
    final urls = <String>[];

    final isOffline =
        GetIt.instance.isRegistered<ConnectivityService>() &&
        !GetIt.instance<ConnectivityService>().canReachServer;

    final backdropTags = item.backdropImageTags;
    if (backdropTags.isNotEmpty) {
      final limit = isOffline ? 1 : backdropTags.length;
      for (var i = 0; i < limit; i++) {
        urls.add(client.imageApi.getBackdropImageUrl(
          item.id,
          maxWidth: backdropMaxWidth,
          index: i,
          tag: backdropTags[i],
        ));
      }
    }

    if (urls.isEmpty) {
      final parentBackdropId = item.parentBackdropItemId;
      final parentTags = item.parentBackdropImageTags;
      if (parentBackdropId != null && parentTags.isNotEmpty) {
        final limit = isOffline ? 1 : parentTags.length;
        for (var i = 0; i < limit; i++) {
          urls.add(client.imageApi.getBackdropImageUrl(
            parentBackdropId,
            maxWidth: backdropMaxWidth,
            index: i,
            tag: parentTags[i],
          ));
        }
      }
    }

    // External rows carry artwork as a URL or a TMDB path rather than as
    // Jellyfin image tags. Network and studio tiles are left out because their
    // artwork is a duotone logo, which washes out behind the library.
    final filterType = item.rawData['FilterType'];
    final isLogoTile = filterType == 'network' || filterType == 'studio';
    if (urls.isEmpty && !isLogoTile) {
      final backdropPath = item.rawData['BackdropPath'] as String?;
      if (backdropPath != null && backdropPath.isNotEmpty) {
        if (backdropPath.startsWith('http')) {
          urls.add(backdropPath);
        } else if (backdropPath.startsWith('/')) {
          urls.add('https://image.tmdb.org/t/p/w1280$backdropPath');
        }
      }
    }

    // Albums, artists, and tracks carry no backdrop art, so fall back to their
    // cover blurred behind the library rather than clearing to nothing.
    if (urls.isEmpty && _audioTypes.contains(item.type)) {
      final primaryTag = item.primaryImageTag;
      if (primaryTag != null && primaryTag.isNotEmpty) {
        urls.add(client.imageApi.getPrimaryImageUrl(
          item.id,
          maxWidth: backdropMaxWidth,
          tag: primaryTag,
        ));
      } else {
        final albumId = item.rawData['AlbumId']?.toString();
        final albumTag = item.rawData['AlbumPrimaryImageTag'] as String?;
        if (albumId != null && albumTag != null && albumTag.isNotEmpty) {
          urls.add(client.imageApi.getPrimaryImageUrl(
            albumId,
            maxWidth: backdropMaxWidth,
            tag: albumTag,
          ));
        }
      }
    }

    return urls;
  }

  void setBackgroundUrl(String url, {BlurContext context = BlurContext.browsing}) {
    _request++;
    _blurContext = context;
    _blurContextController.add(context);
    _loadBackgrounds([url]);
  }

  void clearBackgrounds() {
    _request++;
    final previousUrls = List<String>.from(_backgrounds);
    _slideshowTimer?.cancel();
    _backgrounds = [];
    _currentUrl = null;
    _backgroundController.add(null);
    _evictBackgrounds(previousUrls);
  }

  UserPreferences? get _prefs => GetIt.instance.isRegistered<UserPreferences>()
      ? GetIt.instance<UserPreferences>()
      : null;

  bool get _shufflesDetails {
    final pref = UserPreferences.detailsBackdropShuffle;
    return _blurContext == BlurContext.details &&
        (_prefs?.get(pref) ?? pref.defaultValue);
  }

  Duration get _slideDuration {
    if (_blurContext != BlurContext.details) return slideshowDuration;
    final pref = UserPreferences.detailsBackdropIntervalMs;
    final ms = _prefs?.get(pref) ?? pref.defaultValue;
    return Duration(
      milliseconds: _detailsIntervalsMs.contains(ms) ? ms : pref.defaultValue,
    );
  }

  // Keeping the backdrop on screen first stops it jumping when focus moves
  // between episodes that share their series' backdrops.
  void _shuffle({String? keep, String? avoid}) {
    if (!_shufflesDetails || _backgrounds.length < 2) return;
    _backgrounds.shuffle(_random);
    if (keep != null && _backgrounds.remove(keep)) _backgrounds.insert(0, keep);
    if (_backgrounds.first == avoid) _backgrounds.add(_backgrounds.removeAt(0));
  }

  void _loadBackgrounds(List<String> urls) {
    final uniqueUrls = urls.where((u) => u.isNotEmpty).toSet().toList();
    if (uniqueUrls.isEmpty) return clearBackgrounds();
    _slideshowTimer?.cancel();
    _backgrounds = uniqueUrls;
    _shuffle(keep: _currentUrl);
    _currentIndex = 0;
    _update();
  }

  void _update() {
    if (_currentIndex >= _backgrounds.length) {
      _shuffle(avoid: _currentUrl);
      _currentIndex = 0;
    }
    _currentUrl = _backgrounds[_currentIndex];
    _backgroundController.add(_currentUrl);

    if (_backgrounds.length > 1) {
      _slideshowTimer?.cancel();
      _slideshowTimer = Timer(_slideDuration, () {
        _currentIndex++;
        _update();
      });
    }
  }

  void dispose() {
    _slideshowTimer?.cancel();
    _backgroundController.close();
    _blurContextController.close();
  }

  void _evictBackgrounds(Iterable<String> urls) {
    // Every backdrop widget builds its provider through ArtworkDecode, which
    // remembers the sizes each URL was decoded at, so this drops the entries
    // that were actually inserted rather than guessing at widths. Handing a
    // ResizeImage straight to imageCache.evict never matched anything: the
    // cache is keyed by what obtainKey returns, and for a ResizeImage that is
    // a ResizeImageKey, not the ResizeImage itself.
    for (final url in urls) {
      unawaited(ArtworkDecode.evict(url));
    }
  }
}
