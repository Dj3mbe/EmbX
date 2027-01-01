import 'dart:async';
import 'dart:math' as math;

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/aggregated_item.dart';
import '../../../data/models/home_row.dart';
import '../../../data/repositories/tmdb_repository.dart' show tmdbPosterKey;
import '../../../data/services/clean_poster.dart';
import '../../../data/services/user_data_sync.dart';
import '../../../l10n/app_localizations.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/artwork_request_size.dart';
import '../../../util/focus/input_mode_tracker.dart';
import '../../../util/platform_detection.dart';
import '../../../util/tv_ui_scale.dart';
import '../../../util/wheel_scroll_controller.dart';
import '../../navigation/destinations.dart';
import '../../util/error_message.dart';
import '../../widgets/embx_spinner.dart';
import '../../widgets/focus/card_play_key.dart';
import '../../widgets/focus/context_menu_sheet.dart';
import '../../widgets/focus/request_initial_focus.dart';
import '../../widgets/media_card.dart';
import '../../widgets/merged_copy_picker.dart';
import '../../widgets/navigation_layout.dart';
import '../../widgets/pc_scrollbar.dart';
import '../../widgets/slow_connection.dart';
import '../../widgets/top_toolbar.dart';
import '../detail/detail_layout_metrics.dart';
import '../detail/item_detail_screen.dart' show filmographyLabels;
import '../detail/phone/phone_detail_parts.dart';
import 'home_row_card_image.dart';
import 'home_row_source.dart';

/// A row's Explore all page, as BK's: the row's name over all of its titles in
/// a grid, in the row's order.
class HomeRowPageScreen extends StatefulWidget {
  const HomeRowPageScreen({super.key, required this.row, required this.source});

  final HomeRow row;
  final HomeRowSource source;

  @override
  State<HomeRowPageScreen> createState() => _HomeRowPageScreenState();
}

typedef _Grid = ({int columns, double side, double gap, double rowGap});

class _HomeRowPageScreenState extends State<HomeRowPageScreen> {
  final _prefs = GetIt.instance<UserPreferences>();
  final _first = FocusNode(debugLabel: 'row_page_first');

  /// Only a window on Windows uses it, for its scrollbar and wheel.
  final _scroll = WheelScrollController();
  List<AggregatedItem>? _titles;
  Object? _error;

  bool get _isPlayback =>
      widget.row.rowType == HomeRowType.resume ||
      widget.row.rowType == HomeRowType.nextUp;

  @override
  void initState() {
    super.initState();
    CleanPoster.instance.addListener(_onPosters);
    userDataSync.addListener(_onUserData);
    unawaited(CleanPoster.instance.load());
    unawaited(_load());
  }

