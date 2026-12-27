import 'dart:async';
import 'dart:math' as math;

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../tv/tv_player_chrome.dart';
import '../tv/tv_player_menu.dart';
import 'phone_player_controls.dart';

/// The TV's player menus on a phone: a panel at the side of the picture, or
/// under it when the phone is upright. It shows the same pages from the same
/// [TvPlayerMenuController], with rows tall enough to tap.
class PhonePlayerMenu extends StatefulWidget {
  const PhonePlayerMenu({
    super.key,
    required this.controller,
    required this.title,
    required this.onClose,
    this.actions = const [],
  });

  final TvPlayerMenuController controller;

  /// The open menu's name, over its first page.
  final String title;

  /// Beside [title] on the first page.
  final List<Widget> actions;
  final VoidCallback onClose;

  static const _margin = 12.0;

  static double widthOf(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return PhonePlayer.isUpright(context)
        ? math.min(width - _margin * 2, 520.0)
        : math.min(math.max(width * 0.42, 320.0), 400.0);
  }

  @override
  State<PhonePlayerMenu> createState() => _PhonePlayerMenuState();
}

/// A row of the list, or the heading over a group of them.
typedef _Entry = ({
  String? heading,
  TvMenuItem? item,
  String? detail,
  double height,
});

class _PhonePlayerMenuState extends State<PhonePlayerMenu> {
  static const _margin = PhonePlayerMenu._margin;
  static const _headerHeight = 62.0;
  static const _listPadding = EdgeInsets.fromLTRB(10, 0, 10, 12);

  Object? _level;
  ScrollController? _scroll;

