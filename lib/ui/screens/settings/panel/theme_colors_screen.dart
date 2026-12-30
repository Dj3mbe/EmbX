part of '../settings_side_panel.dart';

/// BK's Theme Colors panel: ready-made looks and the Glass switch, then two
/// independent lists, Accent and Selected, with a live preview underneath.
/// A pick applies at once and the panel stays open until Back. "Custom…"
/// opens the named colour grid.
Future<void> showThemeColorsPanel(BuildContext context) =>
    showFocusRestoringDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (_) => const _ThemeColorsPanel(),
    );

Color _themeAccent(UserPreferences prefs) =>
    prefs.get(UserPreferences.accentPreset).color ??
    Color(prefs.get(UserPreferences.accentCustomColor));

Color _themeSelected(UserPreferences prefs) =>
    switch (prefs.get(UserPreferences.selectedPreset)) {
      AccentPreset.match => _themeAccent(prefs),
      AccentPreset.custom => Color(prefs.get(UserPreferences.selectedCustomColor)),
      final preset => preset.color!,
    };

class _ThemeColorsPanel extends StatelessWidget {
  const _ThemeColorsPanel();

  static const _listHeight = 245.0;

  static List<AccentPreset> get _presets => [
    for (final preset in AccentPreset.values)
      if (preset.color != null) preset,
  ];

  Future<void> _pick(
    BuildContext context,
    UserPreferences prefs, {
    required AccentPreset preset,
    required EnumPreference<AccentPreset> choice,
    required Preference<int> custom,
    required String gridTitle,
  }) async {
    if (preset == AccentPreset.custom) {
      final current = prefs.get(choice) == AccentPreset.custom
          ? Color(prefs.get(custom))
          : null;
      final color = await showFocusRestoringDialog<Color>(
        context: context,
        barrierColor: Colors.transparent,
        builder: (_) => _ColorGridDialog(title: gridTitle, current: current),
      );
      if (color == null) return;
      await prefs.set(custom, color.toARGB32());
    }
    await prefs.set(choice, preset);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = GetIt.instance<UserPreferences>();
    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) {
        final accentChoice = prefs.get(UserPreferences.accentPreset);
        final selectedChoice = prefs.get(UserPreferences.selectedPreset);
        return Center(
          child: Material(
            color: EmbxSettingsMetrics.elevated,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(19),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: SizedBox(
              width: 768,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 19, 24, 19),
                child: FocusScope(
                  autofocus: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Theme Colors',
                        style: TextStyle(
                          fontSize: 25,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          for (final look in ThemeLook.values) ...[
                            Expanded(child: _LookTile(look: look, prefs: prefs)),
                            const SizedBox(width: 7),
                          ],
                          Expanded(child: _GlassTile(prefs: prefs)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _ColorList(
                              title: 'Accent',
                              autofocus: true,
                              rows: [
                                for (final preset in _presets)
                                  _ColorRow(preset.label, preset.color, preset),
                                _ColorRow.custom(
                                  active: accentChoice == AccentPreset.custom,
                                  color: Color(
                                    prefs.get(UserPreferences.accentCustomColor),
                                  ),
                                ),
                              ],
                              current: accentChoice,
                              onPick: (preset) => _pick(
                                context,
                                prefs,
                                preset: preset,
                                choice: UserPreferences.accentPreset,
                                custom: UserPreferences.accentCustomColor,
                                gridTitle: 'Custom Accent',
                              ),
                            ),
                          ),
                          const SizedBox(width: 19),
                          Expanded(
                            child: _ColorList(
                              title: 'Selected',
                              rows: [
                                _ColorRow(
                                  AccentPreset.match.label,
                                  _themeAccent(prefs),
                                  AccentPreset.match,
                                ),
                                for (final preset in _presets)
                                  _ColorRow(preset.label, preset.color, preset),
                                _ColorRow.custom(
                                  active: selectedChoice == AccentPreset.custom,
                                  color: Color(
                                    prefs.get(UserPreferences.selectedCustomColor),
                                  ),
                                ),
                              ],
                              current: selectedChoice,
                              onPick: (preset) => _pick(
                                context,
                                prefs,
                                preset: preset,
                                choice: UserPreferences.selectedPreset,
                                custom: UserPreferences.selectedCustomColor,
                                gridTitle: 'Custom Selected',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // Not const: it reads the live colours on every rebuild.
                      _ThemePreview(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A focusable tile of the panel: faint at rest, lighter when current,
/// the white platter with the accent outline when focused.
class _PanelTile extends StatefulWidget {
  const _PanelTile({
    required this.current,
    required this.onTap,
    required this.builder,
    this.height = 55,
    this.autofocus = false,
    this.edge,
  });

  final bool current;
  final VoidCallback onTap;
  final Widget Function(Color foreground) builder;
  final double height;
  final bool autofocus;

  /// The arrow with nothing past this tile. Left to Flutter, it would reach
  /// for a color scrolled out of sight in one of the lists.
  final LogicalKeyboardKey? edge;

  @override
  State<_PanelTile> createState() => _PanelTileState();
}

class _PanelTileState extends State<_PanelTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: widget.autofocus,
      onFocusChange: (focused) {
        if (focused) {
          Scrollable.ensureVisible(
            context,
            alignment: 0.5,
            duration: const Duration(milliseconds: 100),
          );
        }
        setState(() => _focused = focused);
      },
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent && event.logicalKey.isSelectKey) {
          widget.onTap();
          return KeyEventResult.handled;
        }
        return event.isActionable && event.logicalKey == widget.edge
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(
            color: _focused
                ? EmbxSettingsMetrics.focusedFill
                : Colors.white.withValues(alpha: widget.current ? 0.12 : 0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _focused ? AppColorScheme.accent : Colors.transparent,
              width: 2,
            ),
          ),
          child: widget.builder(
            _focused ? EmbxSettingsMetrics.focusedText : Colors.white,
          ),
        ),
      ),
    );
  }
}

Widget _colorDot(Color color, {double size = 22}) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    color: color,
    shape: BoxShape.circle,
    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
  ),
);

class _LookTile extends StatelessWidget {
  const _LookTile({required this.look, required this.prefs});

  final ThemeLook look;
  final UserPreferences prefs;

  bool get _current =>
      prefs.get(UserPreferences.accentPreset) == look.accent &&
      prefs.get(UserPreferences.selectedPreset) ==
          (look.selected ?? AccentPreset.match);

  @override
  Widget build(BuildContext context) {
    return _PanelTile(
      current: _current,
      edge: LogicalKeyboardKey.arrowUp,
      onTap: () => unawaited(prefs.applyThemeLook(look)),
      builder: (foreground) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _colorDot((look.selected ?? look.accent).color!, size: 14),
              const SizedBox(width: 5),
              _colorDot(look.accent.color!, size: 14),
            ],
          ),
          const SizedBox(height: 6),
          Text(look.label, style: TextStyle(fontSize: 17, color: foreground)),
        ],
      ),
    );
  }
}

