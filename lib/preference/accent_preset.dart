import 'dart:ui' show Color;

/// The colors the theme pickers offer. [match] and [custom] carry no color of
/// their own: Selected can follow the accent, and Custom is the viewer's pick.
enum AccentPreset {
  match('Same as accent', null),
  custom('Custom…', null),
  white('White', 0xFFFFFFFF),
  lemon('Lemon', 0xFFFFE83D),
  sunshine('Sunshine', 0xFFFFC21A),
  gold('Gold', 0xFFCA942B),
  tangerine('Tangerine', 0xFFFF8A1F),
  coral('Coral', 0xFFFF6A5C),
  cherry('Cherry', 0xFFFF2E50),
  fireRed('Fire Red', 0xFFFF0000),
  hotPink('Hot Pink', 0xFFFF2F92),
  bubblegum('Bubblegum', 0xFFFF85D0),
  magenta('Magenta', 0xFFEE40FF),
  amethyst('Amethyst', 0xFFAE66FF),
  purple('Violet', 0xFF8A4FFF),
  indigo('Indigo', 0xFF5B6CFF),
  electricBlue('Electric Blue', 0xFF2B84FF),
  ocean('Ocean', 0xFF00A4DC),
  sky('Sky', 0xFF5CC8FF),
  cyan('Cyan', 0xFF14E1FF),
  aqua('Aqua', 0xFF14E0C4),
  mint('Mint', 0xFF12B886),
  freshMint('Fresh Mint', 0xFF4DF7B4),
  emerald('Emerald', 0xFF12D15E),
  lime('Lime', 0xFFA6F23C),
  graphite('Graphite', 0xFF6B6F76),

  /// Outlines and spinners in every color, the rest of the accent in white. A
  /// hair off pure white, or every white outline would be taken for the accent.
  rainbow('Rainbow', 0xFFFEFEFE),

  // No longer offered. Kept so that a saved one still draws.
  mustard('Mustard', 0xFFBB9B00, retired: true),
  oldGold('Old Gold', 0xFFC9A227, retired: true),
  amber('Amber', 0xFFD9820B, retired: true),
  bronze('Bronze', 0xFFB07A2E, retired: true),
  orange('Orange', 0xFFF97A00, retired: true),
  red('Red', 0xFFEB4052, retired: true),
  scarlet('Scarlet', 0xFFE50914, retired: true),
  pink('Pink', 0xFFFF6FAE, retired: true),
  orchid('Orchid', 0xFFAA5CC3, retired: true),
  cerulean('Cerulean', 0xFF02A9F7, retired: true),
  azure('Azure', 0xFF00A8E1, retired: true),
  blue('Blue', 0xFF3D8BFF, retired: true),
  cobalt('Cobalt', 0xFF0064FF, retired: true),
  denim('Denim', 0xFF3F68A8, retired: true),
  steelBlue('Steel Blue', 0xFF4682B4, retired: true),
  royalBlue('Royal Blue', 0xFF113CCF, retired: true),
  navy('Navy', 0xFF1F3A6E, retired: true),
  midnightBlue('Midnight Blue', 0xFF1E2A5E, retired: true),
  petrolBlue('Petrol Blue', 0xFF02577A, retired: true),
  deepSea('Deep Sea', 0xFF01303F, retired: true),
  teal('Teal', 0xFF29B0A3, retired: true),
  green('Green', 0xFF2FB376, retired: true),
  slate('Slate', 0xFF5F6B7C, retired: true),
  charcoal('Charcoal', 0xFF3C4048, retired: true);

  const AccentPreset(this.label, this._argb, {this.retired = false});

  final String label;
  final int? _argb;
  final bool retired;

  /// Null for [match] and [custom].
  Color? get color => _argb == null ? null : Color(_argb);

  /// What the Accent list offers: everything but "Same as accent".
  static List<AccentPreset> get forAccent => [
    for (final preset in values)
      if (preset != match) preset,
  ];
}

/// A ready-made accent and selected color that suit each other: a bright one
/// for the outlines, a deeper one for the fills. A null [selected] makes
/// Selected follow the accent.
enum ThemeLook {
  rainbow('Rainbow', AccentPreset.rainbow, AccentPreset.graphite),
  aurora('Aurora', AccentPreset.freshMint, AccentPreset.purple),
  neon('Neon', AccentPreset.cyan, AccentPreset.hotPink),
  volt('Volt', AccentPreset.lime, AccentPreset.purple),
  galaxy('Galaxy', AccentPreset.cyan, AccentPreset.purple),
  sunset('Sunset', AccentPreset.sunshine, AccentPreset.hotPink),
  royal('Royal', AccentPreset.sunshine, AccentPreset.purple),
  miami('Miami', AccentPreset.freshMint, AccentPreset.hotPink),
  lagoon('Lagoon', AccentPreset.aqua, AccentPreset.electricBlue),
  candy('Candy', AccentPreset.bubblegum, AccentPreset.purple),
  ember('Ember', AccentPreset.tangerine, AccentPreset.cherry),
  ice('Ice', AccentPreset.cyan, AccentPreset.electricBlue),
  flash('Flash', AccentPreset.lemon, AccentPreset.electricBlue),
  greyAndGold('Grey & Gold', AccentPreset.gold, AccentPreset.graphite),
  gold('Gold', AccentPreset.gold, null),
  fire('Fire', AccentPreset.fireRed, null),
  ocean('Ocean', AccentPreset.ocean, null),
  mint('Mint', AccentPreset.mint, null),
  violet('Violet', AccentPreset.purple, null),

  // Holidays, in the order of the year.
  valentine('Valentine', AccentPreset.bubblegum, AccentPreset.cherry),
  holi('Holi', AccentPreset.lime, AccentPreset.hotPink),
  lucky('Lucky', AccentPreset.sunshine, AccentPreset.emerald),
  easter('Easter', AccentPreset.lemon, AccentPreset.amethyst),
  summer('Summer', AccentPreset.sunshine, AccentPreset.ocean),
  halloween('Halloween', AccentPreset.tangerine, AccentPreset.purple),
  dayOfTheDead('Day of the Dead', AccentPreset.tangerine, AccentPreset.hotPink),
  diwali('Diwali', AccentPreset.sunshine, AccentPreset.magenta),
  xmas('Xmas', AccentPreset.freshMint, AccentPreset.fireRed);

  const ThemeLook(this.label, this.accent, this.selected);

  final String label;
  final AccentPreset accent;
  final AccentPreset? selected;

  /// The few the first setup offers.
  static const setup = [xmas, gold, fire, ocean, mint, violet];
}
