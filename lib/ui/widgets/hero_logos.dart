import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../data/models/aggregated_item.dart';
import '../../data/services/clean_backdrop_service.dart';
import '../../preference/detail_section_layout.dart';
import '../../preference/user_preferences.dart';
import '../../util/device_performance.dart';
import '../../util/image_fetch_priority.dart';
import '../../util/platform_detection.dart';
import 'offline_aware_image.dart';

/// Where to look around [index] in a row of [length], nearest first and
/// further ahead than behind.
Iterable<int> heroLogoOrder(int index, int length) => const [
  0,
  1,
  -1,
  2,
  3,
  4,
  -2,
].map((offset) => index + offset).where((i) => i >= 0 && i < length);

/// TMDB's artwork of the titles in Home's hero, decoded before it is needed.
/// Never the server's, which can have ratings stamped on it.
abstract final class HeroLogos {
  static int _round = 0;

  /// Off on a device short on memory: the hero keeps its lettering there.
  static bool enabled(UserPreferences prefs) =>
      PlatformDetection.isTV &&
      prefs.effectiveTmdbApiKey.isNotEmpty &&
      prefs.resolveDevicePerformanceTier() != DevicePerformanceTier.reduced &&
      DetailSectionVisibility.of(prefs).shows(DetailSection.logo);

  /// [item]'s artwork when it can be drawn this frame, else null.
  static ImageProvider? ready(AggregatedItem item) {
    final tmdb = CleanBackdropService.instance;
    final tmdbId = switch (item.type) {
      'Movie' || 'Series' => CleanBackdropService.tmdbIdOf(item.rawData),
      'Episode' || 'Season' => tmdb.knownShowTmdbId(item.seriesId ?? ''),
      _ => null,
    };
    if (tmdbId == null) return null;
    final url = tmdb
        .answered(
          type: item.type == 'Movie' ? 'movie' : 'tv',
          tmdbId: tmdbId,
        )
        ?.logo;
    if (url == null) return null;
    final provider = _provider(url);
    return _isDecoded(provider) ? provider : null;
  }

  /// Gets [items] ready one at a time, behind every picture on screen. A newer
  /// call takes over from an older one.
  static Future<void> warm(
    Iterable<AggregatedItem> items,
    UserPreferences prefs,
  ) async {
    final round = ++_round;
    for (final item in items) {
      await load(item, prefs);
      if (round != _round) return;
    }
  }

  static Future<ImageProvider?> load(
    AggregatedItem item,
    UserPreferences prefs, {
    ImageFetchPriority priority = ImageFetchPriority.low,
  }) async {
    final art = await CleanBackdropService.instance.forItem(
      item,
      prefs.effectiveTmdbApiKey,
    );
    final url = art?.logo;
    if (url == null) return null;
    final provider = _provider(url, priority);
    if (_isDecoded(provider)) return provider;

    final done = Completer<ImageProvider?>();
    final stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    void finish(ImageProvider? result) {
      stream.removeListener(listener);
      if (!done.isCompleted) done.complete(result);
    }

    listener = ImageStreamListener((image, _) {
      image.dispose();
      finish(provider);
    }, onError: (_, _) => finish(null));
    stream.addListener(listener);
    return done.future;
  }

  static ImageProvider _provider(
    String url, [
    ImageFetchPriority priority = ImageFetchPriority.normal,
  ]) => offlineAwareImageProvider(
    url,
    headers: artworkFetchHeaders(url, priority),
  );

  static bool _isDecoded(ImageProvider provider) {
    final status = PaintingBinding.instance.imageCache.statusForKey(provider);
    return !status.pending && (status.keepAlive || status.live);
  }
}
