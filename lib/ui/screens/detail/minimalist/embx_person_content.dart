import 'dart:async';
import 'dart:math' as math;

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../preference/detail_section_layout.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../util/artwork_request_size.dart';
import '../../../../util/filmography_sort.dart';
import '../../../../util/focus/dpad_keys.dart';
import '../../../../util/focus/grid_focus_node_mixin.dart';
import '../../../../util/overview_text.dart';
import '../../../../util/platform_detection.dart';
import '../../../../util/tv_ui_scale.dart';
import '../../../navigation/destinations.dart';
import '../../../widgets/embx_spinner.dart';
import '../../../widgets/focus/card_play_key.dart';
import '../../../widgets/focus/context_menu_sheet.dart';
import '../../../widgets/media_card.dart';
import '../../../widgets/merged_copy_picker.dart';
import '../../../widgets/offline_aware_image.dart';
import '../../browse/library_bk_panels.dart';
import '../detail_layout_metrics.dart';
import '../item_detail_screen.dart' show filmographyLabels;
import '../person_dates.dart';
import '../phone/phone_detail_parts.dart';
import 'widgets/embx_synopsis.dart';

enum _Works { all, movies, shows, guest }

/// A person on TV, as BK's page (TvPersonDetailScreen.kt): portrait, name,
/// dates and biography over their titles in a grid, with All, Movies, Shows
/// and Guest Appearances to pick from. Focus opens on the picked button, Up
/// from it reaches a long biography, and the page scrolls as one. A phone gets
/// the same page stacked for touch.
class EmbxPersonContent extends StatefulWidget {
  const EmbxPersonContent({
    super.key,
    required this.viewModel,
    required this.prefs,
    this.initialFocusNode,
  });

  final ItemDetailViewModel viewModel;
  final UserPreferences prefs;
  final FocusNode? initialFocusNode;

  @override
  State<EmbxPersonContent> createState() => _EmbxPersonContentState();
}

// BK's measures, in px on a 1920 wide panel.
final _inset = tvPx(80);
final _columnGap = tvPx(40);
final _rowGap = tvPx(48);
const _columns = 6;