class _GlassTile extends StatelessWidget {
  const _GlassTile({required this.prefs});

  final UserPreferences prefs;

  @override
  Widget build(BuildContext context) {
    final on = prefs.get(UserPreferences.selectedGlass);
    return _PanelTile(
      current: on,
      edge: LogicalKeyboardKey.arrowUp,
      onTap: () => unawaited(prefs.set(UserPreferences.selectedGlass, !on)),
      builder: (foreground) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Glass', style: TextStyle(fontSize: 17, color: foreground)),
          Text(
            on ? 'On' : 'Off',
            style: TextStyle(
              fontSize: 17,
              color: foreground.withValues(alpha: 0.62),
            ),
          ),
        ],
      ),
    );
  }
}

/// One row of a colour list. A null [color] on the custom row draws the
/// rainbow until a custom colour is in use.
class _ColorRow {
  const _ColorRow(this.label, this.color, this.preset, {this.note});

  _ColorRow.custom({required bool active, required Color color})
    : label = 'Custom…',
      color = active ? color : null,
      preset = AccentPreset.custom,
      note = active ? _ColorGridDialog.nameOf(color) : null;

  final String label;
  final Color? color;
  final AccentPreset preset;
  final String? note;
}

class _ColorList extends StatelessWidget {
  const _ColorList({
    required this.title,
    required this.rows,
    required this.current,
    required this.onPick,
    this.autofocus = false,
  });

  final String title;
  final List<_ColorRow> rows;
  final AccentPreset current;
  final ValueChanged<AccentPreset> onPick;
  final bool autofocus;

