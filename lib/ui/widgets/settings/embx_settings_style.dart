import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../util/focus/dpad_keys.dart';
import '../../../util/platform_detection.dart';

/// BK's Settings look on EmbX's TV canvas: BK's dp sizes times 1.2.
///
/// Settings marks its subtree with [EmbxSettingsScope], and the shared rows,
/// group titles and pickers draw BK's way inside it. Everywhere else they
/// keep their own look.
class EmbxSettingsScope extends InheritedWidget {
  const EmbxSettingsScope({super.key, required super.child});

  @override
  bool updateShouldNotify(EmbxSettingsScope oldWidget) => false;
}

/// Whether [context] draws BK's Settings rows.
bool embxSettingsRows(BuildContext context) =>
    PlatformDetection.isTV &&
    context.getInheritedWidgetOfExactType<EmbxSettingsScope>() != null;

abstract final class EmbxSettingsMetrics {
  static const rowHeight = 46.0;
  static const rowMaxWidth = 648.0;
  static const rowRadius = 8.0;
  static const rowPadding = 14.0;
  static const rowGap = 5.0;
  static const groupGap = 12.0;
  static const textSize = 18.0;

  /// Settings is drawn on black, as BK's is.
  static const background = Color(0xFF000000);

  /// Picker cards and the profile menu.
  static const elevated = Color(0xFF15171C);

  /// The white platter a focused row turns into, and the text on it.
  static const focusedFill = Color(0xFFF2F2F7);
  static const focusedText = Color(0xFF0B0B0F);
  static const destructive = Color(0xFFF06A6A);
  static const destructiveFocused = Color(0xFFB00020);
}

/// One BK settings row: the name on the left, the value and a chevron on the
/// right. At rest a faint fill with a hairline, focused a white platter with
/// the accent outline.
class EmbxSettingsRow extends StatefulWidget {
  const EmbxSettingsRow({
    super.key,
    required this.title,
    this.value,
    this.valueEmphasis = false,
    this.chevron = false,
    this.onTap,
    this.onKeyEvent,
    this.onFocusChange,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.destructive = false,
    this.trailing,
  });

  final Widget title;
  final String? value;

  /// Drawn after [value], for rows that show options or colours inline.
  /// Given whether the row has focus.
  final Widget Function(bool focused)? trailing;

  /// Draws [value] bolder and brighter, as BK's switches show "On".
  final bool valueEmphasis;
  final bool chevron;
  final VoidCallback? onTap;

  /// Runs before the row's own keys, for rows that step a value with Left and
  /// Right.
  final FocusOnKeyEventCallback? onKeyEvent;
  final ValueChanged<bool>? onFocusChange;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;
  final bool destructive;

  @override
  State<EmbxSettingsRow> createState() => _EmbxSettingsRowState();
}

class _EmbxSettingsRowState extends State<EmbxSettingsRow> {
  bool _focused = false;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!widget.enabled) return KeyEventResult.ignored;
    final custom = widget.onKeyEvent?.call(node, event);
    if (custom != null && custom != KeyEventResult.ignored) return custom;
    if (event is KeyDownEvent &&
        event.logicalKey.isSelectKey &&
        widget.onTap != null) {
      widget.onTap!();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final foreground = _focused
        ? (widget.destructive
              ? EmbxSettingsMetrics.destructiveFocused
              : EmbxSettingsMetrics.focusedText)
        : (widget.destructive ? EmbxSettingsMetrics.destructive : Colors.white);
    final value = widget.value;
    final row = Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      canRequestFocus: widget.enabled,
      onKeyEvent: _onKey,
      onFocusChange: (focused) {
        if (focused) {
          Scrollable.ensureVisible(
            context,
            alignment: 0.5,
            duration: const Duration(milliseconds: 120),
          );
        }
        setState(() => _focused = focused);
        widget.onFocusChange?.call(focused);
      },
      child: GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        child: Container(
          height: EmbxSettingsMetrics.rowHeight,
          padding: const EdgeInsets.symmetric(
            horizontal: EmbxSettingsMetrics.rowPadding,
          ),
          decoration: BoxDecoration(
            color: _focused
                ? EmbxSettingsMetrics.focusedFill
                : Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(EmbxSettingsMetrics.rowRadius),
            border: Border.all(
              color: _focused
                  ? AppColorScheme.accent
                  : Colors.white.withValues(alpha: 0.09),
              width: _focused ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: DefaultTextStyle(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: EmbxSettingsMetrics.textSize,
                    height: 1.25,
                    color: foreground,
                  ),
                  child: widget.title,
                ),
              ),
              if (value != null && value.isNotEmpty) ...[
                const SizedBox(width: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: EmbxSettingsMetrics.textSize,
                      height: 1.25,
                      fontWeight: widget.valueEmphasis
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: foreground.withValues(
                        alpha: widget.valueEmphasis ? 0.9 : 0.68,
                      ),
                    ),
                  ),
                ),
              ],
              if (widget.trailing case final trailing?) ...[
                const SizedBox(width: 12),
                trailing(_focused),
              ],
              if (widget.chevron) ...[
                const SizedBox(width: 10),
                Icon(
                  Icons.chevron_right,
                  size: 19,
                  color: foreground.withValues(alpha: 0.55),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: EmbxSettingsMetrics.rowMaxWidth,
        ),
        child: Opacity(opacity: widget.enabled ? 1 : 0.42, child: row),
      ),
    );
  }
}

