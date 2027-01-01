part of '../settings_side_panel.dart';

/// The Theme Colors panel: the switches beside the title, a row of
/// ready-made looks, then two independent lists, Accent and Selected, with a
/// live preview underneath.
/// A pick applies at once and the panel stays open until Back. "Custom…"
/// opens the named colour grid.
Future<void> showThemeColorsPanel(BuildContext context) =>
    PlatformDetection.useMobileUi
    ? context.pushSettingsScreen(const _PhoneThemeColorsPage())
    : showFocusRestoringDialog<void>(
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

class _ThemeColorsPanel extends StatefulWidget {
  const _ThemeColorsPanel();

  static const _listHeight = 245.0;

  @override
  State<_ThemeColorsPanel> createState() => _ThemeColorsPanelState();
}

enum _PanelPart { rainbow, glass, looks, accent, selected }

/// Up and Down between the panel's parts are set by hand: left to Flutter,
/// they reach for tiles scrolled out of sight in the other parts.
class _ThemeColorsPanelState extends State<_ThemeColorsPanel> {
  final _nodes = <(_PanelPart, Enum?), FocusNode>{};
  final _last = <_PanelPart, Enum?>{};

  FocusNode _node(_PanelPart part, Enum? value) =>
      _nodes[(part, value)] ??= FocusNode(
        debugLabel: '${part.name} ${value?.name ?? ''}'.trim(),
      );

  @override
  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// Back to the tile last used in [part], else the one in use.
  void _enter(_PanelPart part) {
    final prefs = GetIt.instance<UserPreferences>();
    final Enum? inUse = switch (part) {
      _PanelPart.rainbow || _PanelPart.glass => null,
      _PanelPart.looks =>
        _looks.where((look) => _inUse(prefs, look)).firstOrNull ??
            _looks.first,
      _PanelPart.accent => prefs.get(UserPreferences.accentPreset),
      _PanelPart.selected => prefs.get(UserPreferences.selectedPreset),
    };
    final last = _nodes[(part, _last[part])];
    final node = last?.context != null ? last! : _node(part, inUse);
    node.requestFocus();
  }

  /// The player's bar is only drawn this way with a remote or a mouse.
  static bool get _hasRainbow => !PlatformDetection.useMobileUi;

  static List<ThemeLook> get _looks => [
    for (final look in ThemeLook.values)
      if (_hasRainbow || look != ThemeLook.rainbow) look,
  ];

  bool _switchArrow(_PanelPart part, LogicalKeyboardKey key) {
    if (key.isDownKey) {
      _enter(_PanelPart.looks);
    } else if (key.isLeftKey && part == _PanelPart.glass && _hasRainbow) {
      _enter(_PanelPart.rainbow);
    } else if (key.isRightKey && part == _PanelPart.rainbow) {
      _enter(_PanelPart.glass);
    }
    return key.isDirectional;
  }

  bool _lookArrow(ThemeLook look, LogicalKeyboardKey key) {
    if (key.isUpKey) {
      _enter(_PanelPart.glass);
      return true;
    }
    if (key.isDownKey) {
      final x = _node(_PanelPart.looks, look).rect.center.dx;
      _enter(
        x > MediaQuery.sizeOf(context).width / 2
            ? _PanelPart.selected
            : _PanelPart.accent,
      );
      return true;
    }
    return key.isLeftKey && look == _looks.first ||
        key.isRightKey && look == _looks.last;
  }

  bool _listArrow(
    _PanelPart part,
    LogicalKeyboardKey key, {
    required bool first,
    required bool last,
  }) {
    if (key.isUpKey && first) {
      _enter(_PanelPart.looks);
      return true;
    }
    return key.isDownKey && last ||
        key.isLeftKey && part == _PanelPart.accent ||
        key.isRightKey && part == _PanelPart.selected;
  }

  static bool _inUse(UserPreferences prefs, ThemeLook look) =>
      prefs.get(UserPreferences.accentPreset) == look.accent &&
      prefs.get(UserPreferences.selectedPreset) ==
          (look.selected ?? AccentPreset.match);

  /// The colors on offer, and [current] while it is one no longer offered.
  static List<AccentPreset> _presets(AccentPreset current) => [
    for (final preset in AccentPreset.values)
      if (preset.color != null &&
          (!preset.retired || preset == current) &&
          (_hasRainbow || preset != AccentPreset.rainbow))
        preset,
  ];

  Widget _list(
    _PanelPart part, {
    required String title,
    required List<_ColorRow> rows,
    required AccentPreset current,
    required ValueChanged<AccentPreset> onPick,
  }) => _ColorList(
    title: title,
    autofocus: part == _PanelPart.accent,
    rows: rows,
    current: current,
    onPick: onPick,
    nodeOf: (preset) => _node(part, preset),
    onFocused: (preset) => _last[part] = preset,
    onArrow: (index, key) => _listArrow(
      part,
      key,
      first: index == 0,
      last: index == rows.length - 1,
    ),
  );

  static Future<void> _pick(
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
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Theme Colors',
                              style: TextStyle(
                                fontSize: 25,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          if (_hasRainbow) ...[
                            _SwitchTile(
                              label: 'Rainbow Progress Bar',
                              prefs: prefs,
                              preference: UserPreferences.rainbowProgressBar,
                              focusNode: _node(_PanelPart.rainbow, null),
                              onArrow: (key) =>
                                  _switchArrow(_PanelPart.rainbow, key),
                            ),
                            const SizedBox(width: 10),
                          ],
                          _SwitchTile(
                            label: 'Glass',
                            prefs: prefs,
                            preference: UserPreferences.selectedGlass,
                            focusNode: _node(_PanelPart.glass, null),
                            onArrow: (key) =>
                                _switchArrow(_PanelPart.glass, key),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          spacing: 7,
                          children: [
                            for (final look in _looks)
                              _LookTile(
                                look: look,
                                current: _inUse(prefs, look),
                                focusNode: _node(_PanelPart.looks, look),
                                onTap: () =>
                                    unawaited(prefs.applyThemeLook(look)),
                                onFocused: () => _last[_PanelPart.looks] = look,
                                onArrow: (key) => _lookArrow(look, key),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _list(
                              _PanelPart.accent,
                              title: 'Accent',
                              rows: [
                                for (final preset in _presets(accentChoice))
                                  _ColorRow.preset(preset),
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
                            child: _list(
                              _PanelPart.selected,
                              title: 'Selected',
                              rows: [
                                _ColorRow(
                                  AccentPreset.match.label,
                                  _themeAccent(prefs),
                                  AccentPreset.match,
                                ),
                                for (final preset in _presets(selectedChoice))
                                  if (preset != AccentPreset.rainbow)
                                    _ColorRow.preset(preset),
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
    this.focusNode,
    this.onFocused,
    this.onArrow,
  });

  final bool current;
  final VoidCallback onTap;
  final Widget Function(Color foreground) builder;
  final double height;
  final bool autofocus;

  final FocusNode? focusNode;
  final VoidCallback? onFocused;

  /// Takes an arrow the panel handles itself, and says whether it did.
  final bool Function(LogicalKeyboardKey key)? onArrow;

  @override
  State<_PanelTile> createState() => _PanelTileState();
}

class _PanelTileState extends State<_PanelTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) {
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onFocusChange: (focused) {
        if (focused) {
          widget.onFocused?.call();
          if (!PlatformDetection.isPc || !InputModeTracker.pointerInUse) {
            Scrollable.ensureVisible(
              context,
              alignment: 0.5,
              duration: const Duration(milliseconds: 100),
            );
          }
        }
        setState(() => _focused = focused);
      },
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent && event.logicalKey.isSelectKey) {
          widget.onTap();
          return KeyEventResult.handled;
        }
        final taken =
            event.isActionable &&
            (widget.onArrow?.call(event.logicalKey) ?? false);
        return taken ? KeyEventResult.handled : KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(
            color: lit
                ? EmbxSettingsMetrics.focusedFill
                : Colors.white.withValues(alpha: widget.current ? 0.12 : 0.05),
            borderRadius: BorderRadius.circular(10),
            border: AccentRing.all(
              color: lit ? AppColorScheme.accent : Colors.transparent,
              width: 2,
            ),
          ),
          child: widget.builder(
            lit ? EmbxSettingsMetrics.focusedText : Colors.white,
          ),
        ),
      ),
    );
  }
}

Color? _dotColor(AccentPreset preset) =>
    preset == AccentPreset.rainbow ? null : preset.color;

/// A dot in [color], or in every color without one.
Widget _colorDot(Color? color, {double size = 22}) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    color: color,
    shape: BoxShape.circle,
    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
  ),
  child: color == null ? const CustomPaint(painter: _RainbowDot()) : null,
);

