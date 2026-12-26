part of '../item_detail_screen.dart';

class DetailSeasonsRow extends StatelessWidget {
  final List<AggregatedItem> seasons;
  final ImageApi imageApi;
  final UserPreferences prefs;
  final ScrollController? scrollController;
  final FocusNode? firstItemFocusNode;
  final KeyEventResult Function(int index, KeyEvent event)? onItemKeyEvent;
  final void Function(AggregatedItem item)? onItemLongPress;

  const DetailSeasonsRow({
    required this.seasons,
    required this.imageApi,
    required this.prefs,
    this.scrollController,
    this.firstItemFocusNode,
    this.onItemKeyEvent,
    this.onItemLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final accentTitles = AppColorScheme.accentTitles;
    final watchedBehavior = prefs.get(UserPreferences.watchedIndicatorBehavior);
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScale(prefs: prefs);
    final cardWidth = isMobile ? 120.0 : 150.0 * desktopScale;

    return SizedBox(
      height: isMobile ? 230 : 290 * desktopScale,
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.only(top: _kDetailRowTopInset),
        itemCount: seasons.length,
        separatorBuilder: (_, _) =>
            SizedBox(width: isMobile ? 8 : 12 * desktopScale),
        itemBuilder: (context, index) {
          final season = seasons[index];
          return MediaCard(
            title: season.name,
            subtitle: _progressText(season),
            titleColor: accentTitles ? AppColorScheme.accent : null,
            subtitleColor: accentTitles
                ? AppColorScheme.accentSecondary.withValues(alpha: 0.85)
                : null,
            imageUrl: _seasonImageUrl(season, isMobile: isMobile),
            width: cardWidth,
            aspectRatio: 2 / 3,
            imageOverlays: [
              Positioned(
                top: 6,
                left: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimeSeasonAudioBadge(
                      seriesId: season.seriesId,
                      seasonId: season.id,
                      scale: 0.85,
                      padding: const EdgeInsets.only(bottom: 4),
                    ),
                    PosterBadges(itemId: season.id, scale: 0.85),
                  ],
                ),
              ),
              // The other corners, clear of the watched badge.
              Positioned.fill(
                child: PosterBadgeCorners(
                  itemId: season.id,
                  scale: 0.85,
                  top: season.isPlayed || (season.unplayedItemCount ?? 0) > 0
                      ? 34
                      : 6,
                ),
              ),
            ],
            focusColor: focusColor,
            cardFocusExpansion: detailCardFocusExpansion,
            isPlayed: season.isPlayed,
            unplayedCount: season.unplayedItemCount,
            watchedBehavior: watchedBehavior,
            itemType: season.type,
            focusNode: index == 0 ? firstItemFocusNode : null,
            onKeyEvent: onItemKeyEvent == null
                ? null
                : (_, event) => onItemKeyEvent!(index, event),
            onTap: () => context.push(
              Destinations.item(season.id, serverId: season.serverId),
            ),
            onLongPress: onItemLongPress != null
                ? () => onItemLongPress!(season)
                : null,
          );
        },
      ),
    );
  }

  String? _seasonImageUrl(AggregatedItem season, {required bool isMobile}) {
    final desktopScale = _desktopUiScale(prefs: prefs);
    final primaryHeight = isMobile ? 300 : (400 * desktopScale).round();
    final secondaryWidth = isMobile ? 200 : (260 * desktopScale).round();

    String? primary(String? id, String? tag) {
      if (id == null || tag == null) return null;
      return imageApi.getPrimaryImageUrl(
        id,
        maxHeight: primaryHeight,
        tag: tag,
      );
    }

    String? thumb(String? id, String? tag) {
      if (id == null) return null;
      return imageApi.getThumbImageUrl(id, maxWidth: secondaryWidth, tag: tag);
    }

    String? backdrop(String? id, List<String> tags) {
      if (id == null || tags.isEmpty) return null;
      return imageApi.getBackdropImageUrl(
        id,
        maxWidth: secondaryWidth,
        index: 0,
        tag: tags.first,
      );
    }

    return primary(season.id, season.primaryImageTag) ??
        primary(season.seriesId, season.seriesPrimaryImageTag) ??
        primary(season.primaryImageItemId, season.primaryImageTagField) ??
        primary(
          season.parentPrimaryImageItemId,
          season.parentPrimaryImageTag,
        ) ??
        thumb(season.id, season.thumbImageTag) ??
        backdrop(season.id, season.backdropImageTags) ??
        thumb(season.seriesId, season.seriesThumbImageTag) ??
        thumb(season.parentThumbItemId, season.parentThumbImageTag) ??
        backdrop(season.parentBackdropItemId, season.parentBackdropImageTags);
  }

  String? _progressText(AggregatedItem season) {
    final total = season.childCount;
    final unplayed = season.unplayedItemCount;
    if (total == null) return null;
    if (unplayed == null || unplayed == 0) return '$total';
    final watched = total - unplayed;
    return '$watched / $total';
  }
}

