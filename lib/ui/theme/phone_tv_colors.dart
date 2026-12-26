import 'package:embx_design/embx_design.dart';
import 'package:flutter/painting.dart';

/// The TV's colours on a phone. The TV draws see-through panes over a dark
/// page, which on a phone would mean blurring what's behind them, so each is
/// mixed down to the solid colour it comes to.
abstract final class PhoneTvColors {
  static bool get active => _active;
  static bool _active = false;

  /// Draws EmbX's theme in the TV's colours, with the viewer's [accent] and
  /// the colour behind the open tab.
  static void apply({required Color accent, required Color selected}) {
    _active = true;
    ThemeRegistry.setEmbxTheme(
      build(accent: accent, selected: selected),
    );
  }

  static ThemeSpec build({required Color accent, required Color selected}) {
    final own = ThemeRegistry.bundledEmbx;
    final tv = ThemeRegistry.resolveById(ThemeRegistry.glassId).colors;
    const black = Color(0xFF000000);
    final page = Color.alphaBlend(tv.background, black);
    final surface = Color.alphaBlend(tv.surface, page);
    Color solid(Color color) => Color.alphaBlend(color, surface);

    final colors = tv.copyWith(
      background: page,
      surface: surface,
      surfaceVariant: solid(tv.surfaceVariant),
      accent: accent,
      buttonNormal: solid(tv.buttonNormal),
      buttonFocused: solid(tv.buttonFocused),
      buttonDisabled: solid(tv.buttonDisabled),
      buttonActive: solid(selected),
      onButtonDisabled: solid(tv.onButtonDisabled),
      inputBackground: solid(tv.inputBackground),
      inputFocused: solid(tv.inputFocused),
      inputBorder: solid(tv.inputBorder),
      inputBorderFocused: accent,
      rangeTrack: solid(tv.rangeTrack),
      rangeProgress: accent,
      badgeBackground: accent,
      badgeUnplayed: accent,
    );
    final json = own.toJson();
    json['colors'] = colors.toJson();
    json['borders'] = {
      ...json['borders'] as Map<String, dynamic>,
      'chipBorder': _side(solid(tv.surfaceVariant)),
      'chipBackground': _hex(solid(tv.buttonNormal)),
      'focusBorder': _side(accent, width: 2),
    };
    return ThemeSpec.fromJson(json);
  }

  static Map<String, dynamic> _side(Color color, {double width = 1}) => {
    'color': _hex(color),
    'width': width,
  };

  static String _hex(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';
}
