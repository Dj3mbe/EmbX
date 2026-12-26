import 'package:flutter/services.dart';

import '../util/platform_detection.dart';

/// The caption style set in Android's own accessibility settings, which
/// "Use system captions" draws subtitles in. Read at start and on every
/// resume, since it is changed outside the app.
class SystemCaptionStyle {
  const SystemCaptionStyle({
    required this.fontScale,
    required this.foreground,
    required this.background,
    required this.edgeType,
    required this.edgeColor,
  });

  static const _channel = MethodChannel('com.bingekings.embx.androidtv/platform');

  /// Android's CaptionStyle edge types.
  static const edgeOutline = 1;
  static const edgeDropShadow = 2;
  static const edgeRaised = 3;
  static const edgeDepressed = 4;

  /// The style last read, or null off Android or before the first read.
  static SystemCaptionStyle? current;

  final double fontScale;
  final int foreground;
  final int background;
  final int edgeType;
  final int edgeColor;

  static Future<void> refresh() async {
    if (!PlatformDetection.isAndroid) return;
    try {
      final map = await _channel.invokeMapMethod<String, Object?>(
        'captionStyle',
      );
      if (map == null) return;
      // A window colour shows behind the whole line where the background
      // only sits behind the text, and subtitles draw a single box.
      int argb(String key, int fallback) =>
          (map[key] as int? ?? fallback) & 0xFFFFFFFF;
      final background = argb('background', 0);
      final window = argb('window', 0);
      current = SystemCaptionStyle(
        fontScale: (map['fontScale'] as num?)?.toDouble() ?? 1,
        foreground: argb('foreground', 0xFFFFFFFF),
        background: (background >> 24) > 0 ? background : window,
        edgeType: map['edgeType'] as int? ?? 0,
        edgeColor: argb('edgeColor', 0xFF000000),
      );
    } catch (_) {}
  }
}