/// A group of rows under BK's small uppercase title.
class EmbxSettingsGroupTitle extends StatelessWidget {
  const EmbxSettingsGroupTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, EmbxSettingsMetrics.groupGap + 10, 0, 7),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 17,
        height: 1.3,
        letterSpacing: 1.2,
        fontWeight: FontWeight.w600,
        color: Colors.white.withValues(alpha: 0.6),
      ),
    ),
  );
}

/// The rows of one group, BK's gap apart.
class EmbxSettingsGroupRows extends StatelessWidget {
  const EmbxSettingsGroupRows({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(height: EmbxSettingsMetrics.rowGap),
        children[i],
      ],
    ],
  );
}

/// BK's page header: the section glyph on a graphite tile, the title, and a
/// line saying what the page holds.
class EmbxSettingsPaneHeader extends StatelessWidget {
  const EmbxSettingsPaneHeader({
    super.key,
    this.icon,
    required this.title,
    this.blurb,
    this.actions,
  });

  final IconData? icon;
  final Widget title;
  final String? blurb;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    final blurb = this.blurb;
    return Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: Row(
        children: [
          if (icon != null) ...[
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: const Color(0xFF3A3A3C),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 22, color: Colors.white),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                DefaultTextStyle(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 25,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                  child: title,
                ),
                if (blurb != null && blurb.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    blurb,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      height: 1.3,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ],
            ),
          ),
          ...?actions,
        ],
      ),
    );
  }
}

/// The glyph and line a section's first page shows in its header.
class EmbxPaneInfo extends InheritedWidget {
  const EmbxPaneInfo({
    super.key,
    required this.icon,
    required this.blurb,
    required super.child,
  });

  final IconData icon;
  final String blurb;

  static EmbxPaneInfo? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<EmbxPaneInfo>();

  @override
  bool updateShouldNotify(EmbxPaneInfo oldWidget) => false;
}

/// BK's picker card: the title over "Choose an option", a hairline, then the
/// options.
class EmbxPickerCard extends StatelessWidget {
  const EmbxPickerCard({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: EmbxSettingsMetrics.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 456, maxHeight: 552),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 19, 17, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 25,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Choose an option',
                      style: TextStyle(
                        fontSize: 17,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0)
                        const SizedBox(height: EmbxSettingsMetrics.rowGap),
                      children[i],
                    ],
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

/// One option in [EmbxPickerCard]. The current option keeps the theme's
/// selected fill at rest.
class EmbxPickerOption extends StatefulWidget {
  const EmbxPickerOption({
    super.key,
    required this.label,
    this.subtitle,
    required this.selected,
    required this.onTap,
    this.autofocus = false,
  });

  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final bool autofocus;

