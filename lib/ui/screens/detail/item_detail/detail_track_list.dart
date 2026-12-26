part of '../item_detail_screen.dart';

class _AlbumHeader extends StatelessWidget {
  final AggregatedItem item;
  final ImageApi imageApi;
  final VoidCallback? onRenameRequested;

  const _AlbumHeader({
    required this.item,
    required this.imageApi,
    this.onRenameRequested,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = _isCompact(context);
    final safeTop = MediaQuery.of(context).padding.top;
    final desktopScale = _desktopUiScale();
    final albumSize = isMobile ? 150.0 : 200.0 * desktopScale;

    final albumArt = ClipRRect(
      borderRadius: AppRadius.circular(8),
      child: item.primaryImageTag != null
          ? OfflineAwareImage(
              imageUrl: imageApi.getPrimaryImageUrl(
                item.id,
                maxHeight: 400,
                tag: item.primaryImageTag,
              ),
              width: albumSize,
              height: albumSize,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => _albumPlaceholder(albumSize),
            )
          : _albumPlaceholder(albumSize),
    );

    final info = Column(
      crossAxisAlignment: isMobile
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        if (!isMobile) const SizedBox(height: 16),
        GestureDetector(
          onTap: onRenameRequested,
          child: Text(
            item.name,
            style:
                (isMobile
                        ? theme.textTheme.headlineSmall
                        : theme.textTheme.headlineLarge)
                    ?.copyWith(
                      color: onRenameRequested != null
                          ? AppColorScheme.accent
                          : Colors.white,
                      fontWeight: FontWeight.bold,
                      shadows: _textShadows,
                    ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: isMobile ? TextAlign.center : TextAlign.start,
          ),
        ),
        const SizedBox(height: 8),
        _AlbumMeta(item: item),
      ],
    );

    return Padding(
      padding: EdgeInsets.only(top: safeTop + (isMobile ? 60 : 80)),
      child: isMobile
          ? Column(children: [albumArt, const SizedBox(height: 16), info])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                albumArt,
                const SizedBox(width: 32),
                Expanded(child: info),
              ],
            ),
    );
  }

  Widget _albumPlaceholder(double size) {
    return Container(
      width: size,
      height: size,
      color: Colors.white.withValues(alpha: 0.1),
      child: const AdaptiveIcon(Icons.album, color: Colors.white24, size: 64),
    );
  }
}

class _AlbumMeta extends StatelessWidget {
  final AggregatedItem item;

  const _AlbumMeta({required this.item});

  @override
  Widget build(BuildContext context) {
    final parts = <String>[];
    if (item.productionYear != null) parts.add(item.productionYear.toString());
    final count = item.childCount ?? item.recursiveItemCount;
    if (count != null) {
      parts.add(AppLocalizations.of(context).trackCount(count));
    }
    if (item.genres.isNotEmpty) parts.add(item.genres.join(', '));
    if (parts.isEmpty) return const SizedBox.shrink();
    return Text(
      parts.join(' \u2022 '),
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Colors.white.withValues(alpha: 0.7),
        shadows: _textShadows,
      ),
    );
  }
}

class _AlbumActions extends StatelessWidget {
  final AggregatedItem item;
  final List<AggregatedItem> tracks;
  final FocusNode? playFocusNode;
  final bool autofocusPlay;
  final VoidCallback? onPlayDown;
  final bool showAddToPlaylist;
  final VoidCallback? onDownloadAll;
  final VoidCallback? onDeletePlaylist;

  const _AlbumActions({
    required this.item,
    required this.tracks,
    this.playFocusNode,
    this.autofocusPlay = false,
    this.onPlayDown,
    this.showAddToPlaylist = true,
    this.onDownloadAll,
    this.onDeletePlaylist,
  });

