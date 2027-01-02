import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'theme_registry.dart';
import 'theme_spec.dart';

class AppColorScheme {
  const AppColorScheme._();

  /// Whether the active theme uses the Liquid-Glass treatment (frosted
  /// surfaces + animated backdrop). Cheap check for glass-aware widgets.
  static bool get isGlass => ThemeRegistry.active.isGlass;

  static bool get accentTitles => ThemeRegistry.active.accentTitles;
  static bool get edgeGlow => ThemeRegistry.active.edgeGlow;
  static bool get outlinePanels => ThemeRegistry.active.outlinePanels;

  static ThemeNavSurface get navSurface => ThemeRegistry.active.navSurface;
  static BorderSide? get navBorder => ThemeRegistry.active.borders.navBorder;

  /// A nav bar's fill for [navSurface], given what the bar fills with when
  /// solid. Glass leaves it empty because a glass pane draws there. A bar that
  /// [keepsBacking] stays filled under transparent, as sidebars always were.
  static Color navFill(Color solid, {bool keepsBacking = false}) =>
      switch (navSurface) {
        ThemeNavSurface.solid => solid,
        ThemeNavSurface.translucent => solid.withValues(alpha: solid.a * 0.7),
        ThemeNavSurface.transparent =>
          keepsBacking ? solid : Colors.transparent,
        ThemeNavSurface.glass => Colors.transparent,
      };

  /// The theme's focused card growth, or null for the app's own.
  static double? get cardFocusScale => ThemeRegistry.active.cardFocusScale;

  /// Whether a focused card draws the theme's focus glow around it.
  static bool get cardFocusGlow =>
      ThemeRegistry.active.cardFocusEffect == ThemeCardFocusEffect.glow;

  /// Whether the active theme uses the retro pixel-art treatment (blocky
  /// bevels, stair-step corners, hard shadows). Cheap check for pixel-aware
  /// widgets. Mutually exclusive with [isGlass].
  static bool get isPixel => ThemeRegistry.active.isPixel;

  // Background & Surface
  static Color get background => ThemeRegistry.active.colors.background;
  static Color get onBackground => ThemeRegistry.active.colors.onBackground;
  static Color get surface => ThemeRegistry.active.colors.surface;
  static Color get onSurface => ThemeRegistry.active.colors.onSurface;
  static Color get surfaceVariant => ThemeRegistry.active.colors.surfaceVariant;
  static Color get scrim => ThemeRegistry.active.colors.scrim;

  // Accent
  /// The viewer's own accent, which wins over the theme's.
  static Color? accentOverride;

  /// Rainbow is on: the accent's outlines and spinners are drawn in it,
  /// anything else of the accent in its own color.
  static bool accentIsRainbow = false;

  /// The colour behind the current choice (the open tab, the chosen season),
  /// and whether it is drawn as a see-through tint.
  static Color? selectedBase;
  static bool selectedGlass = true;

  static Color get selected => selectedBase ?? accent;

  static Color get selectedFill => selectedGlass ? glassFill(selected) : selected;

  /// The light along the top of a glass pill, over [selectedFill]. Null when
  /// Selected is drawn solid.
  static Gradient? get selectedShine =>
      selectedGlass ? glassShine(selectedFill) : null;

  static final _glassFills = <int, Color>{};

  /// [color] as glass: as strong as white text on it allows over a dark page.
  static Color glassFill(Color color) =>
      _glassFills[color.toARGB32()] ??= _strongestGlass(color);

  static Color _strongestGlass(Color color) {
    const page = Color(0xFF0B0C10);
    for (var percent = 80; percent > 38; percent--) {
      final fill = color.withValues(alpha: percent / 100);
      if (Color.alphaBlend(fill, page).computeLuminance() <= 0.17) return fill;
    }
    return color.withValues(alpha: 0.38);
  }