  @override
  State<EmbxPickerOption> createState() => _EmbxPickerOptionState();
}

class _EmbxPickerOptionState extends State<EmbxPickerOption> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final foreground = _focused ? EmbxSettingsMetrics.focusedText : Colors.white;
    final subtitle = widget.subtitle;
    return Focus(
      autofocus: widget.autofocus,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent && event.logicalKey.isSelectKey) {
          widget.onTap();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: EmbxSettingsMetrics.rowHeight,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _focused
                ? EmbxSettingsMetrics.focusedFill
                : widget.selected
                ? AppColorScheme.selectedFill
                : Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(EmbxSettingsMetrics.rowRadius),
            border: Border.all(
              color: _focused ? AppColorScheme.accent : Colors.transparent,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.label,
                      style: TextStyle(
                        fontSize: EmbxSettingsMetrics.textSize,
                        fontWeight: widget.selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: foreground,
                      ),
                    ),
                    if (subtitle != null && subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 17,
                          color: foreground.withValues(alpha: 0.72),
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.selected)
                Icon(Icons.check, size: 20, color: foreground),
            ],
          ),
        ),
      ),
    );
  }
}

/// BK's editor card: a faint fill with a hairline, holding a header or a row.
class EmbxCard extends StatelessWidget {
  const EmbxCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(8.4),
      border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
    ),
    child: child,
  );
}

/// BK's small editor button: a labelled one (Edit, Done) or a square icon one
/// (move, show or hide). Focused it turns into the white platter with the
/// accent outline and grows a little.
class EmbxControlButton extends StatefulWidget {
  const EmbxControlButton({
    super.key,
    this.label,
    this.icon,
    this.tooltip,
    required this.onPressed,
    this.focusNode,
    this.autofocus = false,
  }) : assert(label != null || icon != null);

  final String? label;
  final IconData? icon;

  /// What a square button does, for screen readers.
  final String? tooltip;

  /// Null shows the button disabled; it then takes no focus.
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool autofocus;

  static const size = 46.0;

  @override
  State<EmbxControlButton> createState() => _EmbxControlButtonState();
}

