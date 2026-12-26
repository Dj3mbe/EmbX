import 'dart:ui' show Color;

import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:playback_core/playback_core.dart';

import '../data/utils/video_range_label.dart';
import '../preference/user_preferences.dart';
import '../util/platform_detection.dart';
import 'aether_backend.dart';
import 'native_apple_player_backend.dart';
import 'subtitle_appearance_options.dart';
import 'system_caption_style.dart';

const double primarySubtitleMaxOffset = 0.36;
const double secondarySubtitleMinOffset =
    PlaybackManager.secondarySubtitleMinOffset;
const double secondarySubtitleMaxOffset =
    PlaybackManager.secondarySubtitleMaxOffset;


/// Returns the stored primary offset for the active SDR/HDR profile without
/// clamping or snapping it. Legacy values remain untouched until the user edits them.
double storedPrimarySubtitleOffset(
  UserPreferences prefs,
  StreamResolutionResult? resolution,
) {
  final useHdr =
      prefs.get(UserPreferences.subtitlesHdrSeparate) &&
      isHdrOnScreen(resolution);
  return prefs.get(
    useHdr
        ? UserPreferences.subtitlesHdrOffsetPosition
        : UserPreferences.subtitlesOffsetPosition,
  );
}

/// Normalizes a user edit onto the current step grid. A legacy value outside
/// the range first snaps to the nearest boundary. An in-range off-grid value
/// snaps in the direction of the attempted edit.
double normalizeSteppedSubtitleOffsetChange({
  required double storedValue,
  required double proposedValue,
  required double min,
  required double max,
  required double step,
}) {
  double clean(double value) => ((value * 1000000).round() / 1000000)
      .clamp(min, max)
      .toDouble();

  final clampedStored = storedValue.clamp(min, max).toDouble();
  if (storedValue < min || storedValue > max || step <= 0) {
    return clean(clampedStored);
  }

  final stepIndex = (storedValue - min) / step;
  final nearest = stepIndex.roundToDouble();
  if ((stepIndex - nearest).abs() > 0.000001) {
    final direction = proposedValue.compareTo(storedValue);
    if (direction > 0) {
      return clean(min + stepIndex.ceil() * step);
    }
    if (direction < 0) {
      return clean(min + stepIndex.floor() * step);
    }
    return clean(clampedStored);
  }
  return clean(proposedValue);
}

/// Saves the primary subtitle size for the active SDR or HDR settings and reapplies
/// both subtitle styles.
Future<void> setPrimarySubtitleSize(
  PlaybackManager manager,
  UserPreferences prefs,
  double size,
) => setPrimarySubtitleAppearance(manager, prefs, fontSize: size);

Future<void> setPrimarySubtitleAppearance(
  PlaybackManager manager,
  UserPreferences prefs, {
  double? fontSize,
  double? verticalOffset,
}) async {
  if (fontSize?.isFinite == false || verticalOffset?.isFinite == false) return;
  final resolution = manager.currentResolution;
  final useHdr =
      prefs.get(UserPreferences.subtitlesHdrSeparate) &&
      isHdrOnScreen(resolution);
  if (fontSize != null) {
    await prefs.set(
      useHdr
          ? UserPreferences.subtitlesHdrTextSize
          : UserPreferences.subtitlesTextSize,
      fontSize.clamp(12.0, 48.0),
    );
  }
  if (verticalOffset != null) {
    await prefs.set(
      useHdr
          ? UserPreferences.subtitlesHdrOffsetPosition
          : UserPreferences.subtitlesOffsetPosition,
      verticalOffset.clamp(0.0, primarySubtitleMaxOffset),
    );
  }
  // Some backends default omitted colors, so send the full saved appearance.
  final style = SubtitleStyle.forResolution(prefs, manager.currentResolution);
  await manager.backend?.configureSubtitleStyle(
    textColor: style.textColor,
    backgroundColor: style.backgroundColor,
    strokeColor: style.strokeColor,
    fontSize: style.fontSize,
    fontWeight: style.fontWeight,
    verticalOffset: style.verticalOffset,
    strokeScale: style.strokeScale,
    shadowColor: style.shadowColor,
    shadowOffset: style.shadowOffset,
    shadowBlur: style.shadowBlur,
    fontFamily: style.fontFamily,
  );
  await syncSecondarySubtitleStyle(manager, prefs);
}

