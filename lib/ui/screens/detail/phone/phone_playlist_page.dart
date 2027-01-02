import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../util/artwork_request_size.dart';
import '../../../../util/overview_text.dart';
import '../../../navigation/destinations.dart';
import '../../../widgets/embx_spinner.dart';
import '../item_detail_screen.dart';
import 'phone_detail_parts.dart';
import 'phone_episode_row.dart';

/// A playlist on a phone: its name and buttons over the artwork, then what it
/// holds in the playlist's own order.
class PhonePlaylistPage extends StatefulWidget {
  const PhonePlaylistPage({
    super.key,
    required this.viewModel,
    required this.prefs,
    required this.backdropUrl,
    required this.onSelectedMediaSourceChanged,
    this.initialFocusNode,
    this.autoPlay = false,
  });

  final ItemDetailViewModel viewModel;
  final UserPreferences prefs;
  final ValueListenable<String?> backdropUrl;
  final ValueChanged<String?> onSelectedMediaSourceChanged;
  final FocusNode? initialFocusNode;
  final bool autoPlay;

  @override
  State<PhonePlaylistPage> createState() => _PhonePlaylistPageState();
}

class _PhonePlaylistPageState extends State<PhonePlaylistPage> {
  ItemDetailViewModel get _vm => widget.viewModel;

  final _actions = GlobalKey<DetailActionButtonsState>();
  bool _starting = false;

  static String _entryId(AggregatedItem title) {
    final entry = title.rawData['PlaylistItemId']?.toString() ?? '';
    return entry.isEmpty ? title.id : entry;
  }

  /// Plays on through the titles after [title], which may not all be loaded
  /// yet.
  Future<void> _play(AggregatedItem title, {bool fromStart = false}) async {
    if (_starting) return;
    _starting = true;
    try {
      await _vm.fillTracks();
      if (!mounted) return;
      final queue = _vm.tracks;
      final at = queue.indexWhere((t) => _entryId(t) == _entryId(title));
      if (at < 0) return;
      await playDetailTracks(context, queue, at, fromStart: fromStart);
    } finally {
      _starting = false;
    }
  }

  void _open(AggregatedItem title) => context.push(
    Destinations.itemOrPhoto(
      title.id,
      serverId: title.serverId,
      type: title.type,
      channelId: title.channelId,
    ),
  );

  void _showMenu(int index, AggregatedItem title) {
    final l10n = AppLocalizations.of(context);
    final managed =
        _vm.canManagePlaylistTracks &&
        !widget.prefs.get(UserPreferences.kidsModeEnabled);
    unawaited(
      showPhoneMenu(
        context,
        title: title.name,
        entries: [
          PhoneMenuEntry(
            label: l10n.play,
            icon: Icons.play_arrow_rounded,
            onTap: () => unawaited(_play(title)),
          ),
          if ((title.playbackPositionTicks ?? 0) > 0)
            PhoneMenuEntry(
              label: l10n.restart,
              icon: Icons.replay_rounded,
              onTap: () => unawaited(_play(title, fromStart: true)),
            ),
          PhoneMenuEntry(
            label: l10n.goToDetailsScreen,
            icon: Icons.info_outline_rounded,
            onTap: () => _open(title),
          ),
          if (managed) ...[
            if (index > 0)
              PhoneMenuEntry(
                label: l10n.moveUp,
                icon: Icons.keyboard_arrow_up_rounded,
                onTap: () =>
                    unawaited(_vm.reorderPlaylistTrack(index, index - 1)),
              ),
            if (index < _vm.tracks.length - 1)
              PhoneMenuEntry(
                label: l10n.moveDown,
                icon: Icons.keyboard_arrow_down_rounded,
                onTap: () =>
                    unawaited(_vm.reorderPlaylistTrack(index, index + 1)),
              ),
            PhoneMenuEntry(
              label: l10n.removeFromPlaylist,
              icon: Icons.playlist_remove_rounded,
              onTap: () => unawaited(_vm.removeTrackFromPlaylist(title)),
            ),
          ],
        ],
      ),
    );
  }

  /// The playlist's own picture, or the first title's.
  String? _artUrl(AggregatedItem playlist) {
    for (final item in [playlist, ..._vm.tracks.take(1)]) {
      final own = item.backdropImageTags.firstOrNull;
      final parent = item.parentBackdropItemId;
      final inherited = item.parentBackdropImageTags.firstOrNull;
      if (own != null) {
        return _vm.imageApi.getBackdropImageUrl(
          item.id,
          maxWidth: 1280,
          tag: own,
        );
      }
      if (parent != null && inherited != null) {
        return _vm.imageApi.getBackdropImageUrl(
          parent,
          maxWidth: 1280,
          tag: inherited,
        );
      }
    }
    return null;
  }