class _EpisodesRow extends StatelessWidget {
  final List<AggregatedItem> episodes;
  final String currentEpisodeId;
  final ImageApi imageApi;
  final ScrollController? scrollController;
  final FocusNode? firstItemFocusNode;

  /// The card that takes [firstItemFocusNode], so the row is entered there.
  final int focusIndex;
  final KeyEventResult Function(int index, KeyEvent event)? onItemKeyEvent;
  final VoidCallback? onChanged;

  /// The season these episodes are listed under. See
  /// [DetailEpisodeCard.contextSeasonId].
  final String? contextSeasonId;

  const _EpisodesRow({
    required this.episodes,
    required this.currentEpisodeId,
    required this.imageApi,
    this.scrollController,
    this.firstItemFocusNode,
    this.focusIndex = 0,
    this.onItemKeyEvent,
    this.onChanged,
    this.contextSeasonId,
  });

  static const _compactCardWidth = 180.0;
  static const _cardWidth = 220.0;
  static const _compactGap = 8.0;
  static const _gap = 12.0;

  static double cardWidth({required bool isMobile}) =>
      isMobile ? _compactCardWidth : _cardWidth * _desktopUiScale();

  static double gap({required bool isMobile}) =>
      isMobile ? _compactGap : _gap * _desktopUiScale();

  /// One card and the gap after it, as [build] lays them out.
  static double strideFor(BuildContext context) {
    final isMobile = _isCompact(context);
    return cardWidth(isMobile: isMobile) + gap(isMobile: isMobile);
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScale();

    // The card is a fixed-height poster plus a single label line. The poster
    // tracks the desktop scale while the label tracks the text scaler, so size
    // the row from both. Folding the text scaler in keeps a larger system font
    // from overflowing the row and clipping the labels.
    final imageHeight = isMobile ? 100.0 : 124 * desktopScale;
    final labelStyle = Theme.of(context).textTheme.bodySmall;
    final labelLine = MediaQuery.textScalerOf(
      context,
    ).scale((labelStyle?.fontSize ?? 12) * (labelStyle?.height ?? 1.4));
    final prefs = GetIt.instance<UserPreferences>();
    final described = episodes.any((e) => _episodeOverview(e, prefs) != null);

    return SizedBox(
      height:
          _kDetailRowTopInset +
          imageHeight +
          10 +
          labelLine +
          6 +
          (described ? 2 * labelLine + 6 : 0),
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.only(top: _kDetailRowTopInset),
        itemCount: episodes.length,
        separatorBuilder: (_, _) =>
            SizedBox(width: gap(isMobile: isMobile)),
        itemBuilder: (context, index) {
          final ep = episodes[index];
          final isCurrent = ep.id == currentEpisodeId;
          return _EpisodeListCard(
            episode: ep,
            isCurrent: isCurrent,
            imageApi: imageApi,
            isMobile: isMobile,
            focusNode: index == focusIndex.clamp(0, episodes.length - 1)
                ? firstItemFocusNode
                : null,
            onKeyEvent: onItemKeyEvent == null
                ? null
                : (event) => onItemKeyEvent!(index, event),
            onChanged: onChanged,
            contextSeasonId: contextSeasonId,
          );
        },
      ),
    );
  }
}

class _EpisodeListCard extends StatefulWidget {
  final AggregatedItem episode;
  final bool isCurrent;
  final ImageApi imageApi;
  final bool isMobile;
  final FocusNode? focusNode;
  final KeyEventResult Function(KeyEvent event)? onKeyEvent;
  final VoidCallback? onChanged;

