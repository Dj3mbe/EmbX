import 'dart:ui' show Color;

/// The colors offered for the accent: selected tabs, highlights and loading
/// indicators. Scarlet is EmbX red.
enum AccentPreset {
  scarlet('Scarlet', 0xFFE50914),
  red('Red', 0xFFEB4052),
  fireRed('Fire Red', 0xFFFF0000),
  orange('Orange', 0xFFF97A00),
  amber('Amber', 0xFFD9820B),
  gold('Gold', 0xFFCA942B),
  mustard('Mustard', 0xFFBB9B00),
  oldGold('Old Gold', 0xFFC9A227),
  bronze('Bronze', 0xFFB07A2E),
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
  petrolBlue('Petrol Blue', 0xFF02577A),
  teal('Teal', 0xFF29B0A3),
  mint('Mint', 0xFF12B886),
  green('Green', 0xFF2FB376),
  graphite('Graphite', 0xFF6B6F76),
  white('White', 0xFFFFFFFF);

  const AccentPreset(this.label, this._argb);

  final String label;
  final int _argb;

  Color get color => Color(_argb);
}
