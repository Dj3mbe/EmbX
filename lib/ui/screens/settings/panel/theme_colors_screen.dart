part of '../settings_side_panel.dart';

/// Settings → Appearance → Theme Colors: a ready-made look, then the accent
/// that outlines whatever has focus and the color that marks the current choice.
class _ThemeColorsScreen extends StatelessWidget {
  const _ThemeColorsScreen();

  static Color _accentOf(UserPreferences prefs) =>
      prefs.get(UserPreferences.accentPreset).color ??
      Color(prefs.get(UserPreferences.accentCustomColor));

  static Color _selectedOf(UserPreferences prefs) {
    final choice = prefs.get(UserPreferences.selectedPreset);
    return switch (choice) {
      AccentPreset.match => _accentOf(prefs),
      AccentPreset.custom => Color(
        prefs.get(UserPreferences.selectedCustomColor),
      ),
      _ => choice.color!,
    };
  }

  Widget _swatch(Color color) => Container(
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
    ),
  );

  Future<void> _pickLook(BuildContext context, UserPreferences prefs) async {
    final look = await showSettingsPicker<ThemeLook>(
      context,
      title: 'Look',
      values: ThemeLook.values,
      current: prefs.get(UserPreferences.themeLook),
      labelOf: (v) => v.label,
      leadingOf: (v) => _swatch(v.accent.color!),
    );
    if (look == null) return;
    await prefs.set(UserPreferences.themeLook, look);
    await prefs.set(UserPreferences.accentPreset, look.accent);
    await prefs.set(
      UserPreferences.selectedPreset,
      look.selected ?? AccentPreset.match,
    );
  }

  Future<void> _pickColor(
    BuildContext context,
    UserPreferences prefs, {
    required String title,
    required EnumPreference<AccentPreset> choice,
    required Preference<int> custom,
    required List<AccentPreset> values,
    required Color current,
  }) async {
    final picked = await showSettingsPicker<AccentPreset>(
      context,
      title: title,
      values: values,
      current: prefs.get(choice),
      labelOf: (v) => v.label,
      leadingOf: (v) => v == AccentPreset.custom
          ? _swatch(Color(prefs.get(custom)))
          : v == AccentPreset.match
          ? _swatch(_accentOf(prefs))
          : _swatch(v.color!),
    );
    if (picked == null || !context.mounted) return;
    if (picked == AccentPreset.custom) {
      final color = await showDialog<Color>(
        context: context,
        builder: (_) => _ColorGridDialog(
          title: 'Custom ${title.toLowerCase()}',
          current: current,
        ),
      );
      if (color == null) return;
      await prefs.set(custom, color.toARGB32());
    }
    await prefs.set(choice, picked);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = GetIt.instance<UserPreferences>();
    final bottomPad =
        (PlatformDetection.isTV ? 96.0 : 24.0) +
        MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      appBar: buildSettingsAppBar(context, const Text('Theme Colors')),
      body: ListenableBuilder(
        listenable: prefs,
        builder: (context, _) {
          final accent = _accentOf(prefs);
          final selected = _selectedOf(prefs);
          return ListView(
            padding: EdgeInsets.only(bottom: bottomPad),
            children: [
              adaptiveListSection(
                children: [
                  _TvSettingsListTile(
                    autofocus: true,
                    leading: const Icon(Icons.auto_awesome_outlined),
                    title: const Text('Look'),
                    subtitle: Text(prefs.get(UserPreferences.themeLook).label),
                    onTap: () => _pickLook(context, prefs),
                  ),
                  _TvSettingsListTile(
                    leading: _swatch(accent),
                    title: const Text('Accent'),
                    subtitle: const Text('Outlines whatever has focus'),
                    onTap: () => _pickColor(
                      context,
                      prefs,
                      title: 'Accent',
                      choice: UserPreferences.accentPreset,
                      custom: UserPreferences.accentCustomColor,
                      values: AccentPreset.forAccent,
                      current: accent,
                    ),
                  ),
                  _TvSettingsListTile(
                    leading: _swatch(selected),
                    title: const Text('Selected'),
                    subtitle: const Text(
                      'Marks the open tab and the current choice',
                    ),
                    onTap: () => _pickColor(
                      context,
                      prefs,
                      title: 'Selected',
                      choice: UserPreferences.selectedPreset,
                      custom: UserPreferences.selectedCustomColor,
                      values: AccentPreset.values,
                      current: selected,
                    ),
                  ),
                  SwitchPreferenceTile(
                    preference: UserPreferences.selectedGlass,
                    title: 'Glass selection',
                    subtitle: 'Draw the Selected color as a see-through tint',
                    icon: Icons.blur_on,
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The custom color grid: twelve hues and a gray column, pale to near black.
class _ColorGridDialog extends StatelessWidget {
  const _ColorGridDialog({required this.title, required this.current});

  final String title;
  final Color current;

  static const _hues = <(double, double)>[
    (355, 1),
    (22, 1),
    (45, 1),
    (60, 1),
    (85, 1),
    (135, 1),
    (175, 1),
    (200, 1),
    (225, 1),
    (270, 1),
    (320, 1),
    (215, 0.35),
  ];

  /// Saturation and value for each row.
  static const _tones = <(double, double)>[
    (0.30, 1.00),
    (0.55, 1.00),
    (0.95, 1.00),
    (0.85, 0.80),
    (0.95, 0.65),
    (0.90, 0.50),
    (0.85, 0.38),
    (0.80, 0.26),
    (0.45, 0.75),
    (0.30, 0.55),
  ];

  static const _grays = <int>[
    0xFFF5F6F8,
    0xFFE0E3E8,
    0xFFC6CAD1,
    0xFFAEB3BC,
    0xFF969CA7,
    0xFF7F8590,
    0xFF686E79,
    0xFF525863,
    0xFF3D424C,
    0xFF2A2E36,
  ];

  static final List<List<Color>> _rows = [
    for (final (index, (saturation, value)) in _tones.indexed)
      [
        for (final (hue, scale) in _hues)
          HSVColor.fromAHSV(1, hue, saturation * scale, value).toColor(),
        Color(_grays[index]),
      ],
  ];

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xF2121216),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            for (final row in _rows)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final color in row)
                    _SwatchCell(
                      color: color,
                      autofocus: color.toARGB32() == current.toARGB32(),
                      onSelect: () => Navigator.of(context).pop(color),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _SwatchCell extends StatefulWidget {
  const _SwatchCell({
    required this.color,
    required this.autofocus,
    required this.onSelect,
  });

  final Color color;
  final bool autofocus;
  final VoidCallback onSelect;

  @override
  State<_SwatchCell> createState() => _SwatchCellState();
}

class _SwatchCellState extends State<_SwatchCell> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: widget.autofocus,
      onFocusChange: (value) => setState(() => _focused = value),
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent && event.logicalKey.isSelectKey) {
          widget.onSelect();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: widget.onSelect,
        child: Container(
          width: 40,
          height: 30,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: _focused ? Colors.white : Colors.transparent,
              width: 3,
            ),
          ),
        ),
      ),
    );
  }
}
