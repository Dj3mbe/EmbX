import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../data/models/aggregated_item.dart';
import '../../data/services/clean_backdrop_service.dart';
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

/// The same on Windows, where the mouse can go to any card on the screen next.
Iterable<int> pcHeroLogoOrder(int index, int length) => [
  index,
  for (var n = 1; n <= pcHeroLogoReach; n++) ...[index + n, index - n],
].where((i) => i >= 0 && i < length);

const pcHeroLogoReach = 8;

/// The part of a [width] by [height] RGBA picture that isn't clear, in
/// fractions of it. The whole picture when nothing shows.
Rect visiblePart(Uint8List rgba, int width, int height) {
  // Fainter than this is a glow or a soft shadow, not the lettering.
  const faint = 40;
  var left = width, top = height, right = -1, bottom = -1;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (rgba[(y * width + x) * 4 + 3] <= faint) continue;
      if (x < left) left = x;
      if (x > right) right = x;
      if (y < top) top = y;
      bottom = y;
    }
  }
  if (right < 0) return const Rect.fromLTWH(0, 0, 1, 1);
  return Rect.fromLTRB(
    left / width,
    top / height,
    (right + 1) / width,
    (bottom + 1) / height,
  );
}

/// A title's artwork, and the part of the picture it fills.
typedef HeroLogo = ({ImageProvider image, Rect content});

/// TMDB's artwork of the titles in Home's hero, decoded before it is needed.
/// Never the server's, which can have ratings stamped on it.
abstract final class HeroLogos {
  static const _measureWait = Duration(seconds: 2);
  static const _whole = Rect.fromLTWH(0, 0, 1, 1);

  static int _round = 0;

  /// The part each address's picture fills, measured once.
  static final _content = <String, Rect>{};

  /// Off on a device short on memory: the hero keeps its lettering there.
  static bool available(UserPreferences prefs) =>
      PlatformDetection.isTV &&
      prefs.effectiveTmdbApiKey.isNotEmpty &&
      prefs.resolveDevicePerformanceTier() != DevicePerformanceTier.reduced;

  static bool enabled(UserPreferences prefs) =>
      prefs.get(UserPreferences.homeTitleArt) && available(prefs);

  /// [item]'s artwork when it can be drawn this frame, else null.
  static HeroLogo? ready(AggregatedItem item) {
    final url = _knownUrl(item);
    final content = _content[url];
    if (url == null || content == null) return null;
    final provider = _provider(url);
    return _isDecoded(provider) ? (image: provider, content: content) : null;
  }

  /// Why [ready] has nothing for [item], for the Lab readout.
  static String missing(AggregatedItem item, UserPreferences prefs) {
    if (!prefs.get(UserPreferences.homeTitleArt)) return 'switched off';
    if (!available(prefs)) return 'not on this device';
    final url = _knownUrl(item);
    if (url == null) {
      final failure = CleanBackdropService.instance.lastFailure;
      return failure.isEmpty ? 'no address' : 'no address, $failure';
    }
    if (_content[url] == null) return 'not loaded';
    return 'loaded, then dropped';
  }

  /// The address TMDB has already given for [item]'s artwork.
  static String? _knownUrl(AggregatedItem item) {
    final tmdb = CleanBackdropService.instance;
    final tmdbId = switch (item.type) {
      'Movie' || 'Series' => CleanBackdropService.tmdbIdOf(item.rawData),
      'Episode' || 'Season' => tmdb.knownShowTmdbId(item.seriesId ?? ''),
      _ => null,
    };
    if (tmdbId == null) return null;
    return tmdb
        .answered(
          type: item.type == 'Movie' ? 'movie' : 'tv',
          tmdbId: tmdbId,
        )
        ?.logo;
  }

  static Future<String?> _findUrl(
    AggregatedItem item,
    UserPreferences prefs,
  ) async {
    final art = await CleanBackdropService.instance.forItem(
      item,
      prefs.effectiveTmdbApiKey,
    );
    return art?.logo;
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

  static Future<HeroLogo?> load(
    AggregatedItem item,
    UserPreferences prefs, {
    ImageFetchPriority priority = ImageFetchPriority.low,
  }) async {
    final url = await _findUrl(item, prefs);
    if (url == null) return null;
    final provider = _provider(url, priority);
    final known = _content[url];
    if (known != null && _isDecoded(provider)) {
      return (image: provider, content: known);
    }

    final done = Completer<ui.Image?>();
    final stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    void finish(ui.Image? result) {
      stream.removeListener(listener);
      done.isCompleted ? result?.dispose() : done.complete(result);
    }

    listener = ImageStreamListener((info, _) {
      final image = info.image.clone();
      info.dispose();
      finish(image);
    }, onError: (_, _) => finish(null));
    stream.addListener(listener);
    final image = await done.future;
    if (image == null) return null;
    try {
      final content = _content[url] ??= await _measure(
        image,
      ).timeout(_measureWait);
      return (image: provider, content: content);
    } catch (_) {
      // Drawn untrimmed rather than not at all.
      return (image: provider, content: _content[url] = _whole);
    } finally {
      image.dispose();
    }
  }

  /// Read off a small copy: getting a full picture's pixels back is slow.
  static Future<Rect> _measure(ui.Image image) async {
    const width = 128;
    final height = (width * image.height / image.width).ceil().clamp(1, 256);
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final small = await picture.toImage(width, height);
    picture.dispose();
    final pixels = await small.toByteData();
    small.dispose();
    return pixels == null
        ? const Rect.fromLTWH(0, 0, 1, 1)
        : visiblePart(pixels.buffer.asUint8List(), width, height);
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
