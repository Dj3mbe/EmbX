import 'dart:async';

import 'package:flutter/services.dart';

import '../../util/platform_detection.dart';

/// BK's startup splash: its video plays natively over the app
/// (StartupSplashVideo.kt) while Flutter starts and Home loads underneath.
abstract final class StartupSplash {
  static const _channel = MethodChannel('embx/splash');
  static bool _finished = false;

  /// Home (or a sign-in, PIN or warning screen) is ready: the splash ends
  /// once its video has played. Safe to call at any time, any number of
  /// times.
  static void finish() {
    if (_finished || !PlatformDetection.isAndroid) return;
    _finished = true;
    unawaited(
      _channel.invokeMethod<void>('finish').catchError((Object _) {}),
    );
  }
}