/// A dot in slices of plain color. The preview's spinner has the panel drawn
/// again every frame, and a round gradient in it brought graphics drivers down.
class _RainbowDot extends CustomPainter {
  const _RainbowDot();

  static const _slices = 24;

  @override
  void paint(Canvas canvas, Size size) {
    const slice = 2 * math.pi / _slices;
    final paint = Paint();
    for (var i = 0; i < _slices; i++) {
      paint.color = rainbowAt((i + 0.5) / _slices);
      canvas.drawArc(Offset.zero & size, i * slice, slice * 1.1, true, paint);
    }
  }

  @override
  bool shouldRepaint(_RainbowDot old) => false;
}

class _LookTile extends StatelessWidget {
  const _LookTile({
    required this.look,
    required this.current,
    required this.focusNode,
    required this.onTap,
    required this.onFocused,
    required this.onArrow,
  });

  final ThemeLook look;
  final bool current;
  final FocusNode focusNode;
  final VoidCallback onTap;
  final VoidCallback onFocused;
  final bool Function(LogicalKeyboardKey key) onArrow;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 104),
      child: IntrinsicWidth(
        child: _PanelTile(
          current: current,
          focusNode: focusNode,
          onTap: onTap,
          onFocused: onFocused,
          onArrow: onArrow,
          builder: (foreground) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _colorDot(_dotColor(look.selected ?? look.accent), size: 14),
                    const SizedBox(width: 5),
                    _colorDot(_dotColor(look.accent), size: 14),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  look.label,
                  maxLines: 1,
                  style: TextStyle(fontSize: 17, color: foreground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.label,
    required this.prefs,
    required this.preference,
    required this.focusNode,
    required this.onArrow,
  });

  final String label;
  final UserPreferences prefs;
  final Preference<bool> preference;
  final FocusNode focusNode;
  final bool Function(LogicalKeyboardKey key) onArrow;

  @override
  Widget build(BuildContext context) {
    final on = prefs.get(preference);
    return _PanelTile(
      height: 42,
      current: false,
      focusNode: focusNode,
      onArrow: onArrow,
      onTap: () => unawaited(prefs.set(preference, !on)),
      builder: (foreground) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 14,
          children: [
            Text(label, style: TextStyle(fontSize: 17, color: foreground)),
            EmbxSwitch(value: on, focused: focusNode.hasFocus),
          ],
        ),
      ),
    );
  }
}

