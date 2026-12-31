import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../util/image_fetch_priority.dart';
import 'image_source.dart';

/// The page colour BK and Silo give a title page: a dark tint of the picture's
/// average colour, always about as bright, so the picture melts into the page
/// (AmbientBackdropTint.kt and tvDetailPageSurfaceColor).
abstract final class BackdropTint {
  /// Before the picture is in, and for a title without one.
  static const plain = Color.from(
    alpha: 1,
    red: 0.04 * _strength,
    green: 0.12 * _strength,
    blue: 0.14 * _strength,
  );

  static const _strength = 0.42;
  static const _brightness = 0.22;
  static const _kept = 256;
  static final _known = <String, Color>{};

  /// The colour already found for the picture at [url].
  static Color? known(String? url) => _known[url];

  static Future<Color?> of(String url) async {
    final known = _known[url];
    if (known != null) return known;
    // A copy this small is quick to read, and the picture itself is on disk by
    // the time the page has drawn it.
    final provider = offlineAwareImageProvider(
      url,
      maxWidth: 64,
      headers: artworkFetchHeaders(url, ImageFetchPriority.high),
    );
    final done = Completer<Uint8List?>();
    final stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener((info, _) async {
      stream.removeListener(listener);
      Uint8List? pixels;
      try {
        final data = await info.image.toByteData();
        pixels = data?.buffer.asUint8List();
      } catch (_) {
        // The plain colour does.
      } finally {
        info.dispose();
      }
      if (!done.isCompleted) done.complete(pixels);
    }, onError: (_, _) {
      stream.removeListener(listener);
      if (!done.isCompleted) done.complete(null);
    });
    stream.addListener(listener);
    final pixels = await done.future;
    final color = pixels == null ? null : fromPixels(pixels);
    if (color == null) return null;
    if (_known.length >= _kept) _known.remove(_known.keys.first);
    return _known[url] = color;
  }

  /// The page colour for a picture's RGBA [pixels].
  static Color? fromPixels(Uint8List pixels) {
    final count = pixels.length ~/ 4;
    if (count == 0) return null;
    var red = 0, green = 0, blue = 0;
    for (var i = 0; i + 3 < pixels.length; i += 4) {
      red += pixels[i];
      green += pixels[i + 1];
      blue += pixels[i + 2];
    }
    final (r, g, b) = (
      red / count / 255,
      green / count / 255,
      blue / count / 255,
    );
    final bright = 0.2126 * r + 0.7152 * g + 0.0722 * b;
    final scale = bright <= 0.001
        ? 0.0
        : _brightness / math.max(bright, bright > _brightness ? bright : 0.05);
    double tint(double channel) => (channel * scale).clamp(0.0, 1.0) * _strength;
    return Color.from(alpha: 1, red: tint(r), green: tint(g), blue: tint(b));
  }
}
