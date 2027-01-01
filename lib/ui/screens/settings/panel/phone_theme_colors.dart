part of '../settings_side_panel.dart';

/// Theme Colors on a phone: the ready-made looks, then the accent and the
/// selected color as rows of their own. The panel's two lists side by side
/// don't fit there. A pick applies at once.
class _PhoneThemeColorsPage extends _EmbxRebuilding {
  const _PhoneThemeColorsPage();

  @override
  Widget buildPage(BuildContext context) {
    final prefs = _embxPrefs;
    final accent = prefs.get(UserPreferences.accentPreset);
    final selected = prefs.get(UserPreferences.selectedPreset);
    return _EmbxPage(
      title: 'Theme Colors',
      children: [
        const _SectionHeader('Looks'),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: EmbxPhoneMetrics.side,
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final look in _ThemeColorsPanelState._looks)
                _PhoneLook(
                  look: look,
                  current: _ThemeColorsPanelState._inUse(prefs, look),
                  onTap: () => unawaited(prefs.applyThemeLook(look)),
                ),
            ],
          ),
        ),
        const _SectionHeader('Colors'),
        adaptiveListSection(
          children: [
            _PhoneColorRow(
              title: 'Accent',
              caption: 'Icons, buttons and progress bars.',
              rows: [
                for (final preset in _ThemeColorsPanelState._presets(accent))
                  _ColorRow.preset(preset),
                _ColorRow.custom(
                  active: accent == AccentPreset.custom,
                  color: Color(prefs.get(UserPreferences.accentCustomColor)),
                ),
              ],
              current: accent,
              color: _themeAccent(prefs),
              onPick: (preset) => _ThemeColorsPanelState._pick(
                context,
                prefs,
                preset: preset,
                choice: UserPreferences.accentPreset,
                custom: UserPreferences.accentCustomColor,
                gridTitle: 'Custom Accent',
              ),
            ),
            _PhoneColorRow(
              title: 'Selected',
              caption: 'Behind the tab or season that is open.',
              rows: [
                _ColorRow(
                  AccentPreset.match.label,
                  _themeAccent(prefs),
                  AccentPreset.match,
                ),
                for (final preset in _ThemeColorsPanelState._presets(selected))
                  if (preset != AccentPreset.rainbow) _ColorRow.preset(preset),
                _ColorRow.custom(
                  active: selected == AccentPreset.custom,
                  color: Color(prefs.get(UserPreferences.selectedCustomColor)),
                ),
              ],
              current: selected,
              color: _themeSelected(prefs),
              onPick: (preset) => _ThemeColorsPanelState._pick(
                context,
                prefs,
                preset: preset,
                choice: UserPreferences.selectedPreset,
                custom: UserPreferences.selectedCustomColor,
                gridTitle: 'Custom Selected',
              ),
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.selectedGlass,
              title: 'Glass',
              subtitle: 'A light shine on the selected color.',
            ),
          ],
        ),
      ],
    );
  }
}

/// A row holding one of the two colors, over the list it is picked from.
class _PhoneColorRow extends StatelessWidget {
  const _PhoneColorRow({
    required this.title,
    required this.caption,
    required this.rows,
    required this.current,
    required this.color,
    required this.onPick,
  });

  final String title;
  final String caption;
  final List<_ColorRow> rows;
  final AccentPreset current;
  final Color color;
  final ValueChanged<AccentPreset> onPick;

  _ColorRow _rowOf(AccentPreset preset) =>
      rows.firstWhere((row) => row.preset == preset, orElse: () => rows.first);

  Future<void> _open(BuildContext context) async {
    final picked = await showSettingsPicker<AccentPreset>(
      context,
      title: title,
      values: [for (final row in rows) row.preset],
      current: current,
      labelOf: (preset) => _rowOf(preset).label,
      subtitleOf: (preset) => _rowOf(preset).note,
      leadingOf: (preset) => _colorDot(_rowOf(preset).color),
    );
    // Custom opens its grid again, to change the color in use.
    if (picked == null || picked == current && picked != AccentPreset.custom) {
      return;
    }
    onPick(picked);
  }

  @override
  Widget build(BuildContext context) => EmbxSettingsRow(
    title: Text(title),
    caption: caption,
    value: _rowOf(current).note ?? _rowOf(current).label,
    trailing: (_) => _colorDot(color),
    chevron: true,
    onTap: () => unawaited(_open(context)),
  );
}

class _PhoneLook extends StatelessWidget {
  const _PhoneLook({
    required this.look,
    required this.current,
    required this.onTap,
  });

  final ThemeLook look;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: current,
    child: Material(
      color: current
          ? EmbxSettingsMetrics.railSelected
          : EmbxSettingsMetrics.glass,
      shape: StadiumBorder(
        side: BorderSide(
          color: current ? AppColorScheme.accent : EmbxSettingsMetrics.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _colorDot(_dotColor(look.selected ?? look.accent), size: 14),
              const SizedBox(width: 5),
              _colorDot(_dotColor(look.accent), size: 14),
              const SizedBox(width: 9),
              Text(
                look.label,
                style: TextStyle(color: PhoneDetail.text, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