  /// An episode's still, or a film's backdrop.
  String? _stillUrl(AggregatedItem title) {
    final width = artworkRequestWidth(
      PhoneEpisodeRow.stillWidth,
      MediaQuery.devicePixelRatioOf(context),
      ArtworkShape.landscape,
    );
    final backdrop = title.backdropImageTags.firstOrNull;
    if (title.type != 'Episode' && backdrop != null) {
      return _vm.imageApi.getBackdropImageUrl(
        title.id,
        maxWidth: width,
        tag: backdrop,
      );
    }
    final tag = title.primaryImageTag;
    return tag == null
        ? null
        : _vm.imageApi.getPrimaryImageUrl(title.id, maxWidth: width, tag: tag);
  }

  static String _rowTitle(AggregatedItem title) {
    final show = title.type == 'Episode' ? title.seriesName ?? '' : '';
    if (show.isEmpty) return title.name;
    final season = title.parentIndexNumber;
    final episode = title.indexNumber;
    return [
      show,
      if (season != null && episode != null) 'S$season E$episode',
      title.name,
    ].join(' · ');
  }

  bool _onScroll(ScrollNotification scroll) {
    if (scroll.metrics.axis == Axis.vertical &&
        scroll.metrics.extentAfter < 800) {
      unawaited(_vm.loadMoreTracks());
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final playlist = _vm.item;
    if (playlist == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final overview = playlist.overview?.trim() ?? '';
    final titles = _vm.tracks;
    final side = PhoneDetail.sideOf(context);
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          playlist.name,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: PhoneTitle.titleStyle,
        ),
        if (_vm.tracksTotal > 0) ...[
          const SizedBox(height: 10),
          PhoneFacts(facts: [l10n.shufflePickTitleCount(_vm.tracksTotal)]),
        ],
        if (overview.isNotEmpty) ...[
          const SizedBox(height: 10),
          PhoneSynopsis(text: overview, maxLines: 3),
        ],
        const SizedBox(height: 16),
        DetailActionButtons(
          key: _actions,
          viewModel: _vm,
          itemId: playlist.id,
          onSelectedMediaSourceChanged: widget.onSelectedMediaSourceChanged,
          tvPlayFocusNode: widget.initialFocusNode,
          autoPlay: widget.autoPlay,
          modernStyle: true,
          embxRow: true,
          phoneRow: true,
          fullWidthPrimary: true,
          loadPlaylistQueue: () async {
            await _vm.fillTracks();
            return _vm.tracks;
          },
        ),
        const SizedBox(height: 26),
      ],
    );
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: ValueListenableBuilder<String?>(
        valueListenable: widget.backdropUrl,
        builder: (context, shared, _) => PhoneDetailPage(
          prefs: widget.prefs,
          artUrl: _artUrl(playlist) ?? shared,
          titleAt: 0.24,
          titleHeight: 46,
          header: header,
          slivers: [
            if (titles.isEmpty)
              SliverToBoxAdapter(child: _placeholder(l10n, side))
            else
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: side - 6),
                sliver: SliverList.builder(
                  itemCount: titles.length,
                  itemBuilder: (context, index) {
                    final title = titles[index];
                    return PhoneEpisodeRow(
                      key: ValueKey(_entryId(title)),
                      episode: title,
                      title: _rowTitle(title),
                      imageUrl: _stillUrl(title),
                      isCurrent: false,
                      blurImage: hidesUnwatchedEpisodeImage(
                        title,
                        widget.prefs,
                      ),
                      onTap: () => _open(title),
                      onPlay: () => unawaited(_play(title)),
                      onLongPress: () => _showMenu(index, title),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// What stands in for the rows: the wait, a failed read with a way to try
  /// again, or a playlist that really is empty.
  Widget _placeholder(AppLocalizations l10n, double side) {
    if (!_vm.tracksLoaded) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: EmbxSpinner()),
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Text(
            _vm.tracksFailed
                ? "This playlist couldn't be loaded."
                : 'This playlist is empty.',
            style: TextStyle(color: PhoneDetail.soft, fontSize: 15),
          ),
          if (_vm.tracksFailed)
            PhonePill(
              label: l10n.retry,
              icon: Icons.refresh_rounded,
              onTap: () => unawaited(_vm.retryTracks()),
            ),
        ],
      ),
    );
  }
}