  /// The season this card is listed under. See
  /// [DetailEpisodeCard.contextSeasonId].
  final String? contextSeasonId;

  const _EpisodeListCard({
    required this.episode,
    required this.isCurrent,
    required this.imageApi,
    required this.isMobile,
    this.focusNode,
    this.onKeyEvent,
    this.onChanged,
    this.contextSeasonId,
  });

  @override
  State<_EpisodeListCard> createState() => _EpisodeListCardState();
}

class _EpisodeListCardState extends State<_EpisodeListCard>
    with FocusStateMixin {
  final _selectKeyHandler = LongPressSelectKeyHandler();

  @override
  void dispose() {
    _selectKeyHandler.dispose();
    super.dispose();
  }

  void _handleLongPress() {
    showContextMenu(context, widget.episode, onChanged: widget.onChanged);
  }

  // The row only shows on an episode, so the one picked takes this page's place.
  void _open() {
    if (widget.isCurrent) {
      playItemOnScreen(context);
      return;
    }
    _openEpisodeDetails(
      context,
      widget.episode,
      contextSeasonId: widget.contextSeasonId,
      replacePage: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ep = widget.episode;
    final desktopScale = _desktopUiScale();
    final epNum = ep.episodeNumberText;
    final runtime = ep.runtime;
    final runtimeText = runtime != null
        ? (runtime.inHours > 0
              ? '${runtime.inHours}h ${runtime.inMinutes.remainder(60)}m'
              : '${runtime.inMinutes}m')
        : null;
    final prefs = GetIt.instance<UserPreferences>();
    final bodySmall = Theme.of(context).textTheme.bodySmall;
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final maxH = widget.isMobile ? 250 : (250 * desktopScale).round();
    final seriesThumbUrl = prefs.get(UserPreferences.detailUseSeriesThumbnails)
        ? resolveSeriesLandscapeThumbnailUrl(
            ep,
            widget.imageApi,
            maxWidth: landscapeWidthFor(maxH),
          )
        : null;

    final epImageUrl =
        seriesThumbUrl ??
        (ep.primaryImageTag != null
            ? widget.imageApi.getPrimaryImageUrl(
                ep.id,
                maxHeight: maxH,
                tag: ep.primaryImageTag,
              )
            : null);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setHovered(true),
      onExit: (_) => setHovered(false),
      child: Focus(
        focusNode: widget.focusNode,
        onFocusChange: (focused) => setFocused(focused),
        onKeyEvent: (_, event) {
          final customResult = widget.onKeyEvent?.call(event);
          if (customResult != null && customResult != KeyEventResult.ignored) {
            return customResult;
          }
          final handlerResult = _selectKeyHandler.handleKeyEvent(
            event,
            onTap: _open,
            onLongPress: _handleLongPress,
          );
          if (handlerResult != KeyEventResult.ignored) {
            return handlerResult;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: _open,
          onLongPress: _handleLongPress,
          onSecondaryTap: _handleLongPress,
          child: Container(
            width: _EpisodesRow.cardWidth(isMobile: widget.isMobile),
            decoration: BoxDecoration(borderRadius: AppRadius.circular(8)),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: widget.isMobile ? 100 : 124 * desktopScale,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (epImageUrl != null)
                            OfflineAwareImage(
                              imageUrl: epImageUrl,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => Container(
                                color: Colors.white.withValues(alpha: 0.05),
                                child: const AdaptiveIcon(
                                  Icons.movie,
                                  color: Colors.white24,
                                  size: 32,
                                ),
                              ),
                            )
                          else
                            Container(
                              color: Colors.white.withValues(alpha: 0.05),
                              child: const AdaptiveIcon(
                                Icons.movie,
                                color: Colors.white24,
                                size: 32,
                              ),
                            ),
                          if ((ep.playedPercentage ?? 0) > 0)
                            _EpisodeProgressBar(
                              percentage: ep.playedPercentage!,
                            ),
                          if (ep.isPlayed && (ep.playedPercentage ?? 0) == 0)
                            const Positioned(
                              top: 6,
                              right: 6,
                              child: AdaptiveIcon(
                                Icons.check_circle,
                                color: Colors.green,
                                size: 18,
                              ),
                            ),
                          Positioned(
                            top: 6,
                            left: 6,
                            child: PosterBadges(itemId: ep.id, scale: 0.8),
                          ),
                          Positioned.fill(
                            child: PosterBadgeCorners(
                              itemId: ep.id,
                              scale: 0.8,
                              top: ep.isPlayed && (ep.playedPercentage ?? 0) == 0
                                  ? 30
                                  : 6,
                              bottom: (ep.playedPercentage ?? 0) > 0 ? 12 : 6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                      child: Row(
                        children: [
                          if (epNum != null)
                            Text(
                              'E$epNum',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: AppColorScheme.onSurface.withValues(
                                      alpha: 0.85,
                                    ),
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          if (epNum != null) const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              ep.name,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: AppColorScheme.accentTitles
                                        ? AppColorScheme.accent
                                        : AppColorScheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (runtimeText != null) ...[
                            const SizedBox(width: 4),
                            Text(
                              runtimeText,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: AppColorScheme.onSurface.withValues(
                                      alpha: 0.8,
                                    ),
                                  ),
                            ),
                          ],
                          AnimeMarkerBadge(
                            seriesId: widget.episode.seriesId,
                            episodeId: widget.episode.id,
                            scale: 0.9,
                            padding: const EdgeInsets.only(left: 6),
                          ),
                          IncompleteRecordingBadge(
                            itemId: widget.episode.id,
                            height: 18,
                            padding: const EdgeInsets.only(left: 6),
                          ),
                        ],
                      ),
                    ),
                    if (_episodeOverview(ep, prefs) case final overview?)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                        child: Text(
                          overview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          // The row's height counts on this line height.
                          style: bodySmall?.copyWith(
                            height: bodySmall.height ?? 1.4,
                            color: AppColorScheme.onSurface.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (showFocusBorder || widget.isCurrent)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.circular(8),
                          border: showFocusBorder
                              ? Border.fromBorderSide(
                                  ThemeRegistry.active.borders.focusBorder
                                      .copyWith(
                                        color: focusColor,
                                        width: 1.5,
                                      ),
                                )
                              : Border.fromBorderSide(
                                  ThemeRegistry.active.borders.focusBorder
                                      .copyWith(
                                        color: AppColorScheme.edgeGlow
                                            ? AppColorScheme.accentSecondary
                                            : AppColorScheme.accent
                                                  .withValues(alpha: 0.7),
                                        width: 1.5,
                                      ),
                                ),
                        ),
                      ),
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

/// With [replacePage] the episode takes the current page's place, so Back
/// leaves the run of episodes in one press.
void _openEpisodeDetails(
  BuildContext context,
  AggregatedItem episode, {
  String? contextSeasonId,
  bool replacePage = false,
}) {
  final location = Destinations.item(
    episode.id,
    serverId: episode.serverId,
    seasonContext: seasonContextParam(
      contextSeasonId: contextSeasonId,
      episodeSeasonId: episode.seasonId,
    ),
  );
  replacePage ? context.pushReplacement(location) : context.push(location);
}

class DetailNextUpCard extends StatefulWidget {
  final AggregatedItem episode;
  final ImageApi imageApi;
  final FocusNode? focusNode;
  final KeyEventResult Function(KeyEvent event)? onKeyEvent;

  /// The season this card is listed under. See
  /// [DetailEpisodeCard.contextSeasonId].
  final String? contextSeasonId;

  /// See [DetailEpisodeCard.replacePage].
  final bool replacePage;

  const DetailNextUpCard({
    required this.episode,
    required this.imageApi,
    this.focusNode,
    this.onKeyEvent,
    this.contextSeasonId,
    this.replacePage = false,
  });

  @override
  State<DetailNextUpCard> createState() => DetailNextUpCardState();
}

class DetailNextUpCardState extends State<DetailNextUpCard>
    with FocusStateMixin {
  void _open() {
    _openEpisodeDetails(
      context,
      widget.episode,
      contextSeasonId: widget.contextSeasonId,
      replacePage: widget.replacePage,
    );
  }

  @override
  Widget build(BuildContext context) {
    final episode = widget.episode;
    final desktopScale = _desktopUiScale();
    final label = episode.seasonEpisodeCode;
    final subtitle = [?label, episode.name].join(' - ');

    final isMobile = _isCompact(context);
    final prefs = GetIt.instance<UserPreferences>();
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final maxH = isMobile ? 240 : (240 * desktopScale).round();
    final seriesThumbUrl = prefs.get(UserPreferences.detailUseSeriesThumbnails)
        ? resolveSeriesLandscapeThumbnailUrl(
            episode,
            widget.imageApi,
            maxWidth: landscapeWidthFor(maxH),
          )
        : null;

    final epThumbTag = episode.primaryImageTag;
    final epImageUrl =
        seriesThumbUrl ??
        (epThumbTag != null
            ? widget.imageApi.getPrimaryImageUrl(
                episode.id,
                maxHeight: maxH,
                tag: epThumbTag,
              )
            : null);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setHovered(true),
      onExit: (_) => setHovered(false),
      child: Focus(
        focusNode: widget.focusNode,
        onFocusChange: (focused) => setFocused(focused),
        onKeyEvent: (_, event) {
          final customResult = widget.onKeyEvent?.call(event);
          if (customResult != null && customResult != KeyEventResult.ignored) {
            return customResult;
          }
          if (isActivateKey(event)) {
            _open();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: _open,
          child: Container(
            height: isMobile ? 100.0 : 120.0 * desktopScale,
            decoration: BoxDecoration(
              color: AppColorScheme.outlinePanels
                  ? Colors.transparent
                  : Colors.white.withValues(alpha: 0.08),
              borderRadius: AppRadius.circular(8),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: isMobile ? 178.0 : 213.0 * desktopScale,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (epImageUrl != null)
                            OfflineAwareImage(
                              imageUrl: epImageUrl,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) =>
                                  const SizedBox.shrink(),
                            ),
                          if ((episode.playedPercentage ?? 0) > 0)
                            _EpisodeProgressBar(
                              percentage: episode.playedPercentage!,
                            ),
                          Positioned(
                            top: 6,
                            left: 6,
                            child: PosterBadges(itemId: episode.id, scale: 0.8),
                          ),
                          Positioned.fill(
                            child: PosterBadgeCorners(
                              itemId: episode.id,
                              scale: 0.8,
                              bottom: (episode.playedPercentage ?? 0) > 0 ? 12 : 6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: isMobile ? 16 : 16 * desktopScale),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            subtitle,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: AppColorScheme.accentTitles
                                      ? AppColorScheme.accent
                                      : AppColorScheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          // The next episode is the one someone is about to start, so
                          // whether it's filler belongs here as much as in the list.
                          AnimeMarkerBadge(
                            seriesId: episode.seriesId,
                            episodeId: episode.id,
                            padding: const EdgeInsets.only(top: 4),
                          ),
                          if (_episodeOverview(episode, prefs)
                              case final overview?) ...[
                            const SizedBox(height: 4),
                            Text(
                              overview,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: AppColorScheme.accentTitles
                                        ? AppColorScheme.accentSecondary
                                        : AppColorScheme.onSurface.withValues(
                                            alpha: 0.7,
                                          ),
                                  ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    SizedBox(width: isMobile ? 16 : 16 * desktopScale),
                    AdaptiveIcon(
                      Icons.play_circle_outline,
                      color: Colors.white54,
                      size: isMobile ? 40 : 40 * desktopScale,
                    ),
                    SizedBox(width: isMobile ? 16 : 16 * desktopScale),
                  ],
                ),
                if (showFocusBorder)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.circular(8),
                          border: Border.fromBorderSide(
                            ThemeRegistry.active.borders.focusBorder.copyWith(
                              color: focusColor,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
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

/// Numbers the episode without spelling out the word, which is what made long
/// titles unreadable on a phone. An episode with no title of its own still
/// gets the spelled out label, since a bare number says nothing on its own.
///
/// [last] is the final episode of a multi-episode file, numbered "E1-2".
///
/// Public for the title tests. Every production caller lives in this file.
@visibleForTesting
String episodeCardTitle(
  BuildContext context,
  String name,
  int? number, {
  int? last,
}) {
  final l10n = AppLocalizations.of(context);
  if (name.isEmpty) {
    if (number == null) return '';
    return last == null
        ? l10n.episodeLabel(number)
        : l10n.episodeRangeLabel(number, last);
  }
  if (number == null) return name;
  return last == null ? 'E$number: $name' : 'E$number-$last: $name';
}

class DetailEpisodeCard extends StatefulWidget {
  final AggregatedItem episode;
  final ImageApi imageApi;
  final VoidCallback? onChanged;
  final FocusNode? focusNode;
  final FocusOnKeyEventCallback? onKeyEvent;

  /// The season this card is listed under, forwarded so an inlined special
  /// opens in the season the viewer is browsing instead of Specials.
  final String? contextSeasonId;

  final bool isActive;

  /// Set on an episode's own page, so the episode picked takes that page's place.
  final bool replacePage;

  /// The episode whose page this is, which plays rather than opens.
  final bool isOnScreen;

  const DetailEpisodeCard({
    required this.episode,
    required this.imageApi,
    this.onChanged,
    this.focusNode,
    this.onKeyEvent,
    this.contextSeasonId,
    this.isActive = false,
    this.replacePage = false,
    this.isOnScreen = false,
  });

  @override
  State<DetailEpisodeCard> createState() => DetailEpisodeCardState();
}

class DetailEpisodeCardState extends State<DetailEpisodeCard>
    with FocusStateMixin {
  final _selectKeyHandler = LongPressSelectKeyHandler();

  @override
  void dispose() {
    _selectKeyHandler.dispose();
    super.dispose();
  }

  void _handleLongPress() {
    showContextMenu(context, widget.episode, onChanged: widget.onChanged);
  }

  void _open() {
    if (widget.isOnScreen) {
      playItemOnScreen(context);
      return;
    }
    _openEpisodeDetails(
      context,
      widget.episode,
      contextSeasonId: widget.contextSeasonId,
      replacePage: widget.replacePage,
    );
  }

  @override
  Widget build(BuildContext context) {
    final episode = widget.episode;
    final desktopScale = _desktopUiScale();
    final epNum = episode.indexNumber;
    final runtime = episode.runtime;
    final runtimeText = runtime != null
        ? (runtime.inHours > 0
              ? '${runtime.inHours}h ${runtime.inMinutes.remainder(60)}m'
              : '${runtime.inMinutes}m')
        : null;

    final prefs = GetIt.instance<UserPreferences>();
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final isMobile = _isCompact(context);
    final maxH = isMobile ? 220 : (220 * desktopScale).round();
    final seriesThumbUrl = prefs.get(UserPreferences.detailUseSeriesThumbnails)
        ? resolveSeriesLandscapeThumbnailUrl(
            episode,
            widget.imageApi,
            maxWidth: landscapeWidthFor(maxH),
          )
        : null;

    final epThumbTag = episode.primaryImageTag;
    final epImageUrl =
        seriesThumbUrl ??
        (epThumbTag != null
            ? widget.imageApi.getPrimaryImageUrl(
                episode.id,
                maxHeight: maxH,
                tag: epThumbTag,
              )
            : null);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setHovered(true),
      onExit: (_) => setHovered(false),
      child: Focus(
        focusNode: widget.focusNode,
        onFocusChange: (focused) => setFocused(focused),
        onKeyEvent: (node, event) {
          if (widget.onKeyEvent != null) {
            final res = widget.onKeyEvent!(node, event);
            if (res != KeyEventResult.ignored) return res;
          }
          final handlerResult = _selectKeyHandler.handleKeyEvent(
            event,
            onTap: _open,
            onLongPress: _handleLongPress,
          );
          if (handlerResult != KeyEventResult.ignored) {
            return handlerResult;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: _open,
          onLongPress: _handleLongPress,
          onSecondaryTap: _handleLongPress,
          child: Container(
            height: isMobile ? 90.0 : 110.0 * desktopScale,
            decoration: BoxDecoration(
              color: AppColorScheme.outlinePanels
                  ? Colors.transparent
                  : Colors.white.withValues(alpha: 0.06),
              borderRadius: AppRadius.circular(8),
            ),
            clipBehavior: Clip.none,
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.passthrough,
              children: [
                ClipRRect(
                  borderRadius: AppRadius.circular(8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: isMobile ? 160.0 : 196.0 * desktopScale,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (epImageUrl != null)
                              OfflineAwareImage(
                                imageUrl: epImageUrl,
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) => Container(
                                  color: Colors.white.withValues(alpha: 0.05),
                                  child: const AdaptiveIcon(
                                    Icons.movie,
                                    color: Colors.white24,
                                    size: 32,
                                  ),
                                ),
                              ),
                            if ((episode.playedPercentage ?? 0) > 0)
                              _EpisodeProgressBar(
                                percentage: episode.playedPercentage!,
                              ),
                            // Top left, opposite the played tick and above the progress
                            // bar. The anime pill draws only when the server picked this
                            // placement, and pads itself only when it does.
                            Positioned(
                              top: 6,
                              left: 6,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AnimeMarkerBadge(
                                    seriesId: episode.seriesId,
                                    episodeId: episode.id,
                                    scale: 0.8,
                                    slot: AnimeMarkerPlacement.thumbnail,
                                    filled: true,
                                    padding: const EdgeInsets.only(bottom: 4),
                                  ),
                                  PosterBadges(itemId: episode.id, scale: 0.8),
                                ],
                              ),
                            ),
                            Positioned.fill(
                              child: PosterBadgeCorners(
                                itemId: episode.id,
                                scale: 0.8,
                                top: episode.isPlayed ? 30 : 6,
                                bottom: (episode.playedPercentage ?? 0) > 0
                                    ? 12
                                    : 6,
                              ),
                            ),
                            if (episode.isPlayed)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: AppColorScheme.accent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.all(3),
                                    child: AdaptiveIcon(
                                      Icons.check,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(width: isMobile ? 16 : 16 * desktopScale),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              episodeCardTitle(
                                context,
                                episode.name,
                                epNum,
                                last: episode.indexNumberEnd,
                              ),
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    color: AppColorScheme.accentTitles
                                        ? AppColorScheme.accent
                                        : AppColorScheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (runtimeText != null) ...[
                              const SizedBox(height: 2),
                              // A phone's card is a fixed height with no room for the
                              // Incomplete badge on a line of its own.
                              Row(
                                children: [
                                  Flexible(
                                    // The runtime and the pills share a line, and the pills
                                    // wrap underneath it when the row runs out of room.
                                    child: AnimeMarkerBadge(
                                      seriesId: episode.seriesId,
                                      episodeId: episode.id,
                                      scale: desktopScale,
                                      slot: AnimeMarkerPlacement.beside,
                                      leading: Text(
                                        runtimeText,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: AppColorScheme.onSurface
                                                  .withValues(alpha: 0.8),
                                            ),
                                        maxLines: 1,
                                      ),
                                    ),
                                  ),
                                  IncompleteRecordingBadge(
                                    itemId: episode.id,
                                    height: 18,
                                    padding: const EdgeInsets.only(left: 6),
                                  ),
                                ],
                              ),
                            ] else
                              IncompleteRecordingBadge(
                                itemId: episode.id,
                                height: 18,
                                padding: const EdgeInsets.only(top: 4),
                              ),
                            AnimeMarkerBadge(
                              seriesId: episode.seriesId,
                              episodeId: episode.id,
                              scale: desktopScale,
                              slot: AnimeMarkerPlacement.below,
                              padding: const EdgeInsets.only(top: 4),
                            ),
                            if (_episodeOverview(episode, prefs)
                                case final overview?) ...[
                              const SizedBox(height: 4),
                              Text(
                                overview,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: AppColorScheme.accentTitles
                                          ? AppColorScheme.accentSecondary
                                          : AppColorScheme.onSurface
                                                .withValues(alpha: 0.7),
                                    ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      SizedBox(width: isMobile ? 12 : 12 * desktopScale),
                    ],
                  ),
                ),
                if (showFocusBorder || widget.isActive)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.circular(8),
                          border: showFocusBorder
                              ? Border.fromBorderSide(
                                  ThemeRegistry.active.borders.focusBorder
                                      .copyWith(
                                        color: focusColor,
                                        width: 1.5,
                                      ),
                                )
                              : Border.fromBorderSide(
                                  ThemeRegistry.active.borders.focusBorder
                                      .copyWith(
                                        color: AppColorScheme.edgeGlow
                                            ? AppColorScheme.accentSecondary
                                            : AppColorScheme.accent
                                                  .withValues(alpha: 0.7),
                                        width: 1.5,
                                      ),
                                ),
                        ),
                      ),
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