  void _playAndOpen(
    BuildContext context,
    PlaybackManager manager,
    List<AggregatedItem> queue,
  ) {
    unawaited(() async {
      try {
        await launchPlayerWhilePreparing(
          context,
          manager: manager,
          destination: Destinations.videoPlayer,
          startPlayback: (launchSession) async {
            await runPlaybackStart(
              launchSession,
              () => manager.playItems(queue),
            );
            return true;
          },
        );
      } catch (_) {
        return;
      }
    }());
  }

  @override
  Widget build(BuildContext context) {
    final manager = GetIt.instance<PlaybackManager>();
    final l10n = AppLocalizations.of(context);
    final hasPlay = tracks.isNotEmpty;
    final rawButtons = <_DetailActionButton>[
      if (hasPlay) ...[
        _DetailActionButton(
          label: l10n.play,
          icon: Icons.play_arrow,
          focusNode: playFocusNode,
          autofocus: autofocusPlay,
          onArrowDown: onPlayDown,
          onPressed: () {
            if (tracks.isEmpty) return;
            _playAndOpen(context, manager, tracks);
          },
        ),
        if (tracks.length > 1)
          _DetailActionButton(
            label: l10n.shuffle,
            icon: Icons.shuffle,
            onArrowDown: onPlayDown,
            onPressed: () {
              if (tracks.isEmpty) return;
              final shuffled = List<AggregatedItem>.from(tracks)..shuffle();
              _playAndOpen(context, manager, shuffled);
            },
          ),
      ],
      if (onDownloadAll != null && hasPlay)
        _DetailActionButton(
          label: l10n.download,
          icon: Icons.download_for_offline,
          onArrowDown: onPlayDown,
          onPressed: onDownloadAll!,
        ),
      if (onDeletePlaylist != null)
        _DetailActionButton(
          label: l10n.delete,
          icon: Icons.delete_outline,
          onArrowDown: onPlayDown,
          onPressed: onDeletePlaylist!,
        ),
      if (showAddToPlaylist)
        _DetailActionButton(
          label: l10n.playlist,
          icon: Icons.playlist_add,
          onArrowDown: onPlayDown,
          onPressed: () => AddToPlaylistDialog.show(
            context,
            itemIds: [item.id],
            serverId: item.serverId,
          ),
        ),
    ];

    if (!hasPlay && rawButtons.isNotEmpty) {
      final first = rawButtons.first;
      rawButtons[0] = _DetailActionButton(
        label: first.label,
        icon: first.icon,
        iconBuilder: first.iconBuilder,
        onPressed: first.onPressed,
        onLongPress: first.onLongPress,
        onFocused: first.onFocused,
        onArrowUp: first.onArrowUp,
        onArrowDown: first.onArrowDown,
        onArrowLeft: first.onArrowLeft,
        onArrowRight: first.onArrowRight,
        isActive: first.isActive,
        activeColor: first.activeColor,
        neonAccentColor: first.neonAccentColor,
        focusNode: playFocusNode,
        autofocus: autofocusPlay,
        suppressAutoScrollToTop: first.suppressAutoScrollToTop,
      );
    }

    final processedButtons = <Widget>[];
    for (var i = 0; i < rawButtons.length; i++) {
      final btn = rawButtons[i];
      processedButtons.add(
        _DetailActionButton(
          label: btn.label,
          icon: btn.icon,
          onPressed: btn.onPressed,
          onLongPress: btn.onLongPress,
          onFocused: btn.onFocused,
          onArrowUp: () {},
          onArrowDown: btn.onArrowDown,
          onArrowLeft: i == 0 ? () {} : btn.onArrowLeft,
          onArrowRight: i == rawButtons.length - 1 ? () {} : btn.onArrowRight,
          isActive: btn.isActive,
          activeColor: btn.activeColor,
          neonAccentColor: btn.neonAccentColor,
          focusNode: btn.focusNode,
          autofocus: btn.autofocus,
          suppressAutoScrollToTop: btn.suppressAutoScrollToTop,
        ),
      );
    }

    return Center(
      child: Wrap(
        spacing: 8,
        runSpacing: 12,
        alignment: WrapAlignment.center,
        children: processedButtons,
      ),
    );
  }
}

