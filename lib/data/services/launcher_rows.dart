import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../util/platform_detection.dart';

/// EmbX's rows on the TV's own home screen: its Watch Next entries and its
/// channels. They are switched off here for the app, and by WatchNextWorker's
/// ENABLED for the refresh that ran with the app closed.
abstract final class LauncherRows {
  static bool get enabled => _enabled;
  static bool _enabled = false;

  @visibleForTesting
  static set enabled(bool value) => _enabled = value;

  static const _channel = MethodChannel(
    'com.bingekings.embx.androidtv/watch_next',
  );
  static const _removedKey = 'launcher_rows_removed';

  /// Takes away what an older version put there, once per install. It only
  /// talks to the TV, so it needs no server and nobody signed in.
  static Future<void> removeOnce() async {
    if (enabled || !PlatformDetection.isAndroid || !PlatformDetection.isTV) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_removedKey) ?? false) return;
      await _channel.invokeMethod<void>('cancelPeriodic');
      await _channel.invokeMethod<void>('clear');
      // Publishing none removes the channels too. clearChannels only empties
      // them, which leaves their names in the launcher's settings.
      await _channel.invokeMethod<void>('publishChannels', {
        'channels': const <Map<String, dynamic>>[],
      });
      await prefs.setBool(_removedKey, true);
    } catch (_) {
      // Not marked as done, so the next start tries again.
    }
  }
}
