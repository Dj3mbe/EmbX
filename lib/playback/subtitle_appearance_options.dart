import 'package:flutter/painting.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';

import '../preference/user_preferences.dart';

/// The subtitle appearance choices BK offers, shared by Settings and the
/// player's Subtitles menu so both list the same steps and colours.
abstract final class SubtitleAppearanceOptions {
  static const sizes = [
    (16.0, 'S'),
    (20.0, 'M'),
    (24.0, 'L'),
    (28.0, 'XL'),
    (34.0, '2XL'),
  ];
  static const positions = [
    (0.04, 'Bottom'),
    (0.14, 'Lower Third'),
    (0.30, 'Higher'),
  ];
  static const opacities = [25, 50, 75, 100];
  static const brightnessSteps = [100, 90, 80, 70, 60, 50, 40, 30, 20, 10];

  static const fontColors = [
    (Color(0xFFFFFFFF), 'White'),
    (Color(0xFFFACC15), 'Yellow'),
    (Color(0xFF22C55E), 'Green'),
    (Color(0xFF06B6D4), 'Cyan'),
    (Color(0xFFD946EF), 'Magenta'),
    (Color(0xFFEF4444), 'Red'),
    (Color(0xFF3B82F6), 'Blue'),
    (Color(0xFF9CA3AF), 'Grey'),
    (Color(0xFF000000), 'Black'),
  ];
  static const backgroundColors = [
    (Color(0xFF000000), 'Black'),
    (Color(0xFF374151), 'Charcoal'),
    (Color(0xFF1E3A5F), 'Navy'),
    (Color(0xFF7F1D1D), 'Maroon'),
    (Color(0xFF14532D), 'Forest'),
  ];
  static const outlineColors = [
    (Color(0xFF000000), 'Black'),
    (Color(0xFF374151), 'Charcoal'),
    (Color(0xFFFFFFFF), 'White'),
    (Color(0xFF1E3A5F), 'Navy'),
  ];

  static int alphaPercent(int argb) => ((argb >> 24) & 0xFF) * 100 ~/ 255;

  static int withAlphaPercent(int argb, int percent) =>
      ((percent * 255 ~/ 100) << 24) | (argb & 0xFFFFFF);

  /// The index in [options] whose value is nearest [value].
  static int nearest(List<num> options, num value) {
    var best = 0;
    for (var i = 1; i < options.length; i++) {
      if ((options[i] - value).abs() < (options[best] - value).abs()) best = i;
    }
    return best;
  }

  /// The index of the colour in [palette] matching [argb]'s RGB, or -1.
  static int colorIndex(List<(Color, String)> palette, int argb) =>
      palette.indexWhere(
        (entry) => entry.$1.toARGB32() & 0xFFFFFF == argb & 0xFFFFFF,
      );
}

/// The kinds of picture that keep a subtitle brightness of their own.
enum SubtitleDynamicRange {
  sdr('SDR Brightness'),
  hdr('HDR Brightness'),
  dolbyVision('Dolby Vision Brightness');

  const SubtitleDynamicRange(this.label);

  final String label;

  Preference<int> get brightness => switch (this) {
    sdr => UserPreferences.subtitlesSdrBrightness,
    hdr => UserPreferences.subtitlesHdrBrightness,
    dolbyVision => UserPreferences.subtitlesDolbyVisionBrightness,
  };
}

/// How the text stands off the picture.
enum SubtitleBackgroundStyle {
  box('Box'),
  shadow('Drop Shadow'),
  outline('Outline'),
  none('None');

  const SubtitleBackgroundStyle(this.label);

  final String label;
}

/// The appearance preferences one set of subtitles uses: the everyday ones,
/// or the HDR set when the viewer keeps HDR subtitles separate and HDR is on
/// screen. The outline width and shadow are shared by both.
class SubtitleAppearanceKeys {
  const SubtitleAppearanceKeys._({
    required this.textColor,
    required this.backgroundColor,
    required this.strokeColor,
    required this.textSize,
    required this.offsetPosition,
  });

  final Preference<int> textColor;
  final Preference<int> backgroundColor;
  final Preference<int> strokeColor;
  final Preference<double> textSize;
  final Preference<double> offsetPosition;

  static final standard = SubtitleAppearanceKeys._(
    textColor: UserPreferences.subtitlesTextColor,
    backgroundColor: UserPreferences.subtitlesBackgroundColor,
    strokeColor: UserPreferences.subtitleTextStrokeColor,
    textSize: UserPreferences.subtitlesTextSize,
    offsetPosition: UserPreferences.subtitlesOffsetPosition,
  );

  static final hdr = SubtitleAppearanceKeys._(
    textColor: UserPreferences.subtitlesHdrTextColor,
    backgroundColor: UserPreferences.subtitlesHdrBackgroundColor,
    strokeColor: UserPreferences.subtitlesHdrTextStrokeColor,
    textSize: UserPreferences.subtitlesHdrTextSize,
    offsetPosition: UserPreferences.subtitlesHdrOffsetPosition,
  );

  SubtitleBackgroundStyle background(UserPreferences prefs) {
    if (SubtitleAppearanceOptions.alphaPercent(prefs.get(backgroundColor)) >
        0) {
      return SubtitleBackgroundStyle.box;
    }
    if (prefs.get(UserPreferences.subtitlesShadow)) {
      return SubtitleBackgroundStyle.shadow;
    }
    return prefs.get(UserPreferences.subtitlesStrokeWidth) > 0
        ? SubtitleBackgroundStyle.outline
        : SubtitleBackgroundStyle.none;
  }

  /// The box keeps its colour while hidden, so it comes back the same.
  Future<void> setBackground(
    UserPreferences prefs,
    SubtitleBackgroundStyle style,
  ) async {
    final box = prefs.get(backgroundColor);
    final boxAlpha = SubtitleAppearanceOptions.alphaPercent(box);
    await prefs.set(
      backgroundColor,
      style == SubtitleBackgroundStyle.box
          ? SubtitleAppearanceOptions.withAlphaPercent(
              box,
              boxAlpha > 0 ? boxAlpha : 75,
            )
          : box & 0xFFFFFF,
    );
    await prefs.set(
      UserPreferences.subtitlesShadow,
      style == SubtitleBackgroundStyle.shadow,
    );
    final stroke = prefs.get(UserPreferences.subtitlesStrokeWidth);
    if (style == SubtitleBackgroundStyle.outline && stroke == 0) {
      await prefs.set(UserPreferences.subtitlesStrokeWidth, 100);
    } else if (style == SubtitleBackgroundStyle.none) {
      await prefs.set(UserPreferences.subtitlesStrokeWidth, 0);
    }
  }

  /// Sets [preference]'s colour and keeps its opacity.
  static Future<void> setColor(
    UserPreferences prefs,
    Preference<int> preference,
    Color color,
  ) {
    final alpha = prefs.get(preference) & 0xFF000000;
    return prefs.set(preference, alpha | (color.toARGB32() & 0xFFFFFF));
  }
}