class DetailTrackList extends StatelessWidget {
  final List<AggregatedItem> tracks;
  final FocusNode Function(String) getFocusNode;
  final VoidCallback? onFirstTrackUp;
  final ValueChanged<AggregatedItem>? onTrackFocused;
  final ValueChanged<int> onPlayTrack;
  final ValueChanged<int>? onPlayTrackFromStart;
  final bool reorderable;
  final ReorderCallback? onReorder;
  final ValueChanged<AggregatedItem>? onRemoveFromPlaylist;
  final ValueChanged<int>? onMoveUp;
  final ValueChanged<int>? onMoveDown;
  final bool isPlaylist;
  final ImageApi? imageApi;

  /// Builds a sliver whose rows come and go with the scroll, for a list too
  /// long to build whole.
  final bool sliver;

  static const _rowHeight = 56.0;

  const DetailTrackList({
    required this.tracks,
    required this.getFocusNode,
    this.onFirstTrackUp,
    this.onTrackFocused,
    required this.onPlayTrack,
    this.onPlayTrackFromStart,
    this.reorderable = false,
    this.onReorder,
    this.onRemoveFromPlaylist,
    this.onMoveUp,
    this.onMoveDown,
    this.isPlaylist = false,
    this.imageApi,
    this.sliver = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!PlatformDetection.isTV && reorderable && onReorder != null) {
      return ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: tracks.length,
        onReorder: onReorder!,
        itemBuilder: (context, index) {
          final track = tracks[index];
          final playlistItemId = track.rawData['PlaylistItemId']?.toString();
          final keyId = (playlistItemId != null && playlistItemId.isNotEmpty)
              ? '${playlistItemId}_$index'
              : '${track.id}_$index';
          final focusId = (playlistItemId != null && playlistItemId.isNotEmpty)
              ? playlistItemId
              : track.id;
          return TrackTile(
            key: ValueKey('playlist-track-$keyId'),
            track: track,
            focusNode: getFocusNode(focusId),
            onArrowUp: index == 0 ? onFirstTrackUp : null,
            onFocused: onTrackFocused == null
                ? null
                : () => onTrackFocused!(track),
            index: index + 1,
            totalCount: tracks.length,
            currentIndex: index,
            reorderable: true,
            reorderIndex: index,
            onTap: () => onPlayTrack(index),
            onPlayFromStart: onPlayTrackFromStart == null
                ? null
                : () => onPlayTrackFromStart!(index),
            onRemoveFromPlaylist: onRemoveFromPlaylist,
            onMoveUp: onMoveUp,
            onMoveDown: onMoveDown,
            isPlaylist: isPlaylist,
            imageApi: imageApi,
          );
        },
      );
    }

    if (sliver) {
      return SliverFixedExtentList.builder(
        itemExtent: _rowHeight,
        itemCount: tracks.length,
        itemBuilder: (context, index) => Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: _row(index),
          ),
        ),
      );
    }

    return Column(
      children: [for (var index = 0; index < tracks.length; index++) _row(index)],
    );
  }

  Widget _row(int index) {
    final track = tracks[index];
    final playlistItemId = track.rawData['PlaylistItemId']?.toString();
    final keyId = (playlistItemId != null && playlistItemId.isNotEmpty)
        ? '${playlistItemId}_$index'
        : '${track.id}_$index';
    final focusId = (playlistItemId != null && playlistItemId.isNotEmpty)
        ? playlistItemId
        : track.id;

    return TrackTile(
      key: ValueKey('playlist-track-$keyId'),
      track: track,
      focusNode: getFocusNode(focusId),
      onArrowUp: index == 0 ? onFirstTrackUp : null,
      onFocused: onTrackFocused == null
          ? null
          : () => onTrackFocused!(track),
      index: index + 1,
      totalCount: tracks.length,
      currentIndex: index,
      reorderable: reorderable,
      reorderIndex: index,
      onTap: () => onPlayTrack(index),
      onPlayFromStart: onPlayTrackFromStart == null
          ? null
          : () => onPlayTrackFromStart!(index),
      onRemoveFromPlaylist: onRemoveFromPlaylist,
      onMoveUp: onMoveUp,
      onMoveDown: onMoveDown,
      isPlaylist: isPlaylist,
      imageApi: imageApi,
    );
  }
}

