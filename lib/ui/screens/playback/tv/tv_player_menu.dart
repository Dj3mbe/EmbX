import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:embx_design/embx_design.dart';

import '../../../../util/platform_detection.dart';
import '../../../widgets/embx_spinner.dart';
import '../../../widgets/pc_pointed.dart';
import 'tv_controls.dart';
import 'tv_player_chrome.dart';

/// The player's menus, after BK's (Silo's TvPlayerMenu): Audio, Subtitles
/// and Playback open from their buttons and sit above the timeline at the
/// right; Info opens at the top with Up.
enum TvPlayerMenu { audio, subtitles, playback, info }

/// A row in a menu. [onSelect] runs on OK; a row with a [value] and a
/// chevron opens a picker or a page in the menu's place.
class TvMenuItem {
  const TvMenuItem({
    required this.label,
    required this.onSelect,
    this.value,
    this.icon,
    this.swatch,
    this.chevron = true,
    this.enabled = true,
    this.checked = false,
  });

  final String label;
  final String? value;
  final IconData? icon;
  final Color? swatch;
  final bool chevron;
  final bool enabled;

  /// Marks the current choice in a list of tracks.
  final bool checked;
  final FutureOr<void> Function() onSelect;
}

class TvMenuSection {
  const TvMenuSection({this.header, required this.items});

  final String? header;
  final List<TvMenuItem> items;
}

/// A level of a menu. Built again on every rebuild of the player, so the
/// values it shows stay current.
typedef TvMenuPageBuilder = List<TvMenuSection> Function();

class TvMenuOption {
  const TvMenuOption(this.label, {this.detail, this.trailing, this.swatch});

  final String label;
  final String? detail;
  final String? trailing;
  final Color? swatch;
}

/// A list of choices that takes the menu's place. A choice made from a
/// menu's own rows is the change the viewer came for, so by default it
/// closes the menu; one on a style page goes back to the page.
class TvMenuPicker {
  const TvMenuPicker({
    required this.title,
    required this.options,
    required this.onChosen,
    this.selected,
    this.closesMenu = true,
  });

  final String title;
  final List<TvMenuOption> options;
  final int? selected;
  final bool closesMenu;
  final FutureOr<void> Function(int index) onChosen;
}

/// Which level of the open menu shows, and the row each level was left
/// from, so Back lands on the row that opened the level above it.
class TvPlayerMenuController extends ChangeNotifier {
  final _levels = <Object>[];
  final _returnRows = <int>[];
  int _focusRow = -1;

  bool get isOpen => _levels.isNotEmpty;
  bool get isAtRoot => _levels.length == 1;
  Object? get top => _levels.isEmpty ? null : _levels.last;

  /// The row to focus when the level on top shows; -1 for its default.
  int get focusRow => _focusRow;

  /// Opens on [root], at [focusRow] when given.
  void open(TvMenuPageBuilder root, {int focusRow = -1}) {
    _levels
      ..clear()
      ..add(root);
    _returnRows.clear();
    _focusRow = focusRow;
    notifyListeners();
  }

  /// The row whose OK is running, so a level it opens knows where Back
  /// returns to.
  int _selectingRow = -1;

  /// The row whose OK is running, for a row that leaves the menu and comes
  /// back to it.
  int get selectingRow => _selectingRow;

  void push(TvMenuPageBuilder page) => _push(page);

  void pushPicker(TvMenuPicker picker) => _push(picker);

  void _push(Object level) {
    _levels.add(level);
    _returnRows.add(_selectingRow);
    _focusRow = -1;
    notifyListeners();
  }

  /// Steps out one level. False when the root was showing, which is for the
  /// caller to close.
  bool back() {
    if (_levels.length <= 1) return false;
    _levels.removeLast();
    _focusRow = _returnRows.removeLast();
    notifyListeners();
    return true;
  }

  void close() {
    if (_levels.isEmpty) return;
    _levels.clear();
    _returnRows.clear();
    notifyListeners();
  }
}

/// The open menu or picker, at the right just above the timeline. Up and
/// Down move between its rows and stop at the ends; Left and Right on a
/// menu's own rows go to the menu beside it. Back is the player's, which
/// steps out through [TvPlayerMenuController.back].
class TvPlayerMenuPanel extends StatefulWidget {
  const TvPlayerMenuPanel({
    super.key,
    required this.controller,
    required this.menuLabel,
    required this.onClose,
    required this.onSide,
    this.left,
  });

  /// Where the button that opened it starts, for a menu that stands above it
  /// over the timeline. At the right just above the buttons without one.
  final double? left;

