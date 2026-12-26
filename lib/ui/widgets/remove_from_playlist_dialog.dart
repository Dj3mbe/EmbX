import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';

import '../../data/models/aggregated_item.dart';
import '../../data/services/item_membership_service.dart';
import '../../data/services/media_server_client_factory.dart';
import '../../l10n/app_localizations.dart';
import '../screens/playback/tv/tv_player_menu.dart';
import 'focus/menu_action_row.dart';
import 'overlay_sheet.dart';

class RemoveFromPlaylistDialog extends StatefulWidget {
  final AggregatedItem item;
  final List<ItemPlaylistMembership>? playlists;
  final String? serverId;

  const RemoveFromPlaylistDialog({
    super.key,
    required this.item,
    this.playlists,
    this.serverId,
  });

  static Future<bool?> show(
    BuildContext context, {
    required AggregatedItem item,
    List<ItemPlaylistMembership>? playlists,
    String? serverId,
  }) {
    return showFocusRestoringDialog<bool>(
      context: context,
      builder: (_) => RemoveFromPlaylistDialog(
        item: item,
        playlists: playlists,
        serverId: serverId,
      ),
    );
  }

  @override
  State<RemoveFromPlaylistDialog> createState() =>
      _RemoveFromPlaylistDialogState();
}

class _RemoveFromPlaylistDialogState extends State<RemoveFromPlaylistDialog> {
  late final MediaServerClient _client;
  List<ItemPlaylistMembership>? _playlists;
  bool _isRemoving = false;

  @override
  void initState() {
    super.initState();
    final factory = GetIt.instance.isRegistered<MediaServerClientFactory>()
        ? GetIt.instance<MediaServerClientFactory>()
        : null;
    _client = factory != null
        ? factory.clientForServerOrActive(widget.serverId)
        : GetIt.instance<MediaServerClient>();

    if (widget.playlists != null) {
      _playlists = List.of(widget.playlists!);
    } else {
      _loadPlaylists();
    }
  }

  Future<void> _loadPlaylists() async {
    try {
      final memberships = await ItemMembershipService.instance
          .getPlaylistsContaining(widget.item);
      if (mounted) {
        setState(() {
          _playlists = memberships;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _playlists = const []);
    }
  }

  Future<void> _removeFromPlaylist(ItemPlaylistMembership pl) async {
    if (_isRemoving) return;
    final l10n = AppLocalizations.of(context);

    final confirmed = await showFocusRestoringDialog<bool>(
      context: context,
      builder: (ctx) => TvMenuDialog(
        eyebrow: l10n.removeFromPlaylist,
        children: [
          TvMenuNote(
            l10n.removeFromPlaylistConfirm(widget.item.name, pl.playlistName),
          ),
          MenuActionRow(
            icon: Icons.close,
            label: l10n.cancel,
            autofocus: true,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          MenuActionRow(
            icon: Icons.delete_outline,
            label: l10n.remove,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isRemoving = true);
    try {
      await _client.itemsApi.removeFromPlaylist(pl.playlistId, [pl.entryId]);
      ItemMembershipService.instance.notifyItemRemovedFromPlaylist(
        widget.serverId ?? '',
        pl.playlistId,
        widget.item.id,
      );
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isRemoving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.removeFromPlaylistFailed),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final playlists = _playlists;
    return TvMenuDialog(
      eyebrow: l10n.removeFromPlaylist,
      children: [
        if (playlists == null || _isRemoving)
          const TvMenuBusy()
        else if (playlists.isEmpty)
          TvMenuNote(l10n.playlistNoneFound)
        else
          for (var i = 0; i < playlists.length; i++)
            MenuActionRow(
              icon: Icons.queue_music,
              label: playlists[i].playlistName,
              autofocus: i == 0,
              onPressed: () => _removeFromPlaylist(playlists[i]),
            ),
        MenuActionRow(
          icon: Icons.close,
          label: l10n.cancel,
          autofocus: playlists?.isEmpty ?? false,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}