  static const _rainbow = SweepGradient(
    colors: [
      Color(0xFFFF4D4D),
      Color(0xFFFFB84D),
      Color(0xFFFFEB4D),
      Color(0xFF4DDB7A),
      Color(0xFF4DB8FF),
      Color(0xFF9B6BFF),
      Color(0xFFFF4D4D),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final currentIndex = rows.indexWhere((row) => row.preset == current);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 5, bottom: 7),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 17,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
        ),
        SizedBox(
          height: _ThemeColorsPanel._listHeight,
          child: ListView.separated(
            padding: const EdgeInsets.all(2),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 4),
            itemBuilder: (context, index) {
              final row = rows[index];
              final isCurrent = index == currentIndex;
              return _PanelTile(
                height: 36,
                current: isCurrent,
                autofocus: autofocus && isCurrent,
                edge: index == rows.length - 1
                    ? LogicalKeyboardKey.arrowDown
                    : null,
                onTap: () => onPick(row.preset),
                builder: (foreground) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      if (row.color case final color?)
                        _colorDot(color)
                      else
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: _rainbow,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.3),
                            ),
                          ),
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          row.label,
                          maxLines: 1,
                          style: TextStyle(fontSize: 17, color: foreground),
                        ),
                      ),
                      if (row.note case final note?)
                        Text(
                          note,
                          style: TextStyle(
                            fontSize: 17,
                            color: foreground.withValues(alpha: 0.62),
                          ),
                        ),
                      if (isCurrent) ...[
                        const SizedBox(width: 10),
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: foreground,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

enum _PreviewTabState { selected, focused, idle }

const _previewGround = Color(0xFF0B0C10);

/// A top-bar tab drawn selected, focused or idle in the live colours.
class _PreviewTab extends StatelessWidget {
  const _PreviewTab(this.label, this.state, {this.compact = false});

  final String label;
  final _PreviewTabState state;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (fill, text, border) = switch (state) {
      _PreviewTabState.selected => (
        AppColorScheme.selectedFill,
        AppColorScheme.selectedContent,
        AppColorScheme.selectedStroke.withValues(alpha: 0.55),
      ),
      _PreviewTabState.focused => (
        Colors.white,
        EmbxSettingsMetrics.focusedText,
        AppColorScheme.accent,
      ),
      _PreviewTabState.idle => (
        Colors.transparent,
        Colors.white.withValues(alpha: 0.62),
        Colors.transparent,
      ),
    };
    return Container(
      height: compact ? 26 : 34,
      padding: EdgeInsets.symmetric(horizontal: compact ? 11 : 17),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: border,
          width: state == _PreviewTabState.focused ? 2 : 1,
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(fontSize: compact ? 13 : 16, color: text),
      ),
    );
  }
}

/// Sample tabs, a focused poster, season chips and the loading spinner.
class _ThemePreview extends StatelessWidget {
  const _ThemePreview();

  Widget _chip(String label, {required bool selected}) => Container(
    height: 34,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: selected ? AppColorScheme.selectedFill : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: selected
            ? AppColorScheme.selectedStroke
            : Colors.white.withValues(alpha: 0.25),
      ),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 17,
        color: selected ? AppColorScheme.selectedContent : Colors.white,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _previewGround,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Not const: the tabs read the live colours on every rebuild.
          Row(
            children: [
              _PreviewTab('Home', _PreviewTabState.selected),
              const SizedBox(width: 10),
              _PreviewTab('Movies', _PreviewTabState.focused),
              const SizedBox(width: 10),
              _PreviewTab('Series', _PreviewTabState.idle),
              const SizedBox(width: 10),
              _PreviewTab('Calendar', _PreviewTabState.idle),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 36,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: AppColorScheme.accent, width: 2),
                ),
              ),
              const SizedBox(width: 12),
              _chip('Season 1', selected: true),
              const SizedBox(width: 12),
              _chip('Season 2', selected: false),
              const Spacer(),
              Text(
                'Loading spinner',
                style: TextStyle(
                  fontSize: 17,
                  color: Colors.white.withValues(alpha: 0.55),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 26,
                height: 26,
                child: EmbxSpinner(
                  color: AppColorScheme.accent,
                  strokeWidth: 2.4,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The live part of the Appearance → Theme Colors row: sample tabs on their
/// own dark ground, then the selected and accent colours as two tiles.
class _ThemeColorsRowSamples extends StatelessWidget {
  const _ThemeColorsRowSamples();

  Widget _tile(Color color) => Container(
    width: 36,
    height: 17,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: _previewGround,
            borderRadius: BorderRadius.circular(10),
          ),
          // Not const: the tabs read the live colours on every rebuild.
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PreviewTab('Home', _PreviewTabState.selected, compact: true),
              const SizedBox(width: 3),
              _PreviewTab('Movies', _PreviewTabState.focused, compact: true),
              const SizedBox(width: 3),
              _PreviewTab('Series', _PreviewTabState.idle, compact: true),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _tile(AppColorScheme.selected),
        const SizedBox(width: 6),
        _tile(AppColorScheme.accent),
      ],
    );
  }
}

/// The custom colour grid: a column per hue and ten tones down, each named
/// "<tone> <hue>", with the name of the focused swatch beside the title.
class _ColorGridDialog extends StatefulWidget {
  const _ColorGridDialog({required this.title, required this.current});