/// Applies the saved secondary style. A zero size adjustment and the default color
/// leave those overrides unset so they follow the primary style, including HDR changes.
Future<void> syncSecondarySubtitleStyle(
  PlaybackManager manager,
  UserPreferences prefs,
) {
  final primarySize = SubtitleStyle.forResolution(
    prefs,
    manager.currentResolution,
  ).fontSize;
  final adjustment = prefs
      .get(UserPreferences.secondarySubtitleSizeAdjustment)
      .clamp(-50.0, 50.0);
  final adjustedSize = primarySize * (1 + adjustment / 100);
  final isApple =
      manager.backend is AetherBackend || manager.backend is NativeApplePlayerBackend;
  return manager.configureSecondarySubtitleStyle(
    fontSize: adjustment == 0
        ? null
        : (isApple ? adjustedSize.clamp(12.0, 48.0).toDouble() : adjustedSize),
    verticalOffset: PlaybackManager.clampSecondarySubtitleOffset(
      prefs.get(UserPreferences.secondarySubtitleOffsetPosition),
    ),
    textColor: switch (prefs.get(UserPreferences.secondarySubtitleTextColor)) {
      -1 => null,
      final color => color,
    },
  );
}

/// Whether what reaches the screen is HDR. A transcode lands as SDR even when
/// the source was HDR, so the subtitles have to follow the output rather than
/// the file.
bool isHdrSubtitleOutput({
  required String? videoRangeType,
  required bool isTranscoding,
}) {
  if (isTranscoding) return false;
  final range = (videoRangeType ?? '').toUpperCase();
  if (range.isEmpty) return false;
  return range != 'SDR';
}

/// The kind of picture [resolution] puts on screen. Emby names the range on
/// the video stream rather than in the resolution's own field. Dolby Vision
/// counts as HDR on a TV without it, which gets the HDR10 picture.
SubtitleDynamicRange subtitleDynamicRange(StreamResolutionResult? resolution) {
  if (resolution == null) return SubtitleDynamicRange.sdr;
  final named = resolution.videoRangeType ?? '';
  final label = videoRangeLabel(
    named.isNotEmpty
        ? {'VideoRangeType': named}
        : resolution.mediaStreams.firstWhere(
            (stream) => stream['Type'] == 'Video',
            orElse: () => const {},
          ),
  );
  if (!isHdrSubtitleOutput(
    videoRangeType: label,
    isTranscoding: resolution.playMethod == StreamPlayMethod.transcode,
  )) {
    return SubtitleDynamicRange.sdr;
  }
  return label == 'Dolby Vision' && PlatformDetection.supportsDolbyVision
      ? SubtitleDynamicRange.dolbyVision
      : SubtitleDynamicRange.hdr;
}

bool isHdrOnScreen(StreamResolutionResult? resolution) =>
    subtitleDynamicRange(resolution) != SubtitleDynamicRange.sdr;

/// The subtitle appearance to draw with, taken from the normal values or the
/// HDR ones.
class SubtitleStyle {
  final int textColor;
  final int backgroundColor;
  final int strokeColor;
  final double fontSize;
  final int fontWeight;
  final double verticalOffset;

  /// The outline width as a multiple of each player's own.
  final double strokeScale;

  /// Zero for no shadow.
  final int shadowColor;

  /// Fractions of the text size.
  final double shadowOffset;
  final double shadowBlur;

  /// Empty for the player's own font.
  final String fontFamily;

  /// Percent of full brightness.
  final int brightness;

  const SubtitleStyle({
    required this.textColor,
    required this.backgroundColor,
    required this.strokeColor,
    required this.fontSize,
    required this.fontWeight,
    required this.verticalOffset,
    this.strokeScale = 1,
    this.shadowColor = 0,
    this.shadowOffset = 0,
    this.shadowBlur = 0,
    this.fontFamily = '',
    this.brightness = 100,
  });

  /// [argb] as the player shows it: darker, and just as opaque.
  Color dimmed(int argb) {
    final color = Color(argb);
    if (brightness >= 100) return color;
    final scale = brightness / 100;
    return color.withValues(
      red: color.r * scale,
      green: color.g * scale,
      blue: color.b * scale,
    );
  }

  /// Reads the appearance for whatever [resolution] is putting on screen.
  factory SubtitleStyle.forResolution(
    UserPreferences prefs,
    StreamResolutionResult? resolution,
  ) {
    final range = subtitleDynamicRange(resolution);
    return SubtitleStyle.read(
      prefs.get,
      isHdr: range != SubtitleDynamicRange.sdr,
      range: range,
    );
  }

  factory SubtitleStyle.resolve(
    UserPreferences prefs, {
    required bool isHdr,
    SubtitleDynamicRange? range,
  }) => SubtitleStyle.read(prefs.get, isHdr: isHdr, range: range);

