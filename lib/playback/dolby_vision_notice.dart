import 'package:flutter/foundation.dart';

import '../util/platform_detection.dart';

/// Which part of the chain can't show Dolby Vision.
enum DolbyVisionNoticeCause {
  /// The box has no Dolby Vision decoder, as on the 2015 Shield.
  device,

  /// The box decodes it, but the TV or what sits between (a soundbar, an
  /// HDMI switch) doesn't report Dolby Vision.
  display,
}

/// A Dolby Vision title is about to play as HDR10 on a device or TV without
/// Dolby Vision. Playback sets it on the way in; the player shows its notice
/// once and clears it.
abstract final class DolbyVisionNotice {
  static final pending = ValueNotifier<DolbyVisionNoticeCause?>(null);

  static DolbyVisionNoticeCause get cause =>
      PlatformDetection.supportsHevcDolbyVision
      ? DolbyVisionNoticeCause.display
      : DolbyVisionNoticeCause.device;
}