  /// Where each level was left, for coming back to it.
  final _offsets = <Object, double>{};

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onLevel);
  }

  @override
  void didUpdateWidget(PhonePlayerMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onLevel);
      widget.controller.addListener(_onLevel);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onLevel);
    _scroll?.dispose();
    super.dispose();
  }

  void _onLevel() {
    final scroll = _scroll;
    if (_level != null && scroll != null && scroll.hasClients) {
      _offsets[_level!] = scroll.offset;
    }
    if (mounted) setState(() {});
  }

  /// A new level opens where it was left, or with its current choice in view.
  ScrollController _scrollFor(Object level, double current) {
    final scroll = _scroll;
    if (scroll != null && identical(level, _level)) return scroll;
    if (scroll != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => scroll.dispose());
    }
    _level = level;
    return _scroll = ScrollController(
      initialScrollOffset: _offsets[level] ?? current,
    );
  }

  TvMenuItem _optionItem(TvMenuPicker picker, int index) {
    final option = picker.options[index];
    return TvMenuItem(
      label: option.label,
      value: option.trailing,
      swatch: option.swatch,
      chevron: false,
      checked: index == picker.selected,
      onSelect: () async {
        await picker.onChosen(index);
        if (!mounted) return;
        if (picker.closesMenu) {
          widget.onClose();
        } else if (identical(widget.controller.top, picker)) {
          widget.controller.back();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.controller.top;
    if (level == null) return const SizedBox.shrink();
    final scaler = MediaQuery.textScalerOf(context);
    final rowHeight = math.max(48.0, scaler.scale(16) * 1.35 + 22);
    final detailHeight = scaler.scale(13) * 1.35 + 4;
    final headingHeight = scaler.scale(12) * 1.4 + 20;

    final entries = <_Entry>[];
    var title = widget.title;
    void addItem(TvMenuItem item, [String? detail]) => entries.add((
      heading: null,
      item: item,
      detail: detail,
      height: rowHeight + (detail == null ? 0 : detailHeight),
    ));
    if (level is TvMenuPicker) {
      title = level.title;
      for (var i = 0; i < level.options.length; i++) {
        addItem(_optionItem(level, i), level.options[i].detail);
      }
    } else {
      final sections = (level as TvMenuPageBuilder)();
      for (final (i, section) in sections.indexed) {
        final heading = section.header;
        if (heading != null) {
          // A page opened from a row is named by its own first heading.
          if (i == 0 && !widget.controller.isAtRoot) {
            title = heading;
          } else {
            entries.add((
              heading: heading,
              item: null,
              detail: null,
              height: headingHeight,
            ));
          }
        }
        section.items.forEach(addItem);
      }
    }

    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final upright = PhonePlayer.isUpright(context);
    final width = PhonePlayerMenu.widthOf(context);
    // Upright, the picture above it stays in view.
    final room = upright
        ? math.max(
            300.0,
            (size.height - size.width * 9 / 16) / 2 - padding.bottom - _margin,
          )
        : size.height - padding.vertical - _margin * 2;
    final content =
        entries.fold(0.0, (sum, e) => sum + e.height) + _listPadding.vertical;
    final listHeight = math.min(content, room - _headerHeight);

    final checked = entries.indexWhere((e) => e.item?.checked ?? false);
    final before = checked < 0
        ? 0.0
        : entries.take(checked).fold(0.0, (sum, e) => sum + e.height);
    final scroll = _scrollFor(
      level,
      (before - (listHeight - rowHeight) / 2).clamp(
        0.0,
        math.max(0.0, content - listHeight),
      ),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onClose,
          ),
        ),
        Positioned(
          right: upright ? null : math.max(padding.right, 16.0),
          left: upright ? (size.width - width) / 2 : null,
          bottom: padding.bottom + _margin,
          width: width,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: DecoratedBox(
              decoration: TvPlayerChrome.panel(),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: _headerHeight,
                      child: _header(title),
                    ),
                    SizedBox(
                      height: listHeight,
                      child: Scrollbar(
                        controller: scroll,
                        child: ListView.builder(
                          key: ObjectKey(level),
                          controller: scroll,
                          padding: _listPadding,
                          itemCount: entries.length,
                          itemExtentBuilder: (i, _) =>
                              i < entries.length ? entries[i].height : null,
                          itemBuilder: (_, i) => _entry(entries[i]),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _header(String title) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Row(
      children: [
        if (!widget.controller.isAtRoot)
          IconButton(
            icon: const Icon(Icons.arrow_back, size: 22),
            color: TvPlayerChrome.paper,
            tooltip: AppLocalizations.of(context).back,
            onPressed: widget.controller.back,
          )
        else
          const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TvPlayerType.dialogTitle.copyWith(fontSize: 20),
          ),
        ),
        if (widget.controller.isAtRoot)
          for (final action in widget.actions) ...[
            const SizedBox(width: 8),
            action,
          ],
      ],
    ),
  );

  Widget _entry(_Entry entry) {
    final heading = entry.heading;
    if (heading != null) {
      return Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: Text(
            heading.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TvPlayerType.eyebrow.copyWith(fontSize: 12, height: 1.4),
          ),
        ),
      );
    }
    return _PhoneMenuRow(item: entry.item!, detail: entry.detail);
  }
}

class _PhoneMenuRow extends StatelessWidget {
  const _PhoneMenuRow({required this.item, this.detail});

  final TvMenuItem item;
  final String? detail;

  void _select() {
    final result = item.onSelect();
    if (result is Future<void>) unawaited(result);
  }

  @override
  Widget build(BuildContext context) {
    final content = item.checked
        ? AppColorScheme.selectedContent
        : TvPlayerChrome.paper;
    final soft = content.withValues(alpha: 0.64);
    final value = item.value;
    final swatch = item.swatch;
    final label = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TvPlayerType.row.copyWith(
            fontSize: 16,
            height: 1.35,
            color: content,
          ),
        ),
        if (detail != null)
          Text(
            detail!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TvPlayerType.rowDetail.copyWith(
              fontSize: 13,
              height: 1.35,
              color: soft,
            ),
          ),
      ],
    );
    return Semantics(
      button: true,
      selected: item.checked,
      enabled: item.enabled,
      child: Opacity(
        opacity: item.enabled ? 1 : 0.38,
        child: Material(
          color: item.checked ? AppColorScheme.selectedFill : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: item.enabled ? _select : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  if (item.icon != null) ...[
                    Icon(item.icon, size: 21, color: content),
                    const SizedBox(width: 12),
                  ],
                  if (swatch != null && value == null) ...[
                    TvMenuSwatch(swatch),
                    const SizedBox(width: 12),
                  ],
                  Expanded(child: label),
                  if (value != null) ...[
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: PhonePlayerMenu.widthOf(context) / 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (swatch != null) ...[
                            TvMenuSwatch(swatch),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TvPlayerType.rowDetail.copyWith(
                                fontSize: 14.5,
                                color: soft,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (item.checked)
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: Icon(Icons.check_rounded, size: 21, color: content),
                    )
                  else if (item.chevron)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: 21,
                        color: TvPlayerChrome.faint,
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
