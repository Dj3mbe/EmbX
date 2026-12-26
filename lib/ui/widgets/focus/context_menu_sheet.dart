import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../../data/models/aggregated_item.dart';
import '../../../data/services/item_membership_service.dart';
import '../../../util/focus/input_mode_tracker.dart';
import '../../../util/platform_detection.dart';
import '../../screens/playback/tv/tv_player_menu.dart';
import '../overlay_sheet.dart';
import 'context_action.dart';
import 'menu_action_row.dart';

Future<void> showContextMenu(
  BuildContext context,
  AggregatedItem item, {
  VoidCallback? onChanged,
  bool isContinueWatchingOrNextUp = false,
  bool withDetails = false,
}) {
  final service = ItemMembershipService.instance;
  final playlists = service.getCachedPlaylistsContaining(item);
  final hasActions = contextActionsFor(
    context,
    item,
    onChanged: onChanged,
    isContinueWatchingOrNextUp: isContinueWatchingOrNextUp,
    withDetails: withDetails,
    playlistMemberships: playlists,
  ).isNotEmpty;
  if (!hasActions) return Future<void>.value();

  final anchor = PlatformDetection.useDesktopUi
      ? InputModeTracker.lastPointerDownPosition
      : null;
  return OverlaySheetController.show<void>(
    context,
    anchor: anchor,
    builder: (sheetContext) => _ContextMenu(
      parentContext: context,
      item: item,
      onChanged: onChanged,
      isContinueWatchingOrNextUp: isContinueWatchingOrNextUp,
      withDetails: withDetails,
      initialPlaylists: playlists,
    ),
  );
}

class _ContextMenu extends StatefulWidget {
  final BuildContext parentContext;
  final AggregatedItem item;
  final VoidCallback? onChanged;
  final bool isContinueWatchingOrNextUp;
  final bool withDetails;
  final List<ItemPlaylistMembership> initialPlaylists;

  const _ContextMenu({
    required this.parentContext,
    required this.item,
    this.onChanged,
    this.isContinueWatchingOrNextUp = false,
    this.withDetails = false,
    required this.initialPlaylists,
  });

  @override
  State<_ContextMenu> createState() => _ContextMenuState();
}

class _ContextMenuState extends State<_ContextMenu> {
  late AggregatedItem _item;
  late List<ItemPlaylistMembership> _playlists;
  List<ItemContextAction> _actions = const [];

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _playlists = widget.initialPlaylists;
    // Only these types get the remove actions, so nothing else starts a scan.
    if (isContextMediaType(_item.type)) _pollMemberships();
  }

  @override
  void dispose() {
    super.dispose();
  }

  void _pollMemberships() {
    final service = ItemMembershipService.instance;
    unawaited(
      service.getPlaylistsContaining(_item).then((newPl) {
        if (!mounted) return;
        if (!listEquals(newPl, _playlists)) {
          setState(() => _playlists = newPl);
        }
      }).catchError((_) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Actions are built on the opener's context so their dialogs outlive this
    // sheet. Once the opener is gone, keep the last rows instead of going blank.
    if (widget.parentContext.mounted) {
      _actions = contextActionsFor(
        widget.parentContext,
        _item,
        onChanged: widget.onChanged,
        isContinueWatchingOrNextUp: widget.isContinueWatchingOrNextUp,
        withDetails: widget.withDetails,
        playlistMemberships: _playlists,
      );
    }
    final actions = _actions;
    if (actions.isEmpty) return const SizedBox.shrink();

    final maxHeight =
        (MediaQuery.sizeOf(context).height - 32).clamp(160.0, double.infinity);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: TvMenuPanelBox(
        eyebrow: _item.name,
        children: [
          for (var i = 0; i < actions.length; i++)
            MenuActionRow(
              key: ValueKey(
                '${actions[i].icon.codePoint}:${actions[i].label}',
              ),
              icon: actions[i].icon,
              label: actions[i].label,
              autofocus: i == 0,
              onPressed: () async {
                await OverlaySheetController.closeAdaptive<void>(context);
                await actions[i].onSelect();
              },
            ),
        ],
      ),
    );
  }
}