  /// Left (-1) or Right (1) on the root level.
  final ValueChanged<int> onSide;

  final TvPlayerMenuController controller;

  /// Named above every picker's title, as on BK.
  final String menuLabel;
  final VoidCallback onClose;

  @override
  State<TvPlayerMenuPanel> createState() => _TvPlayerMenuPanelState();
}

class _TvPlayerMenuPanelState extends State<TvPlayerMenuPanel> {
  final _nodes = <FocusNode>[];
  final _scroll = ScrollController();
  Object? _shownLevel;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onLevel);
  }

  @override
  void didUpdateWidget(TvPlayerMenuPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onLevel);
      widget.controller.addListener(_onLevel);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onLevel);
    for (final node in _nodes) {
      node.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _onLevel() {
    if (mounted) setState(() {});
  }

  FocusNode _node(int index) {
    while (_nodes.length <= index) {
      _nodes.add(FocusNode(debugLabel: 'tv_player_menu_row_${_nodes.length}'));
    }
    return _nodes[index];
  }

  /// Lands focus once per level: on the row Back came from, the current
  /// choice in a picker, or the first row that can be chosen.
  void _claimFocus(Object level, int fallback, int count) {
    if (identical(level, _shownLevel) || count == 0) return;
    _shownLevel = level;
    final wanted = widget.controller.focusRow;
    final row = (wanted >= 0 && wanted < count ? wanted : fallback).clamp(
      0,
      count - 1,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(widget.controller.top, level)) return;
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _node(row).requestFocus();
    });
  }

  KeyEventResult _onRowKey(int index, int count, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp) {
      for (var i = index - 1; i >= 0; i--) {
        if (_node(i).canRequestFocus) {
          _node(i).requestFocus();
          break;
        }
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      for (var i = index + 1; i < count; i++) {
        if (_node(i).canRequestFocus) {
          _node(i).requestFocus();
          break;
        }
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      // A held key stops at the next menu rather than running through them.
      if (event is KeyDownEvent && widget.controller.isAtRoot) {
        widget.onSide(key == LogicalKeyboardKey.arrowLeft ? -1 : 1);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.controller.top;
    if (level == null) return const SizedBox.shrink();
    final Widget body;
    final double width;
    if (level is TvMenuPicker) {
      width = TvPlayerChrome.pickerWidth;
      body = _buildPicker(level);
    } else {
      width = TvPlayerChrome.menuWidth;
      body = _buildPage((level as TvMenuPageBuilder)(), level);
    }
    final left = widget.left;
    const side = TvControlsMetrics.side;
    return Padding(
      padding: left == null
          ? const EdgeInsets.only(
              top: TvPlayerChrome.menuTopInset,
              right: TvPlayerChrome.sideInset,
              bottom: TvPlayerChrome.menuBottomInset,
            )
          : EdgeInsets.only(
              top: TvPlayerChrome.menuTopInset,
              left: left.clamp(
                side,
                MediaQuery.sizeOf(context).width - side - width,
              ),
              bottom: TvControlsMetrics.menuBottom,
            ),
      child: Align(
        alignment: left == null ? Alignment.bottomRight : Alignment.bottomLeft,
        child: FocusTraversalGroup(
          child: Container(
            width: width,
            constraints: left == null
                ? null
                : const BoxConstraints(
                    maxHeight: TvControlsMetrics.menuMaxHeight,
                  ),
            decoration: TvPlayerChrome.panel(
              color: level is TvMenuPicker ? TvPlayerChrome.card : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: body,
          ),
        ),
      ),
    );
  }

  Widget _buildPage(List<TvMenuSection> sections, Object level) {
    final items = [for (final s in sections) ...s.items];
    _claimFocus(level, items.indexWhere((i) => i.enabled), items.length);
    final children = <Widget>[];
    var row = 0;
    for (final (sectionIndex, section) in sections.indexed) {
      if (sectionIndex > 0) {
        children.add(const SizedBox(height: TvPlayerChrome.sectionGap));
      }
      if (section.header != null) children.add(TvMenuEyebrow(section.header!));
      for (final item in section.items) {
        final index = row++;
        children.add(
          TvMenuRow(
            focusNode: _node(index),
            label: item.label,
            value: item.value,
            icon: item.icon,
            swatch: item.swatch,
            chevron: item.chevron,
            checked: item.checked,
            enabled: item.enabled,
            onKey: (event) => _onRowKey(index, items.length, event),
            onSelect: () => _select(item, index),
          ),
        );
      }
    }
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  void _select(TvMenuItem item, int row) {
    widget.controller._selectingRow = row;
    try {
      // Synchronous so a level the row opens records the row; anything slow
      // after that runs on its own.
      final result = item.onSelect();
      if (result is Future<void>) unawaited(result);
    } finally {
      widget.controller._selectingRow = -1;
    }
  }

  Widget _buildPicker(TvMenuPicker picker) {
    final selected = picker.selected ?? -1;
    _claimFocus(
      picker,
      selected >= 0 ? selected : 0,
      picker.options.length,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(29, 24, 29, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.menuLabel.toUpperCase(),
                style: TvPlayerType.eyebrow,
              ),
              const SizedBox(height: 5),
              Text(picker.title, style: TvPlayerType.dialogTitle),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(17, 0, 17, 17),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, option) in picker.options.indexed)
                  TvMenuRow(
                    focusNode: _node(i),
                    label: option.label,
                    detail: option.detail,
                    value: option.trailing,
                    swatch: option.swatch,
                    chevron: false,
                    checked: i == selected,
                    onKey: (event) =>
                        _onRowKey(i, picker.options.length, event),
                    onSelect: () async {
                      await picker.onChosen(i);
                      if (!mounted) return;
                      if (picker.closesMenu) {
                        widget.onClose();
                      } else if (identical(widget.controller.top, picker)) {
                        widget.controller.back();
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class TvMenuEyebrow extends StatelessWidget {
  const TvMenuEyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      TvPlayerChrome.rowPadding,
      0,
      TvPlayerChrome.rowPadding,
      10,
    ),
    child: Text(
      text.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TvPlayerType.eyebrow,
    ),
  );
}

/// BK's menu row: Paper with Ink text and the accent outline when focused,
/// the theme's selected fill for the current choice, clear otherwise.
class TvMenuRow extends StatefulWidget {
  const TvMenuRow({
    super.key,
    required this.focusNode,
    required this.label,
    required this.onSelect,
    this.onKey,
    this.onLongPress,
    this.value,
    this.detail,
    this.icon,
    this.iconBuilder,
    this.iconColor,
    this.swatch,
    this.chevron = false,
    this.checked = false,
    this.enabled = true,
    this.autofocus = false,
    this.onStep,
  });

  final FocusNode focusNode;
  final String label;
  final String? value;

  /// Puts a minus and a plus the mouse can press around the [value] in a window
  /// on Windows, for -1 and 1.
  final ValueChanged<int>? onStep;
  final String? detail;
  final IconData? icon;

  /// Draws the glyph where there is no [icon].
  final Widget Function(double size, Color color)? iconBuilder;

  /// The icon's colour at rest, for an action that is switched on.
  final Color? iconColor;
  final Color? swatch;
  final bool chevron;

  /// The current choice, marked by its fill.
  final bool checked;
  final bool enabled;
  final bool autofocus;

  /// Keys other than OK; without it they move focus as usual.
  final KeyEventResult Function(KeyEvent event)? onKey;
  final VoidCallback onSelect;
  final VoidCallback? onLongPress;

  @override
  State<TvMenuRow> createState() => _TvMenuRowState();
}

class _TvMenuRowState extends State<TvMenuRow> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(TvMenuRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocus);
      widget.focusNode.addListener(_onFocus);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    if (!mounted) return;
    setState(() {});
    if (widget.focusNode.hasFocus) {
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: const Duration(milliseconds: 120),
      );
    }
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent && widget.enabled) widget.onSelect();
      return event is KeyUpEvent
          ? KeyEventResult.ignored
          : KeyEventResult.handled;
    }
    return widget.onKey?.call(event) ?? KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => PcPointed.wrap(
    widget.focusNode.hasFocus,
    _build,
    enabled: widget.enabled,
  );

  Widget _step(IconData icon, String label, int direction, bool rowLit) =>
      PcPointed.wrap(
        false,
        (lit) => Semantics(
          button: true,
          label: label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onStep!(direction),
            child: Container(
              width: 34,
              height: 34,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (rowLit ? TvPlayerChrome.ink : TvPlayerChrome.paper)
                    .withValues(alpha: lit ? 0.24 : 0.1),
              ),
              child: Icon(
                icon,
                size: 22,
                color: rowLit ? TvPlayerChrome.ink : TvPlayerChrome.paper,
              ),
            ),
          ),
        ),
      );

  Widget _build(bool focused) {
    final current = widget.checked && !focused;
    final content = focused
        ? TvPlayerChrome.ink
        : current
        ? AppColorScheme.selectedContent
        : TvPlayerChrome.paper;
    final detail = focused
        ? TvPlayerChrome.inkMuted
        : current
        ? AppColorScheme.selectedContent.withValues(alpha: 0.72)
        : TvPlayerChrome.graphite;
    final background = focused
        ? TvPlayerChrome.paper
        : current
        ? AppColorScheme.selectedFill
        : Colors.transparent;
    final labelBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TvPlayerType.row.copyWith(color: content),
        ),
        if (widget.detail != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              widget.detail!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TvPlayerType.rowDetail.copyWith(color: detail),
            ),
          ),
      ],
    );
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      canRequestFocus: widget.enabled,
      onKeyEvent: _handleKey,
      child: GestureDetector(
        onTap: widget.enabled ? widget.onSelect : null,
        onLongPress: widget.enabled ? widget.onLongPress : null,
        child: Opacity(
          opacity: widget.enabled ? 1 : 0.35,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: TvPlayerChrome.rowHeight,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: TvPlayerChrome.rowPadding,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(TvPlayerChrome.rowCorner),
            ),
            // Drawn over the row: a border takes room and would move the rows.
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(TvPlayerChrome.rowCorner),
              border: focused
                  ? Border.all(
                      color: AppColorScheme.accent,
                      width: TvPlayerChrome.focusBorder,
                    )
                  : null,
            ),
            child: Row(
              children: [
                if (widget.icon != null) ...[
                  Icon(
                    widget.icon,
                    size: 23,
                    color: focused ? content : widget.iconColor ?? content,
                  ),
                  const SizedBox(width: 11),
                ] else if (widget.iconBuilder != null) ...[
                  widget.iconBuilder!(
                    23,
                    focused ? content : widget.iconColor ?? content,
                  ),
                  const SizedBox(width: 11),
                ],
                if (widget.swatch != null && widget.value == null) ...[
                  TvMenuSwatch(widget.swatch!),
                  const SizedBox(width: 10),
                ],
                // A row with a value lets the value give way, as on BK.
                if (widget.value != null && widget.detail == null)
                  labelBlock
                else
                  Expanded(child: labelBlock),
                if (widget.value != null) ...[
                  const SizedBox(width: 14),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (widget.swatch != null) ...[
                          TvMenuSwatch(widget.swatch!),
                          const SizedBox(width: 7),
                        ],
                        if (widget.onStep != null && PlatformDetection.isPc)
                          _step(Icons.remove_rounded, 'Less', -1, focused),
                        Flexible(
                          child: Text(
                            widget.value!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TvPlayerType.rowDetail.copyWith(
                              color: detail,
                            ),
                          ),
                        ),
                        if (widget.onStep != null && PlatformDetection.isPc)
                          _step(Icons.add_rounded, 'More', 1, focused),
                      ],
                    ),
                  ),
                ],
                if (widget.chevron)
                  Padding(
                    padding: const EdgeInsets.only(left: 5),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 22,
                      color: focused
                          ? TvPlayerChrome.ink.withValues(alpha: 0.45)
                          : TvPlayerChrome.faint,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TvMenuSwatch extends StatelessWidget {
  const TvMenuSwatch(this.color, {super.key});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 14,
    height: 14,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white.withValues(alpha: 0.45), width: 0.6),
    ),
  );
}