/// One row of a colour list. A null [color] draws the rainbow, as the custom
/// row does until a custom colour is in use.
class _ColorRow {
  const _ColorRow(this.label, this.color, this.preset, {this.note});

  _ColorRow.preset(AccentPreset preset)
    : this(preset.label, _dotColor(preset), preset);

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
    required this.nodeOf,
    required this.onFocused,
    required this.onArrow,
    this.autofocus = false,
  });

  final String title;
  final List<_ColorRow> rows;
  final AccentPreset current;
  final ValueChanged<AccentPreset> onPick;
  final FocusNode Function(AccentPreset preset) nodeOf;
  final ValueChanged<AccentPreset> onFocused;
  final bool Function(int index, LogicalKeyboardKey key) onArrow;
  final bool autofocus;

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
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(2),
            child: Column(
              spacing: 4,
              children: [
                for (final (index, row) in rows.indexed)
                  _tile(row, index, isCurrent: index == currentIndex),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _tile(_ColorRow row, int index, {required bool isCurrent}) =>
      _PanelTile(
        height: 36,
        current: isCurrent,
        autofocus: autofocus && isCurrent,
        focusNode: nodeOf(row.preset),
        onFocused: () => onFocused(row.preset),
        onArrow: (key) => onArrow(index, key),
        onTap: () => onPick(row.preset),
        builder: (foreground) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              _colorDot(row.color),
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
        AppColorScheme.accentIsRainbow
            ? AppColorScheme.accent
            : AppColorScheme.selectedStroke.withValues(alpha: 0.55),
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
        gradient: state == _PreviewTabState.selected
            ? AppColorScheme.selectedShine
            : null,
        borderRadius: BorderRadius.circular(20),
        border: AccentRing.all(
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
      gradient: selected ? AppColorScheme.selectedShine : null,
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

  Widget _progressBar() {
    if (PlatformDetection.useMobileUi) return const SizedBox.shrink();
    final rainbow = GetIt.instance<UserPreferences>().get(
      UserPreferences.rainbowProgressBar,
    );
    return Container(
      height: 6,
      decoration: BoxDecoration(
        color: rainbow ? null : AppColorScheme.accent,
        gradient: rainbow ? rainbowBarGradient : null,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }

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
                  border: AccentRing.all(color: AppColorScheme.accent, width: 2),
                ),
              ),
              const SizedBox(width: 12),
              _chip('Season 1', selected: true),
              const SizedBox(width: 12),
              _chip('Season 2', selected: false),
              const SizedBox(width: 24),
              Expanded(child: _progressBar()),
              const SizedBox(width: 24),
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
                child: const EmbxSpinner(strokeWidth: 2.4),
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
        // A phone's row has room for the two colours alone.
        if (!PlatformDetection.useMobileUi) ...[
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
        ],
        _tile(AppColorScheme.selected),
        const SizedBox(width: 6),
        _tile(AppColorScheme.accent),
      ],
    );
  }
}