  /// Like [SubtitleStyle.resolve], with each value taken from [get], so the
  /// settings preview can draw an option before it's saved.
  factory SubtitleStyle.read(
    T Function<T>(Preference<T> preference) get, {
    required bool isHdr,
    SubtitleDynamicRange? range,
  }) {
    final system = SystemCaptionStyle.current;
    if (system != null && get(UserPreferences.subtitlesUseSystemStyle)) {
      return SubtitleStyle._system(system, get);
    }
    final useHdr = isHdr && get(UserPreferences.subtitlesHdrSeparate);
    T pick<T>(Preference<T> base, Preference<T> hdr) => get(useHdr ? hdr : base);
    final shadowAlpha =
        get(UserPreferences.subtitlesShadowIntensity) * 255 ~/ 100;

    return SubtitleStyle(
      textColor: pick(
        UserPreferences.subtitlesTextColor,
        UserPreferences.subtitlesHdrTextColor,
      ),
      backgroundColor: pick(
        UserPreferences.subtitlesBackgroundColor,
        UserPreferences.subtitlesHdrBackgroundColor,
      ),
      strokeColor: pick(
        UserPreferences.subtitleTextStrokeColor,
        UserPreferences.subtitlesHdrTextStrokeColor,
      ),
      fontSize: pick(
        UserPreferences.subtitlesTextSize,
        UserPreferences.subtitlesHdrTextSize,
      ),
      fontWeight: pick(
        UserPreferences.subtitlesTextWeight,
        UserPreferences.subtitlesHdrTextWeight,
      ),
      verticalOffset: pick(
        UserPreferences.subtitlesOffsetPosition,
        UserPreferences.subtitlesHdrOffsetPosition,
      ).clamp(0.0, primarySubtitleMaxOffset).toDouble(),
      strokeScale: get(UserPreferences.subtitlesStrokeWidth) / 100,
      shadowColor: get(UserPreferences.subtitlesShadow) ? shadowAlpha << 24 : 0,
      shadowOffset: get(UserPreferences.subtitlesShadowOffset) * 0.02,
      shadowBlur: get(UserPreferences.subtitlesShadowBlur) * 0.02,
      fontFamily: get(UserPreferences.subtitlesFont),
      brightness: get(
        (range ??
                (isHdr ? SubtitleDynamicRange.hdr : SubtitleDynamicRange.sdr))
            .brightness,
      ),
    );
  }

  /// Android's caption style, sized from the default text size by the
  /// system's font scale. The position stays the viewer's.
  factory SubtitleStyle._system(
    SystemCaptionStyle system,
    T Function<T>(Preference<T> preference) get,
  ) {
    final edge = system.edgeType;
    final shadowed =
        edge == SystemCaptionStyle.edgeDropShadow ||
        edge == SystemCaptionStyle.edgeRaised ||
        edge == SystemCaptionStyle.edgeDepressed;
    return SubtitleStyle(
      textColor: system.foreground,
      backgroundColor: system.background,
      strokeColor: system.edgeColor,
      fontSize: (UserPreferences.subtitlesTextSize.defaultValue *
              system.fontScale)
          .clamp(12.0, 48.0)
          .toDouble(),
      fontWeight: UserPreferences.subtitlesTextWeight.defaultValue,
      verticalOffset: get(
        UserPreferences.subtitlesOffsetPosition,
      ).clamp(0.0, primarySubtitleMaxOffset).toDouble(),
      strokeScale: edge == SystemCaptionStyle.edgeOutline ? 1 : 0,
      shadowColor: shadowed ? system.edgeColor : 0,
      shadowOffset: shadowed ? 0.04 : 0,
      shadowBlur: shadowed ? 0.04 : 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SubtitleStyle &&
      other.textColor == textColor &&
      other.backgroundColor == backgroundColor &&
      other.strokeColor == strokeColor &&
      other.fontSize == fontSize &&
      other.fontWeight == fontWeight &&
      other.verticalOffset == verticalOffset &&
      other.strokeScale == strokeScale &&
      other.shadowColor == shadowColor &&
      other.shadowOffset == shadowOffset &&
      other.shadowBlur == shadowBlur &&
      other.fontFamily == fontFamily &&
      other.brightness == brightness;

  @override
  int get hashCode => Object.hash(
    textColor,
    backgroundColor,
    strokeColor,
    fontSize,
    fontWeight,
    verticalOffset,
    strokeScale,
    shadowColor,
    shadowOffset,
    shadowBlur,
    fontFamily,
    brightness,
  );
}