class _EmbxPersonContentState extends State<EmbxPersonContent>
    with GridFocusNodeMixin<EmbxPersonContent> {
  final _scroll = ScrollController();
  final _bioFocus = FocusNode(debugLabel: 'person_bio');
  final _favoriteFocus = FocusNode(debugLabel: 'person_favorite');
  final _ownFirstFocus = FocusNode(debugLabel: 'person_all');
  final _chipFocus = {
    for (final works in _Works.values.skip(1))
      works: FocusNode(debugLabel: 'person_${works.name}'),
  };
  bool _bioFocusable = false;
  _Works _works = _Works.all;

  ItemDetailViewModel get _vm => widget.viewModel;

  FocusNode _nodeOf(_Works works) =>
      _chipFocus[works] ?? widget.initialFocusNode ?? _ownFirstFocus;

  @override
  void dispose() {
    _scroll.dispose();
    _bioFocus.dispose();
    _favoriteFocus.dispose();
    _ownFirstFocus.dispose();
    for (final node in _chipFocus.values) {
      node.dispose();
    }
    disposeGridFocusNodes();
    super.dispose();
  }

  List<AggregatedItem> _titlesOf(_Works works) {
    final titles = switch (works) {
      _Works.all => [
        for (final item in _vm.filmography)
          if (item.type != 'Episode') item,
      ],
      _Works.movies => _vm.filmographyMovies,
      _Works.shows => _vm.filmographySeries,
      _Works.guest =>
        DetailSectionVisibility.of(
              widget.prefs,
            ).shows(DetailSection.guestAppearances)
            ? _vm.filmographyGuestEpisodes
            : const <AggregatedItem>[],
    };
    return sortFilmography(
      titles,
      widget.prefs.get(UserPreferences.personPageSortOption),
    );
  }

  void _select(_Works works) {
    if (works == _works) return;
    setState(() {
      _works = works;
      lastFocusedGridIndex = null;
    });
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

  void _scrollTo(double offset) {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final target = offset.clamp(0.0, position.maxScrollExtent);
    if ((target - position.pixels).abs() < 1) return;
    unawaited(
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  /// Moves the page only as far as the focused card needs to be whole, which
  /// also builds the row after it for the next press.
  void _reveal(int index) {
    final box = gridItemFocusNodes[index]?.context?.findRenderObject();
    if (box is! RenderBox || !_scroll.hasClients) return;
    final top = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
    final bottom = top + box.size.height;
    final position = _scroll.position;
    if (top - _rowGap < position.pixels) {
      _scrollTo(top - _rowGap);
    } else if (bottom + _rowGap >
        position.pixels + position.viewportDimension) {
      _scrollTo(bottom + _rowGap - position.viewportDimension);
    }
  }

  void _focusCard(int index) {
    final node = gridItemFocusNodes[index];
    if (node?.context?.mounted ?? false) node!.requestFocus();
  }

  /// Down from the buttons goes back to the card focused last, or the first.
  void _enterGrid(int count) {
    if (count == 0) return;
    final last = lastFocusedGridIndex;
    final onScreen =
        last != null &&
        last < count &&
        (gridItemFocusNodes[last]?.context?.mounted ?? false);
    _focusCard(onScreen ? last : 0);
  }

  KeyEventResult _onCardKey(int index, int count, KeyEvent event) {
    final key = event.logicalKey;
    if (!event.isActionable || !key.isDirectional) {
      return KeyEventResult.ignored;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
    if (key.isUpKey) {
      if (index < _columns) {
        _nodeOf(_works).requestFocus();
      } else {
        _focusCard(index - _columns);
      }
    } else if (key.isDownKey) {
      final last = count - 1;
      if (index ~/ _columns < last ~/ _columns) {
        _focusCard(index + _columns < count ? index + _columns : last);
      }
    } else if (key.isRightKey != rtl) {
      if (index % _columns < _columns - 1 && index + 1 < count) {
        _focusCard(index + 1);
      }
    } else if (index % _columns > 0) {
      _focusCard(index - 1);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final person = _vm.item;
    if (person == null) return const SizedBox.shrink();
    final titles = _titlesOf(_works);
    final aspectRatio = MediaCard.aspectRatioForType('Movie');
    if (PlatformDetection.useMobileUi) {
      return _phonePage(person, titles, aspectRatio);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth =
            (constraints.maxWidth - _inset * 2 - _columnGap * (_columns - 1)) /
            _columns;
        return CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(_inset, tvPx(48), _inset, tvPx(54)),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _header(person),
                    SizedBox(height: tvPx(48)),
                    _filmographyHeader(person, titles.length),
                  ],
                ),
              ),
            ),
            if (titles.isEmpty)
              SliverToBoxAdapter(child: _emptyGrid())
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(_inset, 0, _inset, tvPx(72)),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: _columns,
                    crossAxisSpacing: _columnGap,
                    mainAxisSpacing: _rowGap,
                    mainAxisExtent: MediaCard.layoutHeight(
                      context,
                      width: cardWidth,
                      aspectRatio: aspectRatio,
                      hasSubtitle: true,
                    ),
                  ),
                  itemCount: titles.length,
                  itemBuilder: (_, index) => _card(
                    titles[index],
                    index: index,
                    count: titles.length,
                    width: cardWidth,
                    aspectRatio: aspectRatio,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  static const _phoneGap = 10.0;

  Widget _phonePage(
    AggregatedItem person,
    List<AggregatedItem> titles,
    double aspectRatio,
  ) {
    final l10n = AppLocalizations.of(context);
    final padding = MediaQuery.paddingOf(context);
    final side = PhoneDetail.sideOf(context);
    final room = MediaQuery.sizeOf(context).width - side * 2;
    final columns = math.max(3, (room + _phoneGap) ~/ (130 + _phoneGap));
    final cardWidth = (room - _phoneGap * (columns - 1)) / columns;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: AppColorScheme.background),
        CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, padding.top + 68, side, 0),
              sliver: SliverToBoxAdapter(child: _phoneHeader(person)),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 26, side, 12),
              sliver: SliverToBoxAdapter(
                child: Text.rich(
                  TextSpan(
                    text: l10n.spotlightFilmography,
                    children: [
                      if (titles.isNotEmpty && _isCounted)
                        TextSpan(
                          text: '  ${l10n.shufflePickTitleCount(titles.length)}',
                          style: TextStyle(
                            color: PhoneDetail.faint,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                  style: TextStyle(
                    color: PhoneDetail.text,
                    fontSize: PhoneDetail.headingSize,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: PhonePillRow(
                children: [
                  for (final works in _offeredWorks)
                    PhonePill(
                      label: _worksLabel(works, l10n),
                      selected: works == _works,
                      onTap: () => _select(works),
                    ),
                ],
              ),
            ),
            if (titles.isEmpty)
              SliverToBoxAdapter(child: _emptyGrid())
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  side,
                  18,
                  side,
                  padding.bottom + 32,
                ),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: _phoneGap,
                    mainAxisSpacing: 14,
                    mainAxisExtent: MediaCard.layoutHeight(
                      context,
                      width: cardWidth,
                      aspectRatio: aspectRatio,
                      hasSubtitle: true,
                    ),
                  ),
                  itemCount: titles.length,
                  itemBuilder: (_, index) => _card(
                    titles[index],
                    index: index,
                    count: titles.length,
                    width: cardWidth,
                    aspectRatio: aspectRatio,
                  ),
                ),
              ),
          ],
        ),
        PhoneTopBar(
          trailing: _vm.supportsPersonFavorites
              ? PhonePill(
                  icon: person.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  iconColor: person.isFavorite ? const Color(0xFFFF4757) : null,
                  label: l10n.favorite,
                  onTap: () => unawaited(_vm.toggleFavorite()),
                )
              : null,
        ),
      ],
    );
  }

  Widget _phoneHeader(AggregatedItem person) {
    final l10n = AppLocalizations.of(context);
    final badges = _badgesOf(person);
    final bio = _bioOf(person);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 18,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _portrait(person, width: 118, radius: 14),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: PhoneDetail.text,
                      fontSize: 27,
                      height: 1.12,
                      letterSpacing: -0.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [for (final badge in badges) _phoneBadge(badge)],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (bio == null)
          Text(
            l10n.personNoBiography,
            style: TextStyle(color: PhoneDetail.faint, fontSize: 14.5),
          )
        else
          PhoneSynopsis(text: bio, maxLines: 3),
      ],
    );
  }

  Widget _phoneBadge(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
    decoration: BoxDecoration(
      color: PhoneDetail.text.withValues(alpha: 0.08),
      border: Border.all(color: PhoneDetail.hairline),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: PhoneDetail.text,
        fontSize: 13.5,
        height: 1.25,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  List<String> _badgesOf(AggregatedItem person) => personBadges(
    person,
    AppLocalizations.of(context),
    locale: Localizations.localeOf(context).toString(),
  );

  String? _bioOf(AggregatedItem person) => personBiography(
    detailBiography(person, DetailSectionVisibility.of(widget.prefs)),
  );

  /// A list cut short would give the wrong number.
  bool get _isCounted => _works == _Works.guest
      ? _vm.filmographyEpisodesComplete
      : _vm.filmographyComplete;

  /// The buttons that have something to show, and the one that's picked.
  Iterable<_Works> get _offeredWorks => _Works.values.where(
    (works) =>
        works == _Works.all || works == _works || _titlesOf(works).isNotEmpty,
  );

  static String _worksLabel(_Works works, AppLocalizations l10n) =>
      switch (works) {
        _Works.all => l10n.all,
        _Works.movies => l10n.movies,
        _Works.shows => l10n.personShows,
        _Works.guest => l10n.guestAppearances,
      };

  Widget _emptyGrid() => SizedBox(
    height: tvPx(300),
    child: Center(
      child: _vm.filmographyAnswered
          ? Text(
              AppLocalizations.of(context).noItemsFound,
              style: TextStyle(
                color: AppColorScheme.onSurface.withValues(alpha: 0.6),
              ),
            )
          : const SizedBox.square(dimension: 40, child: EmbxSpinner()),
    ),
  );

  Widget _header(AggregatedItem person) {
    final l10n = AppLocalizations.of(context);
    final onSurface = AppColorScheme.onSurface;
    final badges = _badgesOf(person);
    final bio = _bioOf(person);
    final bioStyle = TextStyle(
      color: onSurface.withValues(alpha: 0.6),
      fontSize: tvPx(30),
      height: 40 / 30,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _portrait(person, width: tvPx(300), radius: tvPx(12)),
        SizedBox(width: tvPx(48)),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: tvPx(10)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: onSurface,
                    fontSize: tvPx(72),
                    height: 80 / 72,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (badges.isNotEmpty) ...[
                  SizedBox(height: tvPx(14)),
                  Wrap(
                    spacing: tvPx(12),
                    runSpacing: tvPx(8),
                    children: [for (final badge in badges) _badge(badge)],
                  ),
                ],
                SizedBox(height: tvPx(20)),
                if (bio == null)
                  Text(
                    l10n.personNoBiography,
                    style: bioStyle.copyWith(
                      color: onSurface.withValues(alpha: 0.48),
                    ),
                  )
                else
                  // The text lines up with the name; its highlight grows
                  // around it.
                  Transform.translate(
                    offset: const Offset(-EmbxSynopsis.inset, 0),
                    child: SizedBox(
                      width: tvPx(1260) + EmbxSynopsis.inset * 2,
                      child: EmbxSynopsis(
                        preview: bio,
                        fullText: bio,
                        dialogTitle: person.name,
                        maxLines: 7,
                        focusNode: _bioFocus,
                        onFocusableChanged: (focusable) {
                          if (mounted && focusable != _bioFocusable) {
                            setState(() => _bioFocusable = focusable);
                          }
                        },
                        onArrowDown: _nodeOf(_works).requestFocus,
                        style: bioStyle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _portrait(
    AggregatedItem person, {
    required double width,
    required double radius,
  }) {
    final tag = person.primaryImageTag;
    final initials = Center(
      child: Text(
        personInitials(person.name),
        style: TextStyle(
          color: AppColorScheme.onSurface.withValues(alpha: 0.6),
          fontSize: width * 0.28,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    return Container(
      width: width,
      height: width * 1.5,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColorScheme.onSurface.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: tag == null
          ? initials
          : OfflineAwareImage(
              imageUrl: _vm.imageApi.getPrimaryImageUrl(
                person.id,
                maxWidth: artworkRequestWidth(
                  width,
                  MediaQuery.devicePixelRatioOf(context),
                  ArtworkShape.poster,
                ),
                tag: tag,
              ),
              fit: BoxFit.cover,
              priority: ImageFetchPriority.high,
              errorWidget: (_, _, _) => initials,
            ),
    );
  }

  Widget _badge(String text) => Container(
    padding: EdgeInsets.symmetric(horizontal: tvPx(20), vertical: tvPx(8)),
    decoration: BoxDecoration(
      color: AppColorScheme.onSurface.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: AppColorScheme.onSurface.withValues(alpha: 0.85),
        fontSize: tvPx(28),
        height: 1.1,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  Widget _filmographyHeader(AggregatedItem person, int count) {
    final l10n = AppLocalizations.of(context);
    final onSurface = AppColorScheme.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              l10n.spotlightFilmography,
              style: TextStyle(
                color: onSurface,
                fontSize: tvPx(38),
                height: 1.2,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (count > 0 && _isCounted) ...[
              SizedBox(width: tvPx(22)),
              Text(
                l10n.shufflePickTitleCount(count),
                style: TextStyle(
                  color: onSurface.withValues(alpha: 0.6),
                  fontSize: tvPx(28),
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: tvPx(16)),
        FocusTraversalGroup(
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Row(
                    spacing: tvPx(16),
                    children: [
                      for (final works in _offeredWorks)
                        LibraryBkPill(
                          focusNode: _nodeOf(works),
                          label: _worksLabel(works, l10n),
                          selected: works == _works,
                          onTap: () => _select(works),
                          onFocused: () => _scrollTo(0),
                          onUp: _focusBio,
                          onDown: () => _enterGrid(count),
                        ),
                    ],
                  ),
                ),
              ),
              if (_vm.supportsPersonFavorites) ...[
                SizedBox(width: tvPx(16)),
                LibraryBkPill(
                  focusNode: _favoriteFocus,
                  icon: person.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  label: l10n.favorite,
                  active: person.isFavorite,
                  onTap: () => unawaited(_vm.toggleFavorite()),
                  onFocused: () => _scrollTo(0),
                  onUp: _focusBio,
                  onDown: () => _enterGrid(count),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _focusBio() {
    if (_bioFocusable) _bioFocus.requestFocus();
  }

  Widget _card(
    AggregatedItem title, {
    required int index,
    required int count,
    required double width,
    required double aspectRatio,
  }) {
    final labels = filmographyLabels(title);
    return MediaCard(
      key: ValueKey(title.id),
      posterBadgeItemId: title.id,
      title: labels.title,
      subtitle: labels.subtitle,
      imageUrl: _posterUrl(title, width),
      width: width,
      aspectRatio: aspectRatio,
      focusColor: Color(
        widget.prefs.get(UserPreferences.focusColor).colorValue,
      ),
      cardFocusExpansion: detailCardFocusExpansion,
      focusNode: getGridItemFocusNode(index, prefix: 'person_title'),
      item: title,
      isPlayed: title.isPlayed,
      isFavorite: title.isFavorite,
      unplayedCount: title.unplayedItemCount,
      playedPercentage: title.playedPercentage,
      watchedBehavior: widget.prefs.get(
        UserPreferences.watchedIndicatorBehavior,
      ),
      itemType: title.type,
      onFocus: () => _reveal(index),
      onKeyEvent: (_, event) {
        final played = onCardPlayKey(context, title, event);
        return played != KeyEventResult.ignored
            ? played
            : _onCardKey(index, count, event);
      },
      onTap: () => _open(title),
      onLongPress: () => showContextMenu(context, title),
    );
  }

  /// A guest episode shows its show's poster, like the titles around it.
  String? _posterUrl(AggregatedItem title, double width) {
    final showTag = title.type == 'Episode' ? title.seriesPrimaryImageTag : null;
    final showId = title.seriesId;
    final (id, tag) = showTag != null && showId != null
        ? (showId, showTag)
        : (title.id, title.primaryImageTag);
    if (tag == null) return null;
    return _vm.imageApi.getPrimaryImageUrl(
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