/// The player's panel as a pop-up, for the menus opened off the browse and
/// detail screens.
class TvMenuDialog extends StatelessWidget {
  const TvMenuDialog({
    super.key,
    required this.eyebrow,
    required this.children,
  });

  final String eyebrow;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.all(TvPlayerChrome.menuTopInset),
    child: TvMenuPanelBox(eyebrow: eyebrow, children: children),
  );
}

/// Stands where a menu's rows will be while they load.
class TvMenuBusy extends StatelessWidget {
  const TvMenuBusy({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(TvPlayerChrome.rowPadding),
    child: Center(
      child: EmbxSpinner(
        strokeWidth: 2,
      ),
    ),
  );
}

/// A line of plain text among a menu's rows.
class TvMenuNote extends StatelessWidget {
  const TvMenuNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(TvPlayerChrome.rowPadding),
    child: Text(
      text,
      style: TvPlayerType.rowDetail.copyWith(color: TvPlayerChrome.graphite),
    ),
  );
}

class TvMenuPanelBox extends StatelessWidget {
  const TvMenuPanelBox({
    super.key,
    required this.eyebrow,
    required this.children,
  });

  final String eyebrow;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: TvPlayerChrome.menuWidth,
    decoration: TvPlayerChrome.panel(),
    clipBehavior: Clip.antiAlias,
    child: Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [if (eyebrow.isNotEmpty) TvMenuEyebrow(eyebrow), ...children],
        ),
      ),
    ),
  );
}