class TrackTile extends StatefulWidget {
  final AggregatedItem track;
  final FocusNode? focusNode;
  final VoidCallback? onFocused;
  final VoidCallback? onArrowUp;
  final bool isPlaylist;
  final ImageApi? imageApi;
  final int index;
  final int currentIndex;
  final int totalCount;
  final bool reorderable;
  final int reorderIndex;
  final VoidCallback onTap;
  final VoidCallback? onPlayFromStart;
  final ValueChanged<AggregatedItem>? onRemoveFromPlaylist;
  final ValueChanged<int>? onMoveUp;
  final ValueChanged<int>? onMoveDown;

  const TrackTile({
    super.key,
    required this.track,
    this.focusNode,
    this.onFocused,
    this.onArrowUp,
    this.isPlaylist = false,
    this.imageApi,
    required this.index,
    required this.currentIndex,
    required this.totalCount,
    required this.reorderable,
    required this.reorderIndex,
    required this.onTap,
    this.onPlayFromStart,
    this.onRemoveFromPlaylist,
    this.onMoveUp,
    this.onMoveDown,
  });

  @override
  State<TrackTile> createState() => _TrackTileState();
}

class _TrackTileState extends State<TrackTile> with FocusStateMixin {
  final _selectKeyHandler = LongPressSelectKeyHandler();

