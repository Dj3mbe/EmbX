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
  });

  final Widget title;
  final String? value;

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
