import 'dart:ui' show Color;

/// The colors the theme pickers offer. [match] and [custom] carry no color of
/// their own: Selected can follow the accent, and Custom is the viewer's pick.
enum AccentPreset {
  match('Same as accent', null),
  custom('Custom…', null),
  white('White', 0xFFFFFFFF),
  gold('Gold', 0xFFCA942B),
  mustard('Mustard', 0xFFBB9B00),
  oldGold('Old Gold', 0xFFC9A227),
  amber('Amber', 0xFFD9820B),
  bronze('Bronze', 0xFFB07A2E),
  orange('Orange', 0xFFF97A00),
  red('Red', 0xFFEB4052),
  fireRed('Fire Red', 0xFFFF0000),
  scarlet('Scarlet', 0xFFE50914),
  pink('Pink', 0xFFFF6FAE),
  orchid('Orchid', 0xFFAA5CC3),
  purple('Purple', 0xFF8A4FFF),
  indigo('Indigo', 0xFF5B6CFF),
  cerulean('Cerulean', 0xFF02A9F7),
  azure('Azure', 0xFF00A8E1),
  ocean('Ocean', 0xFF00A4DC),
  blue('Blue', 0xFF3D8BFF),
  cobalt('Cobalt', 0xFF0064FF),
  denim('Denim', 0xFF3F68A8),
  steelBlue('Steel Blue', 0xFF4682B4),
  royalBlue('Royal Blue', 0xFF113CCF),
  navy('Navy', 0xFF1F3A6E),
  midnightBlue('Midnight Blue', 0xFF1E2A5E),
  petrolBlue('Petrol Blue', 0xFF02577A),
  deepSea('Deep Sea', 0xFF01303F),
  teal('Teal', 0xFF29B0A3),
  mint('Mint', 0xFF12B886),
  green('Green', 0xFF2FB376),
  graphite('Graphite', 0xFF6B6F76),
  slate('Slate', 0xFF5F6B7C),
  charcoal('Charcoal', 0xFF3C4048);

  const AccentPreset(this.label, this._argb);

  final String label;
  final int? _argb;

  /// Null for [match] and [custom].
  Color? get color => _argb == null ? null : Color(_argb);

  /// What the Accent list offers: everything but "Same as accent".
  static List<AccentPreset> get forAccent => [
    for (final preset in values)
      if (preset != match) preset,
  ];
}

/// A ready-made accent and selected color that suit each other. A null
/// [selected] makes Selected follow the accent.
enum ThemeLook {
  xmas('Xmas', AccentPreset.mint, AccentPreset.fireRed),
  gold('Gold', AccentPreset.gold, null),
  fire('Fire', AccentPreset.fireRed, null),
  ocean('Ocean', AccentPreset.ocean, null),
  mint('Mint', AccentPreset.mint, null),
  violet('Violet', AccentPreset.purple, null);

  const ThemeLook(this.label, this.accent, this.selected);

  final String label;
  final AccentPreset accent;
  final AccentPreset? selected;
}