  static Gradient glassShine(Color fill) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color.alphaBlend(const Color(0x33FFFFFF), fill), fill],
    stops: const [0, 0.55],
  );

  static Color get selectedStroke => selectedGlass
      ? Colors.white.withValues(alpha: 0.75)
      : Color.lerp(selected, Colors.white, 0.55)!;

  static Color get selectedContent => !selectedGlass && selected.computeLuminance() > 0.4
      ? const Color(0xFF111318)
      : Colors.white;

  static Color get accent =>
      accentOverride ?? ThemeRegistry.active.colors.accent;
  static Color get onAccent => ThemeRegistry.active.colors.onAccent;

  /// Text and icons on a fill of [accent]: dark on the lightest ones, where
  /// [onAccent] can't be read.
  static Color get inkOnAccent =>
      accent.computeLuminance() > 0.6 ? const Color(0xFF111318) : onAccent;
  static Color get accentSecondary =>
      ThemeRegistry.active.colors.accentSecondary;

  /// Ordered palette cycled across navbar icon slots. Empty means no cycling
  /// (icons keep their inherited colour). See [ThemeSpec.navColorCycle].
  static List<Color> get navColorCycle => ThemeRegistry.active.navColorCycle;

  /// Cycled navbar colour for [slot] (wrapping), or null when no cycle is set.
  static Color? navColorForSlot(int slot) {
    final cycle = navColorCycle;
    if (cycle.isEmpty) return null;
    return cycle[slot % cycle.length];
  }

  // Buttons
  static Color get buttonNormal => ThemeRegistry.active.colors.buttonNormal;
  static Color get buttonFocused => ThemeRegistry.active.colors.buttonFocused;
  static Color get buttonDisabled => ThemeRegistry.active.colors.buttonDisabled;
  static Color get buttonActive => ThemeRegistry.active.colors.buttonActive;
  static Color get onButtonNormal => ThemeRegistry.active.colors.onButtonNormal;
  static Color get onButtonFocused =>
      ThemeRegistry.active.colors.onButtonFocused;
  static Color get onButtonDisabled =>
      ThemeRegistry.active.colors.onButtonDisabled;

  // Input
  static Color get inputBackground =>
      ThemeRegistry.active.colors.inputBackground;
  static Color get inputFocused => ThemeRegistry.active.colors.inputFocused;
  static Color get inputBorder => ThemeRegistry.active.colors.inputBorder;
  static Color get inputBorderFocused =>
      ThemeRegistry.active.colors.inputBorderFocused;

  // Range / Seekbar
  static Color get rangeTrack => ThemeRegistry.active.colors.rangeTrack;
  static Color get rangeProgress => ThemeRegistry.active.colors.rangeProgress;
  static Color get rangeThumb => ThemeRegistry.active.colors.rangeThumb;
  static Color get seekbarBuffered =>
      ThemeRegistry.active.colors.seekbarBuffered;

  // Badge
  static Color get badgeBackground =>
      ThemeRegistry.active.colors.badgeBackground;
  static Color get onBadge => ThemeRegistry.active.colors.onBadge;
  static Color get badgeUnplayed => ThemeRegistry.active.colors.badgeUnplayed;
  static Color get badgeWatched => ThemeRegistry.active.colors.badgeWatched;

  // Recording
  static Color get recordingActive =>
      ThemeRegistry.active.colors.recordingActive;
  static Color get recordingScheduled =>
      ThemeRegistry.active.colors.recordingScheduled;

  // Semantic status and badges
  static Color get statusAvailable =>
      ThemeRegistry.active.semantic.statusAvailable;
  static Color get statusRequested =>
      ThemeRegistry.active.semantic.statusRequested;
  static Color get statusPending => ThemeRegistry.active.semantic.statusPending;
  static Color get statusDownloading =>
      ThemeRegistry.active.semantic.statusDownloading;
  static Color get statusError => ThemeRegistry.active.semantic.statusError;
  static Color get mediaTypeBadgeMovie =>
      ThemeRegistry.active.semantic.mediaTypeBadgeMovie;
  static Color get mediaTypeBadgeShow =>
      ThemeRegistry.active.semantic.mediaTypeBadgeShow;

  // Focus border presets
  static const Map<String, Color> focusBorderPresets = {
    'White': AppColors.white,
    'Black': AppColors.black,
    'Gray': AppColors.grey500,
    'Dark Blue': AppColors.blue900,
    'Purple': AppColors.purple700,
    'Teal': Color(0xFF00897B),
    'Navy': Color(0xFF1A237E),
    'Charcoal': AppColors.bluegrey800,
    'Brown': Color(0xFF5D4037),
    'Dark Red': AppColors.red900,
    'Dark Green': AppColors.green900,
    'Slate': AppColors.bluegrey600,
    'Indigo': Color(0xFF283593),
  };

  static const Color defaultFocusBorder = AppColors.white;
}