  final String title;
  final Color? current;

  static const _hues = <(String, double, double)>[
    ('Red', 355, 1),
    ('Orange', 22, 1),
    ('Gold', 45, 1),
    ('Yellow', 60, 1),
    ('Lime', 85, 1),
    ('Green', 135, 1),
    ('Teal', 175, 1),
    ('Sky', 200, 1),
    ('Blue', 225, 1),
    ('Purple', 270, 1),
    ('Pink', 320, 1),
    ('Slate', 215, 0.35),
  ];

  static const _tones = <(String, double, double)>[
    ('Pastel', 0.30, 1.00),
    ('Light', 0.55, 1.00),
    ('Vivid', 0.95, 1.00),
    ('Medium', 0.85, 0.80),
    ('Strong', 0.95, 0.65),
    ('Dark', 0.90, 0.50),
    ('Deep', 0.85, 0.38),
    ('Midnight', 0.80, 0.26),
    ('Dusty', 0.45, 0.75),
    ('Muted', 0.30, 0.55),
  ];

  static const _grays = <(String, int)>[
    ('Snow', 0xFFF5F6F8),
    ('Fog', 0xFFE0E3E8),
    ('Silver', 0xFFC6CAD1),
    ('Ash', 0xFFAEB3BC),
    ('Light Gray', 0xFF969CA7),
    ('Gray', 0xFF7F8590),
    ('Dim Gray', 0xFF686E79),
    ('Stone', 0xFF525863),
    ('Charcoal', 0xFF3D424C),
    ('Coal', 0xFF2A2E36),
  ];

  static final List<(String, Color)> palette = [
    for (final (index, (tone, saturation, value)) in _tones.indexed) ...[
      for (final (hue, degrees, scale) in _hues)
        (
          '$tone $hue',
          HSVColor.fromAHSV(1, degrees, saturation * scale, value).toColor(),
        ),
      (_grays[index].$1, Color(_grays[index].$2)),
    ],
  ];

  static int get columns => _hues.length + 1;

  static String? nameOf(Color color) {
    for (final (name, swatch) in palette) {
      if (swatch.toARGB32() == color.toARGB32()) return name;
    }
    return null;
  }

  @override
  State<_ColorGridDialog> createState() => _ColorGridDialogState();
}

class _ColorGridDialogState extends State<_ColorGridDialog> {
  late String _focusedName;
  late final int _initialIndex;

  @override
  void initState() {
    super.initState();
    final palette = _ColorGridDialog.palette;
    final current = widget.current?.toARGB32();
    final index = palette.indexWhere((entry) => entry.$2.toARGB32() == current);
    _initialIndex = index < 0 ? 0 : index;
    _focusedName = palette[_initialIndex].$1;
  }

  @override
  Widget build(BuildContext context) {
    final palette = _ColorGridDialog.palette;
    final columns = _ColorGridDialog.columns;
    final current = widget.current?.toARGB32();
    return Center(
      child: Material(
        color: EmbxSettingsMetrics.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(19),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 19, 22, 19),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    _focusedName,
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FocusScope(
                autofocus: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var row = 0; row * columns < palette.length; row++)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var col = 0; col < columns; col++)
                            _GridSwatch(
                              color: palette[row * columns + col].$2,
                              selected:
                                  palette[row * columns + col].$2.toARGB32() ==
                                  current,
                              autofocus: row * columns + col == _initialIndex,
                              onFocused: () => setState(
                                () => _focusedName =
                                    palette[row * columns + col].$1,
                              ),
                              onSelect: () => Navigator.of(
                                context,
                              ).pop(palette[row * columns + col].$2),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One grid cell. Focus is a white ring, which reads against any colour.
class _GridSwatch extends StatefulWidget {
  const _GridSwatch({
    required this.color,
    required this.selected,
    required this.autofocus,
    required this.onFocused,
    required this.onSelect,
  });

  final Color color;
  final bool selected;
  final bool autofocus;
  final VoidCallback onFocused;
  final VoidCallback onSelect;

  @override
  State<_GridSwatch> createState() => _GridSwatchState();
}

class _GridSwatchState extends State<_GridSwatch> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: widget.autofocus,
      onFocusChange: (focused) {
        setState(() => _focused = focused);
        if (focused) widget.onFocused();
      },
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
          width: 36,
          height: 36,
          margin: const EdgeInsets.all(3.5),
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: _focused ? Colors.white : Colors.transparent,
              width: 2,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
            ),
            child: widget.selected
                ? Icon(
                    Icons.check,
                    size: 14,
                    color: widget.color.computeLuminance() > 0.5
                        ? Colors.black.withValues(alpha: 0.75)
                        : Colors.white,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