/// The custom colour grid: two rows of bright hues, which suit the outlines, a
/// row of deep ones, which suit the fills, then white and silver. The name of
/// the focused swatch is beside the title.
class _ColorGridDialog extends StatefulWidget {
  const _ColorGridDialog({required this.title, required this.current});

  final String title;
  final Color? current;

  /// Twelve, or half as many where a phone is held upright.
  static int columnsFor(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 600 ? 6 : 12;

  static const palette = <(String, Color)>[
    ('Red', Color(0xFFFE052C)),
    ('Orange', Color(0xFFFE7801)),
    ('Amber', Color(0xFFFEA701)),
    ('Yellow', Color(0xFFFFDE11)),
    ('Lime', Color(0xFFC3FF04)),
    ('Green', Color(0xFF00FD49)),
    ('Mint', Color(0xFF0EFFB4)),
    ('Aqua', Color(0xFF1BFFEB)),
    ('Sky', Color(0xFF00C6FA)),
    ('Blue', Color(0xFF0083FC)),
    ('Violet', Color(0xFF8558FE)),
    ('Magenta', Color(0xFFF007FF)),
    ('Vermilion', Color(0xFFFD5204)),
    ('Tangerine', Color(0xFFFF9203)),
    ('Sunshine', Color(0xFFFCC100)),
    ('Citron', Color(0xFFEDF400)),
    ('Spring', Color(0xFF87FE00)),
    ('Emerald', Color(0xFF06FE8F)),
    ('Seafoam', Color(0xFF10FED2)),
    ('Cyan', Color(0xFF00EAFD)),
    ('Azure', Color(0xFF0EABFF)),
    ('Indigo', Color(0xFF5D6AFF)),
    ('Purple', Color(0xFFAD2BFF)),
    ('Rose', Color(0xFFFF038E)),
    ('Deep Red', Color(0xFFE40033)),
    ('Raspberry', Color(0xFFDF0160)),
    ('Deep Pink', Color(0xFFDA0081)),
    ('Fuchsia', Color(0xFFD000A7)),
    ('Orchid', Color(0xFFBF00D7)),
    ('Deep Purple', Color(0xFFAB01FC)),
    ('Grape', Color(0xFF913CFF)),
    ('Deep Violet', Color(0xFF7752FF)),
    ('Royal Blue', Color(0xFF5163FE)),
    ('Deep Blue', Color(0xFF0173F5)),
    ('Petrol', Color(0xFF0584B8)),
    ('Deep Green', Color(0xFF009342)),
    ('White', Color(0xFFFFFFFF)),
    ('Silver', Color(0xFFCDD2DB)),
  ];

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
    final columns = _ColorGridDialog.columnsFor(context);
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
                    style: TextStyle(
                      fontSize: PlatformDetection.useMobileUi ? 20 : 25,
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var row = 0; row * columns < palette.length; row++)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (
                            var col = 0;
                            col < columns && row * columns + col < palette.length;
                            col++
                          )
                            _GridSwatch(
                              color: palette[row * columns + col].$2,
                              selected:
                                  palette[row * columns + col].$2.toARGB32() ==
                                  current,
                              autofocus: row * columns + col == _initialIndex,
                              last: row * columns + col == palette.length - 1,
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
    required this.last,
    required this.onFocused,
    required this.onSelect,
  });

  final Color color;
  final bool selected;
  final bool autofocus;

  /// The short last row ends here, and Right would jump to a longer one.
  final bool last;
  final VoidCallback onFocused;
  final VoidCallback onSelect;

  @override
  State<_GridSwatch> createState() => _GridSwatchState();
}

class _GridSwatchState extends State<_GridSwatch> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) {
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
        if (widget.last && event.isActionable && event.logicalKey.isRightKey) {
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
              color: lit ? Colors.white : Colors.transparent,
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