class _EmbxControlButtonState extends State<EmbxControlButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final foreground = !enabled
        ? Colors.white.withValues(alpha: 0.28)
        : _focused
        ? EmbxSettingsMetrics.focusedText
        : Colors.white;
    final compact = widget.label == null;
    final label = widget.label;
    final icon = widget.icon;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.tooltip ?? label,
      child: Focus(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        canRequestFocus: enabled,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent &&
              event.logicalKey.isSelectKey &&
              enabled) {
            widget.onPressed!();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        onFocusChange: (focused) => setState(() => _focused = focused),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: AnimatedScale(
            scale: _focused ? 1.04 : 1,
            duration: const Duration(milliseconds: 90),
            child: Container(
              height: EmbxControlButton.size,
              width: compact ? EmbxControlButton.size : null,
              constraints: compact
                  ? null
                  : const BoxConstraints(minWidth: 82),
              padding: compact
                  ? null
                  : const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: !enabled
                    ? Colors.white.withValues(alpha: 0.04)
                    : _focused
                    ? EmbxSettingsMetrics.focusedFill
                    : Colors.white.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: _focused
                      ? AppColorScheme.accent
                      : Colors.white.withValues(alpha: 0.10),
                  width: _focused ? 2 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) Icon(icon, size: 22, color: foreground),
                  if (icon != null && label != null) const SizedBox(width: 6),
                  if (label != null)
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One page in the left column of BK's editors. The open page is lighter and
/// carries a check.
class EmbxPageButton extends StatefulWidget {
  const EmbxPageButton({
    super.key,
    required this.label,
    required this.active,
    required this.onPressed,
    this.focusNode,
    this.autofocus = false,
  });

  final String label;
  final bool active;
  final VoidCallback onPressed;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<EmbxPageButton> createState() => _EmbxPageButtonState();
}

class _EmbxPageButtonState extends State<EmbxPageButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final foreground = _focused ? EmbxSettingsMetrics.focusedText : Colors.white;
    return Semantics(
      button: true,
      selected: widget.active,
      child: Focus(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent && event.logicalKey.isSelectKey) {
            widget.onPressed();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        onFocusChange: (focused) => setState(() => _focused = focused),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: AnimatedScale(
            scale: _focused ? 1.02 : 1,
            duration: const Duration(milliseconds: 90),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              decoration: BoxDecoration(
                color: _focused
                    ? EmbxSettingsMetrics.focusedFill
                    : Colors.white.withValues(alpha: widget.active ? 0.18 : 0.05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _focused ? AppColorScheme.accent : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 19,
                        height: 1.2,
                        fontWeight: widget.active
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: foreground,
                      ),
                    ),
                  ),
                  if (widget.active) Icon(Icons.check, size: 22, color: foreground),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A BK switch row for a value that isn't a stored preference: "On" or "Off"
/// as its value, OK flips it.
class EmbxSwitchRow extends StatelessWidget {
  const EmbxSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.focusNode,
    this.autofocus = false,
  });

  final String title;
  final bool value;

  /// Null shows the row disabled.
  final ValueChanged<bool>? onChanged;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return EmbxSettingsRow(
      focusNode: focusNode,
      autofocus: autofocus,
      enabled: onChanged != null,
      title: Text(title),
      value: value ? 'On' : 'Off',
      valueEmphasis: value,
      onTap: onChanged == null ? null : () => onChanged(!value),
    );
  }
}

/// BK's segmented row: the options sit inline on the right, Left and Right
/// step through them and OK moves to the next. Left on the first option
/// goes back to the rail.
class EmbxSegmentedRow<T> extends StatelessWidget {
  const EmbxSegmentedRow({
    super.key,
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelect,
    this.autofocus = false,
    this.focusNode,
  });

  final String title;
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelect;
  final bool autofocus;
  final FocusNode? focusNode;

  int get _index {
    final index = options.indexWhere((option) => option.$1 == selected);
    return index < 0 ? 0 : index;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || options.isEmpty) return KeyEventResult.ignored;
    final index = _index;
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      if (index == 0) return KeyEventResult.ignored;
      onSelect(options[index - 1].$1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      if (index < options.length - 1) onSelect(options[index + 1].$1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return EmbxSettingsRow(
      autofocus: autofocus,
      focusNode: focusNode,
      title: Text(title),
      onKeyEvent: _onKey,
      onTap: options.isEmpty
          ? null
          : () => onSelect(options[(_index + 1) % options.length].$1),
      trailing: (focused) => Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: focused
              ? EmbxSettingsMetrics.focusedText.withValues(alpha: 0.09)
              : Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (value, label) in options)
              _segment(label, active: value == selected, focused: focused),
          ],
        ),
      ),
    );
  }

  Widget _segment(String label, {required bool active, required bool focused}) {
    final fill = active
        ? (focused ? EmbxSettingsMetrics.focusedText : AppColorScheme.selectedFill)
        : Colors.transparent;
    final color = active
        ? (focused ? EmbxSettingsMetrics.focusedFill : AppColorScheme.selectedContent)
        : (focused
              ? EmbxSettingsMetrics.focusedText.withValues(alpha: 0.72)
              : Colors.white.withValues(alpha: 0.6));
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 1),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontSize: 16,
          height: 1.2,
          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          color: color,
        ),
      ),
    );
  }
}

/// BK's colour row: a line of dots, Left and Right move through them and the
/// pick applies at once; OK opens [onOpen] when given.
class EmbxSwatchRow extends StatelessWidget {
  const EmbxSwatchRow({
    super.key,
    required this.title,
    required this.colors,
    required this.selected,
    required this.onSelect,
    this.onOpen,
  });

  final String title;
  final List<Color> colors;
  final Color selected;
  final ValueChanged<Color> onSelect;
  final VoidCallback? onOpen;

  int get _index => colors.indexWhere(
    (color) => color.toARGB32() & 0xFFFFFF == selected.toARGB32() & 0xFFFFFF,
  );

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || colors.isEmpty) return KeyEventResult.ignored;
    final index = _index;
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      if (index <= 0) return KeyEventResult.ignored;
      onSelect(colors[index - 1]);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      if (index < colors.length - 1) onSelect(colors[index + 1]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final current = _index;
    return EmbxSettingsRow(
      title: Text(title),
      onKeyEvent: _onKey,
      onTap: onOpen,
      trailing: (focused) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < colors.length; i++)
            Container(
              width: i == current ? 24 : 19,
              height: i == current ? 24 : 19,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: EdgeInsets.all(i == current ? 2 : 0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  width: i == current ? 2 : 1,
                  color: i == current
                      ? (focused ? EmbxSettingsMetrics.focusedText : Colors.white)
                      : (focused
                            ? EmbxSettingsMetrics.focusedText.withValues(alpha: 0.25)
                            : Colors.white.withValues(alpha: 0.25)),
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors[i].withValues(alpha: 1),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