  void _keepTrackVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 180),
        alignment: 0.5,
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _selectKeyHandler.dispose();
    super.dispose();
  }

  KeyEventResult _handleTvKeys(KeyEvent event) {
    final key = event.logicalKey;

    if (key.isUpKey && event.isActionable && widget.onArrowUp != null) {
      widget.onArrowUp!.call();
      return KeyEventResult.handled;
    }

    if (widget.reorderable && event.isActionable) {
      if (key.isLeftKey) {
        if (widget.onMoveUp != null && widget.currentIndex > 0) {
          widget.onMoveUp!(widget.currentIndex);
          _keepTrackVisible();
        }
        return KeyEventResult.handled;
      }
      if (key.isRightKey) {
        if (widget.onMoveDown != null &&
            widget.currentIndex < widget.totalCount - 1) {
          widget.onMoveDown!(widget.currentIndex);
          _keepTrackVisible();
        }
        return KeyEventResult.handled;
      }
    }

    return _selectKeyHandler.handleKeyEvent(
      event,
      onTap: widget.onTap,
      onLongPress: () => _showTrackActions(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final runtime = widget.track.runtime;
    final runtimeText = runtime != null
        ? (runtime.inHours > 0
              ? '${runtime.inHours}h ${runtime.inMinutes.remainder(60)}m'
              : '${runtime.inMinutes}m')
        : null;

    final trackNumber = widget.isPlaylist
        ? widget.index
        : (widget.track.indexNumber ?? widget.index);

    final isEpisode = widget.track.type == 'Episode';
    final title = isEpisode
        ? (widget.track.seriesName ?? widget.track.name)
        : widget.track.name;

    final episodeInfo = widget.track.seasonEpisodeCode;
    final subtitle = !isEpisode
        ? null
        : episodeInfo != null
        ? '$episodeInfo - ${widget.track.name}'
        : widget.track.name;

    final subtitleLine = [
      if (subtitle != null && subtitle.isNotEmpty) subtitle,
      ?runtimeText,
    ].join(' • ');

    Widget? thumbnailWidget;
    if (widget.isPlaylist && widget.imageApi != null) {
      final imgId = widget.track.primaryImageItemId ?? widget.track.id;
      final logoTag = widget.track.logoImageTag;
      final thumbTag = widget.track.thumbImageTag;
      final backdropTags = widget.track.backdropImageTags;
      final primaryTag = widget.track.primaryImageTag;

      final String imageUrl;
      final BoxFit fit;
      if (thumbTag != null) {
        imageUrl = widget.imageApi!.getThumbImageUrl(
          imgId,
          tag: thumbTag,
          maxWidth: 120,
        );
        fit = BoxFit.cover;
      } else if (backdropTags.isNotEmpty) {
        imageUrl = widget.imageApi!.getBackdropImageUrl(
          imgId,
          tag: backdropTags.first,
          maxWidth: 120,
        );
        fit = BoxFit.cover;
      } else if (primaryTag != null) {
        imageUrl = widget.imageApi!.getPrimaryImageUrl(
          imgId,
          tag: primaryTag,
          maxHeight: 120,
        );
        fit = BoxFit.cover;
      } else if (logoTag != null) {
        imageUrl = widget.imageApi!.getLogoImageUrl(
          imgId,
          tag: logoTag,
          maxWidth: 120,
        );
        fit = BoxFit.contain;
      } else {
        imageUrl = '';
        fit = BoxFit.cover;
      }

      final alternateAccentColor = AppColorScheme.navColorCycle.length >= 2
          ? AppColorScheme.navColorCycle[1]
          : AppColorScheme.accent;

      thumbnailWidget = Container(
        width: 72,
        height: 40,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: AppRadius.circular(4),
          border: Border.all(color: alternateAccentColor, width: 1.5),
        ),
        child: ClipRRect(
          borderRadius: AppRadius.circular(2.5),
          child: Stack(
            fit: StackFit.expand,
            children: [
              OfflineAwareImage(
                imageUrl: imageUrl,
                fit: fit,
                errorWidget: (context, url, error) => Container(
                  color: Colors.white.withValues(alpha: 0.05),
                  child: const Icon(
                    Icons.movie_outlined,
                    color: Colors.white24,
                    size: 16,
                  ),
                ),
              ),
              if (widget.track.isPlayed)
                Positioned(
                  top: 2,
                  right: 2,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColorScheme.accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: AdaptiveIcon(
                        Icons.check,
                        color: Colors.white,
                        size: 9,
                      ),
                    ),
                  ),
                )
              else if ((widget.track.playedPercentage ?? 0) > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: LinearProgressIndicator(
                    value: widget.track.playedPercentage! / 100.0,
                    minHeight: 3,
                    backgroundColor: Colors.black54,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColorScheme.accent,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final activeColor = focusColor;
    final baseBackground = widget.index.isOdd
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.transparent;
    final activeBackground = activeColor.withValues(alpha: 0.14);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setHovered(true),
      onExit: (_) => setHovered(false),
      child: Focus(
        focusNode: widget.focusNode,
        onFocusChange: (hasFocus) {
          setFocused(hasFocus);
          if (hasFocus) {
            _keepTrackVisible();
            widget.onFocused?.call();
          }
        },
        onKeyEvent: (_, event) => _handleTvKeys(event),
        child: GestureDetector(
          onTap: widget.onTap,
          // A reorderable row drags from its handle, and a long press there
          // would open the menu instead. The menu button still opens it.
          onLongPress: widget.reorderable
              ? null
              : () => _showTrackActions(context),
          onSecondaryTap: () => _showTrackActions(context),
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            height: DetailTrackList._rowHeight,
            decoration: BoxDecoration(
              color: showFocusBorder ? activeBackground : baseBackground,
              borderRadius: AppRadius.circular(4),
              border: showFocusBorder
                  ? Border.fromBorderSide(
                      ThemeRegistry.active.borders.focusBorder.copyWith(
                        color: activeColor.withValues(alpha: 0.85),
                        width: ThemeRegistry.active.borders.focusBorder.width,
                      ),
                    )
                  : null,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  child: Center(
                    child: Text(
                      trackNumber.toString(),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: showFocusBorder
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
                if (thumbnailWidget != null) thumbnailWidget,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: showFocusBorder
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtitleLine.isNotEmpty)
                        Text(
                          subtitleLine,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: showFocusBorder
                                ? Colors.white.withValues(alpha: 0.82)
                                : Colors.white.withValues(alpha: 0.6),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                if (PlatformDetection.isTV) ...[
                  if (widget.reorderable)
                    ExcludeFocus(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: widget.currentIndex > 0
                                ? () {
                                    widget.onMoveUp?.call(widget.currentIndex);
                                    _keepTrackVisible();
                                  }
                                : null,
                            icon: AdaptiveIcon(
                              Icons.arrow_back,
                              color: showFocusBorder
                                  ? Colors.white
                                  : Colors.white38,
                              size: 18,
                            ),
                            splashRadius: 20,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                          ),
                          IconButton(
                            onPressed:
                                widget.currentIndex < widget.totalCount - 1
                                ? () {
                                    widget.onMoveDown?.call(
                                      widget.currentIndex,
                                    );
                                    _keepTrackVisible();
                                  }
                                : null,
                            icon: AdaptiveIcon(
                              Icons.arrow_forward,
                              color: showFocusBorder
                                  ? Colors.white
                                  : Colors.white38,
                              size: 18,
                            ),
                            splashRadius: 20,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                          ),
                        ],
                      ),
                    ),
                ] else ...[
                  if (widget.reorderable)
                    ReorderableDragStartListener(
                      index: widget.reorderIndex,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: AdaptiveIcon(
                          Icons.drag_indicator,
                          color: showFocusBorder
                              ? Colors.white70
                              : Colors.white38,
                          size: 18,
                        ),
                      ),
                    ),
                  IconButton(
                    onPressed: () => _showTrackActions(context),
                    icon: AdaptiveIcon(
                      Icons.more_vert,
                      color: showFocusBorder ? Colors.white : Colors.white54,
                      size: 20,
                    ),
                    splashRadius: 20,
                  ),
                ],
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showTrackActions(BuildContext context) {
    final manager = GetIt.instance<PlaybackManager>();
    TrackActionDialog.show(
      context,
      track: widget.track,
      onPlay: widget.onTap,
      onPlayFromStart: widget.onPlayFromStart,
      onPlayNext: () => manager.queueService.insertNext(widget.track),
      onViewDetails: () {
        context.push(
          Destinations.itemOrPhoto(
            widget.track.id,
            serverId: widget.track.serverId,
            type: widget.track.type,
            channelId: widget.track.channelId,
          ),
        );
      },
      onAddToQueue: () => manager.queueService.addToQueue(widget.track),
      onAddToPlaylist: () => AddToPlaylistDialog.show(
        context,
        itemIds: [widget.track.id],
        serverId: widget.track.serverId,
      ),
      onRemoveFromPlaylist: widget.onRemoveFromPlaylist != null
          ? () => widget.onRemoveFromPlaylist!(widget.track)
          : null,
      onMoveUp:
          widget.reorderable &&
              widget.onMoveUp != null &&
              widget.currentIndex > 0
          ? () => widget.onMoveUp!(widget.currentIndex)
          : null,
      onMoveDown:
          widget.reorderable &&
              widget.onMoveDown != null &&
              widget.currentIndex < widget.totalCount - 1
          ? () => widget.onMoveDown!(widget.currentIndex)
          : null,
      onToggleFavorite: () {
        GetIt.instance<ItemMutationRepository>().setFavorite(
          widget.track.id,
          isFavorite: !widget.track.isFavorite,
        );
      },
    );
  }
}
