import 'dart:ui';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:get_it/get_it.dart';

import '../preference/preference_constants.dart';
import '../preference/user_preferences.dart';
import '../util/media_source_summary.dart';
import '../util/pc_monitor.dart';
import '../util/platform_detection.dart';
import 'buffering_quality_watcher.dart';

/// Which copy Auto plays on a PC: the best one the monitor can show in full.
/// A 4K copy plays on a smaller monitor only when it's the only one, or when
/// the viewer picked it.
abstract final class PcAutoVersion {
  @visibleForTesting
  static Size? Function() monitorSize = pcMonitorSize;

  /// Whether Auto passes over 4K copies here. A resolution set in Settings is
  /// the viewer's own choice and stands.
  static bool get avoids4k {
    if (!PlatformDetection.isPc) return false;
    final resolution = GetIt.instance<UserPreferences>().get(
      UserPreferences.maxVideoResolution,
    );
    final monitor = monitorSize();
    return resolution == MaxVideoResolution.auto &&
        monitor != null &&
        !_shows4k(monitor);
  }

  static bool _shows4k(Size monitor) =>
      monitor.longestSide >= 3800 && monitor.shortestSide >= 2000;

  static bool is4k(Map<String, dynamic> source) {
    final (width, height) = _pixels(source);
    return isUltraHd(width: width, height: height);
  }

  /// The largest of [sources] under 4K, or null when none is known to be.
  static Map<String, dynamic>? bestUnder4k(
    Iterable<Map<String, dynamic>> sources,
  ) {
    int area(Map<String, dynamic> source) {
      final (width, height) = _pixels(source);
      return width * height;
    }

    num bitrate(Map<String, dynamic> source) => source['Bitrate'] as num? ?? 0;

    final fitting = [
      for (final source in sources)
        if (area(source) > 0 && !is4k(source)) source,
    ];
    if (fitting.isEmpty) return null;
    return fitting.reduce((a, b) {
      final larger = area(b).compareTo(area(a));
      return (larger != 0 ? larger : bitrate(b).compareTo(bitrate(a))) > 0
          ? b
          : a;
    });
  }

  static (int, int) _pixels(Map<String, dynamic> source) {
    final video = mediaSourceStreams(
      source,
    ).where((stream) => stream['Type'] == 'Video').firstOrNull;
    return (
      (video?['Width'] as num?)?.toInt() ?? 0,
      (video?['Height'] as num?)?.toInt() ?? 0,
    );
  }
}