  @override
  void dispose() {
    CleanPoster.instance.removeListener(_onPosters);
    userDataSync.removeListener(_onUserData);
    _first.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onPosters() {
    if (mounted) setState(() {});
  }

  void _onUserData() {
    final titles = _titles;
    if (titles == null || !mounted) return;
    final patched = userDataSync.applyAll(titles);
    if (!identical(patched, titles)) setState(() => _titles = patched);
  }

  Future<void> _load() async {
    try {
      final titles = await widget.source.loadFullRow(widget.row);
      if (mounted) setState(() => _titles = titles);
    } catch (error) {
      // Titles already on screen stay when a reload fails.
      if (mounted && _titles == null) setState(() => _error = error);
    }
  }

  void _retry() {
    setState(() => _error = null);
    unawaited(_load());
  }

  void _open(AggregatedItem title) => openPickedCopy(
    context,
    title,
    (copy) => context.push(
      Destinations.itemOrPhoto(
        copy.id,
        serverId: copy.serverId,
        type: copy.type,
      ),
      extra: copy,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final titles = _titles;
    final page = LayoutBuilder(
      builder: (context, constraints) =>
          PlatformDetection.useMobileUi
          ? _phonePage(constraints.maxWidth)
          : _tvPage(constraints.maxWidth),
    );
    return Scaffold(
      backgroundColor: AppColorScheme.background,
      body: NavigationLayout(
        showNavigationChrome: PlatformDetection.isPc,
        pinTopToolbar: PlatformDetection.isPc,
        showBackButton:
            !PlatformDetection.isTV && !PlatformDetection.useMobileUi,
        // Only once the titles are in, since a slow server can take longer
        // than the focus request waits for its target.
        child: titles == null || titles.isEmpty
            ? page
            : RequestInitialFocus(targetNode: _first, child: page),
      ),
    );
  }

  // BK's measures, in px on a 1920 wide panel.
  Widget _tvPage(double width) {
    final pc = PlatformDetection.isPc;
    final grid = (
      // A wider window shows more titles of the size a TV draws.
      columns: pc
          ? math.max(4, (width - pcPageSide * 2 + tvPx(40)) ~/ tvPx(300))
          : 6,
      side: pageSide(tvPx(80)),
      gap: tvPx(40),
      rowGap: tvPx(48),
    );
    final page = CustomScrollView(
      controller: pc ? _scroll : null,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            grid.side,
            pc ? TopToolbar.heightFor(context) + tvPx(20) : tvPx(64),
            grid.side,
            tvPx(40),
          ),
          sliver: SliverToBoxAdapter(
            child: _heading(
              TextStyle(
                color: AppColorScheme.onSurface,
                fontSize: tvPx(56),
                height: 1.15,
                fontWeight: FontWeight.w700,
              ),
              countSize: tvPx(28),
            ),
          ),
        ),
        _body(width, grid, bottom: tvPx(72)),
      ],
    );
    return PcScrollbar.wrap(
      context,
      controller: _scroll,
      fades: true,
      page: page,
    );
  }

  Widget _phonePage(double width) {
    const gap = 10.0;
    final padding = MediaQuery.paddingOf(context);
    final side = PhoneDetail.sideOf(context);
    final grid = (
      columns: math.max(3, (width - side * 2 + gap) ~/ (130 + gap)),
      side: side,
      gap: gap,
      rowGap: 14.0,
    );
    return PhonePageFrame(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(side, padding.top + 68, side, 18),
          sliver: SliverToBoxAdapter(
            child: _heading(PhoneDetail.headingStyle, countSize: 13.5),
          ),
        ),
        _body(width, grid, bottom: padding.bottom + 32),
      ],
    );
  }

  Widget _heading(TextStyle style, {required double countSize}) {
    final count = _titles?.length ?? 0;
    return Text.rich(
      TextSpan(
        text: widget.row.title,
        children: [
          if (count > 0)
            TextSpan(
              text:
                  '  ${AppLocalizations.of(context).shufflePickTitleCount(count)}',
              style: TextStyle(
                color: AppColorScheme.onSurface.withValues(alpha: 0.6),
                fontSize: countSize,
                fontWeight: FontWeight.w500,
              ),
            ),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }

  Widget _body(double width, _Grid grid, {required double bottom}) {
    final titles = _titles;
    if (titles == null || titles.isEmpty) {
      return SliverFillRemaining(hasScrollBody: false, child: _message());
    }
    final cardWidth =
        (width - grid.side * 2 - grid.gap * (grid.columns - 1)) / grid.columns;
    final aspectRatio = widget.row.isAudio
        ? 1.0
        : MediaCard.aspectRatioForType('Movie');
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(grid.side, 0, grid.side, bottom),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: grid.columns,
          crossAxisSpacing: grid.gap,
          mainAxisSpacing: grid.rowGap,
          mainAxisExtent: MediaCard.layoutHeight(
            context,
            width: cardWidth,
            aspectRatio: aspectRatio,
            hasSubtitle: true,
          ),
        ),
        itemCount: titles.length,
        itemBuilder: (_, index) => Builder(
          key: ValueKey('${titles[index].serverId}|${titles[index].id}'),
          builder: (context) => _card(
            context,
            titles[index],
            width: cardWidth,
            aspectRatio: aspectRatio,
            focusNode: index == 0 ? _first : null,
          ),
        ),
      ),
    );
  }

  Widget _message() {
    final l10n = AppLocalizations.of(context);
    final error = _error;
    if (_titles == null && error == null) {
      return SlowConnection(
        loading: true,
        onRetry: () => unawaited(_load()),
        child: const PageSpinner(),
      );
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(
            error == null ? l10n.noItemsFound : describeError(error, l10n),
            style: TextStyle(
              color: AppColorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          if (error != null)
            FilledButton(
              autofocus: true,
              onPressed: _retry,
              child: Text(l10n.retry),
            ),
        ],
      ),
    );
  }

  /// Keeps the focused row in the middle, so the next one is always built.
  void _reveal(BuildContext card) {
    // A clicked card is on screen already.
    if (PlatformDetection.isPc && InputModeTracker.pointerInUse) return;
    unawaited(
      Scrollable.ensureVisible(
        card,
        alignment: 0.5,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  Widget _card(
    BuildContext context,
    AggregatedItem title, {
    required double width,
    required double aspectRatio,
    FocusNode? focusNode,
  }) {
    final labels = filmographyLabels(title);
    final serverPoster = _serverPoster(title, width);
    final poster = _poster(title, serverPoster, width);
    return MediaCard(
      posterBadgeItemId: title.id,
      title: labels.title,
      subtitle: labels.subtitle,
      imageUrl: poster,
      fallbackImageUrl: isTmdbPoster(poster) ? serverPoster : null,
      width: width,
      aspectRatio: aspectRatio,
      focusColor: Color(_prefs.get(UserPreferences.focusColor).colorValue),
      cardFocusExpansion: detailCardFocusExpansion,
      focusNode: focusNode,
      item: title,
      isPlayed: title.isPlayed,
      isFavorite: title.isFavorite,
      unplayedCount: title.unplayedItemCount,
      playedPercentage: title.playedPercentage,
      watchedBehavior: _prefs.get(UserPreferences.watchedIndicatorBehavior),
      itemType: title.type,
      onFocus: () => _reveal(context),
      onKeyEvent: (_, event) => onCardPlayKey(context, title, event),
      onTap: () => _open(title),
      onLongPress: () => showContextMenu(
        context,
        title,
        isContinueWatchingOrNextUp: _isPlayback,
        onChanged: _isPlayback ? () => unawaited(_load()) : null,
      ),
    );
  }

  /// The poster Home shows for [title], or null while TMDB is being asked.
  String? _poster(AggregatedItem title, String? serverPoster, double width) {
    final path =
        title.rawData[tmdbPosterKey] as String? ??
        CleanPoster.instance.pathFor(title, _prefs.effectiveTmdbApiKey);
    if (path == null) return null;
    return path.isEmpty
        ? serverPoster
        : tmdbPosterUrl(
            path,
            width,
            artworkDevicePixelRatio(MediaQuery.devicePixelRatioOf(context)),
          );
  }

  /// An episode shows its show's poster, like the titles around it.
  String? _serverPoster(AggregatedItem title, double width) {
    final showTag = title.type == 'Episode'
        ? title.seriesPrimaryImageTag
        : null;
    final showId = title.seriesId;
    final (id, tag) = showTag != null && showId != null
        ? (showId, showTag)
        : (title.id, title.primaryImageTag);
    if (tag == null) return null;
    return widget.source
        .imageApiForServer(title.serverId)
        .getPrimaryImageUrl(
          id,
          maxWidth: artworkRequestWidth(
            width,
            MediaQuery.devicePixelRatioOf(context),
            ArtworkShape.poster,
          ),
          tag: tag,
        );
  }
}
