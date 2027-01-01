import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:embx_design/embx_design.dart';

import '../../../data/viewmodels/library_browse_view_model.dart';
import '../../../l10n/app_localizations.dart';
import '../../../preference/library_page_layout.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/platform_detection.dart';
import '../../../util/tv_ui_scale.dart';
import '../../theme/focus_foreground.dart';
import '../../util/error_message.dart';
import '../../widgets/overlay_sheet.dart';
import '../../widgets/pc_pointed.dart';

// BK's library Sort and Filter controls on TV (TvLibraryBrowseControls.kt):
// pills above the grid, a sort panel that flips the direction when the
// current sort is picked again, and a filter panel that goes from the list
// of filters to one filter's values. BK's dp are 1.2 EmbX px.

const _secondaryText = Color(0x99EDEDED);
/// Where a library page's pills start from the left.
const libraryPageInset = 60.0;

const _panelTop = Color(0xFF1D1F24);
const _panelBottom = Color(0xFF17181B);

/// The name BK gives a sort in the panel and on the pill.
String bkSortLabel(LibrarySortBy sort, AppLocalizations l10n) =>
    switch (sort) {
      LibrarySortBy.name => l10n.sortTitle,
      LibrarySortBy.dateAdded => l10n.librarySortDateAdded,
      LibrarySortBy.dateEpisodeAdded => l10n.sortLatestEpisodeAdded,
      LibrarySortBy.latestEpisodeAirDate => l10n.sortLatestEpisodeAirDate,
      LibrarySortBy.premiereDate => l10n.releaseDateLabel,
      LibrarySortBy.year => l10n.musicSortYear,
      LibrarySortBy.rating => l10n.sortContentRating,
      LibrarySortBy.runtime => l10n.sortDuration,
      LibrarySortBy.communityRating => l10n.communityRating,
      LibrarySortBy.criticRating => l10n.playlistSortCriticRating,
      LibrarySortBy.resolution => l10n.resolution,
      LibrarySortBy.bitrate => l10n.bitrate,
      LibrarySortBy.datePlayed => l10n.playlistSortLastPlayed,
      LibrarySortBy.playCount => l10n.sortPlays,
      _ => sort.displayName,
    };

enum _DirectionStyle { alphabetical, chronological, length, magnitude, count }

_DirectionStyle _directionStyle(LibrarySortBy sort) => switch (sort) {
  LibrarySortBy.dateAdded ||
  LibrarySortBy.dateEpisodeAdded ||
  LibrarySortBy.latestEpisodeAirDate ||
  LibrarySortBy.premiereDate ||
  LibrarySortBy.year ||
  LibrarySortBy.datePlayed => _DirectionStyle.chronological,
  LibrarySortBy.runtime => _DirectionStyle.length,
  LibrarySortBy.communityRating ||
  LibrarySortBy.criticRating ||
  LibrarySortBy.myRating ||
  LibrarySortBy.resolution ||
  LibrarySortBy.bitrate => _DirectionStyle.magnitude,
  LibrarySortBy.playCount => _DirectionStyle.count,
  _ => _DirectionStyle.alphabetical,
};

/// The way a sort starts when it's picked: names and content ratings from
/// the top of the alphabet, everything else biggest or newest first.
SortDirection bkDefaultDirection(LibrarySortBy sort) =>
    _directionStyle(sort) == _DirectionStyle.alphabetical
    ? SortDirection.ascending
    : SortDirection.descending;

String bkDirectionLabel(
  LibrarySortBy sort,
  SortDirection direction,
  AppLocalizations l10n,
) {
  final up = direction == SortDirection.ascending;
  return switch (_directionStyle(sort)) {
    _DirectionStyle.alphabetical => up ? l10n.sortAToZ : l10n.sortZToA,
    _DirectionStyle.chronological => up ? l10n.sortOldest : l10n.sortNewest,
    _DirectionStyle.length => up ? l10n.sortShortest : l10n.sortLongest,
    _DirectionStyle.magnitude => up ? l10n.sortLowest : l10n.sortHighest,
    _DirectionStyle.count => up ? l10n.sortFewest : l10n.sortMost,
  };
}

// ============================================================================
// Control row
// ============================================================================

/// The Sort and Filter pills over the grid, with Clear filters while any are
/// on, and Group by where the library can group.
class LibraryBkControls extends StatelessWidget {
  const LibraryBkControls({
    super.key,
    required this.vm,
    required this.firstFocusNode,
    required this.onSort,
    required this.onFilter,
    required this.onClearFilters,
    this.onShuffle,
    required this.onUp,
    required this.onDown,
  });

  final LibraryBrowseViewModel vm;
  final FocusNode firstFocusNode;
  final VoidCallback onSort;
  final VoidCallback onFilter;
  final VoidCallback onClearFilters;

  /// Null where there is nothing to shuffle, which hides the pill.
  final VoidCallback? onShuffle;
  final VoidCallback onUp;
  final VoidCallback onDown;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final filterCount = vm.filterDraft.activeCount;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        LibraryBkPill(
          focusNode: firstFocusNode,
          icon: Icons.swap_vert,
          label: l10n.librarySortPill(bkSortLabel(vm.sortBy, l10n)),
          trailing: bkDirectionLabel(vm.sortBy, vm.sortDirection, l10n),
          onTap: onSort,
          onUp: onUp,
          onDown: onDown,
        ),
        const SizedBox(width: 9.6),
        LibraryBkPill(
          icon: Icons.filter_list,
          label: l10n.libraryFilter,
          count: filterCount,
          active: filterCount > 0,
          onTap: onFilter,
          onUp: onUp,
          onDown: onDown,
        ),
        if (onShuffle case final onShuffle?) ...[
          const SizedBox(width: 9.6),
          LibraryBkPill(
            icon: Icons.shuffle,
            label: l10n.shuffle,
            onTap: onShuffle,
            onUp: onUp,
            onDown: onDown,
          ),
        ],
        if (filterCount > 0) ...[
          const SizedBox(width: 9.6),
          LibraryBkPill(
            icon: Icons.cancel_outlined,
            label: l10n.libraryClearFilters,
            onTap: () {
              // The pill goes away with the filters, so focus moves first.
              firstFocusNode.requestFocus();
              onClearFilters();
            },
            onUp: onUp,
            onDown: onDown,
          ),
        ],
      ],
    );
  }
}

/// The pages of a library, the open one filled.
class LibraryPageButtons extends StatelessWidget {
  const LibraryPageButtons({
    super.key,
    required this.open,
    this.openFocusNode,
    required this.onOpen,
    required this.onUp,
    required this.onDown,
  });

  final LibraryPageView open;
  final FocusNode? openFocusNode;
  final ValueChanged<LibraryPageView> onOpen;
  final VoidCallback onUp;
  final VoidCallback onDown;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 9.6,
      children: [
        for (final view in LibraryPageView.values)
          LibraryBkPill(
            focusNode: view == open ? openFocusNode : null,
            label: switch (view) {
              LibraryPageView.recommended => l10n.libraryRecommended,
              LibraryPageView.browse => l10n.browse,
            },
            selected: view == open,
            onTap: () => onOpen(view),
            onUp: onUp,
            onDown: onDown,
          ),
      ],
    );
  }
}

/// A library page the server gave nothing for: why, and a pill to ask again.
class LibraryLoadFailed extends StatelessWidget {
  const LibraryLoadFailed({
    super.key,
    required this.error,
    required this.retryFocusNode,
    required this.onRetry,
    required this.onUp,
    this.onRight,
  });

  final Object error;
  final FocusNode retryFocusNode;
  final VoidCallback onRetry;
  final VoidCallback onUp;
  final VoidCallback? onRight;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            describeError(error, l10n),
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: tvPx(44)),
          ),
          SizedBox(height: tvPx(40)),
          LibraryBkPill(
            focusNode: retryFocusNode,
            icon: Icons.refresh,
            label: l10n.retry,
            onTap: onRetry,
            onRight: onRight,
            onUp: onUp,
            onDown: () {},
          ),
          SizedBox(height: tvPx(120)),
        ],
      ),
    );
  }
}

/// One of BK's pills over a library grid. Up and Down leave the row.
class LibraryBkPill extends StatefulWidget {
  const LibraryBkPill({
    super.key,
    this.focusNode,
    this.icon,
    required this.label,
    this.trailing,
    this.count = 0,
    this.active = false,
    this.selected = false,
    required this.onTap,
    this.onFocused,
    this.onRight,
    required this.onUp,
    required this.onDown,
  });

  final FocusNode? focusNode;
  final IconData? icon;
  final String label;
  final String? trailing;
  final int count;
  final bool active;

  /// Filled in the Selected colour, for the page that's open.
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onFocused;

  /// Where Right goes when nothing sits beside the pill for it to find.
  final VoidCallback? onRight;
  final VoidCallback onUp;
  final VoidCallback onDown;

  @override
  State<LibraryBkPill> createState() => _LibraryBkPillState();
}

class _LibraryBkPillState extends State<LibraryBkPill> {
  bool _focused = false;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (isActivateKey(event)) {
      widget.onTap();
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      widget.onUp();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      widget.onDown();
      return KeyEventResult.handled;
    }
    final onRight = widget.onRight;
    if (onRight != null && event.logicalKey == LogicalKeyboardKey.arrowRight) {
      onRight();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) {
    final fill = lit
        ? AppColorScheme.buttonFocused
        : widget.selected
        ? AppColorScheme.selectedFill
        : Colors.white.withValues(alpha: widget.active ? 0.22 : 0.08);
    final ink = lit
        ? readableOnFocusFill(fill)
        : widget.selected
        ? AppColorScheme.selectedContent
        : Colors.white;
    const text = TextStyle(fontSize: 16.8, height: 21.6 / 16.8);
    final trailing = widget.trailing;
    return Focus(
      focusNode: widget.focusNode,
      onFocusChange: (focused) {
        setState(() => _focused = focused);
        if (focused) widget.onFocused?.call();
      },
      onKeyEvent: _onKey,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: lit ? 1.04 : 1,
          duration: const Duration(milliseconds: 120),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9.6),
            decoration: BoxDecoration(
              color: fill,
              gradient: widget.selected && !_focused
                  ? AppColorScheme.selectedShine
                  : null,
              borderRadius: BorderRadius.circular(999),
            ),
            // Over the pill: in the decoration its width would add to the
            // pill's, moving the grid as focus comes and goes.
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: AccentRing.all(
                color: lit
                    ? AppColorScheme.accent
                    : Colors.white.withValues(alpha: 0.06),
                width: lit ? 2.4 : 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: 19.2, color: ink),
                  const SizedBox(width: 7.2),
                ],
                Text(
                  widget.label,
                  maxLines: 1,
                  style: text.copyWith(color: ink, fontWeight: FontWeight.w500),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 7.2),
                  Text(
                    trailing,
                    maxLines: 1,
                    style: text.copyWith(
                      fontWeight: FontWeight.w500,
                      color: lit
                          ? ink.withValues(alpha: 0.75)
                          : _secondaryText,
                    ),
                  ),
                ],
                if (widget.count > 0) ...[
                  const SizedBox(width: 7.2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7.2,
                      vertical: 1.2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${widget.count}',
                      style: text.copyWith(
                        color: ink,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// Sort panel
// ============================================================================

/// The sort list. Picking the current sort flips its direction; another sort
/// starts in its own direction. Either one closes the panel.
Future<void> showLibrarySortPanel(
  BuildContext context,
  LibraryBrowseViewModel vm,
) => showFocusRestoringDialog<void>(
  context: context,
  useRootNavigator: false,
  barrierColor: Colors.black.withValues(alpha: 0.55),
  builder: (_) => _SortPanel(vm: vm),
);

class _SortPanel extends StatelessWidget {
  const _SortPanel({required this.vm});

  final LibraryBrowseViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = vm.sortOptions;
    final current = options.contains(vm.sortBy) ? vm.sortBy : options.first;
    return Center(
      child: Padding(
        // A series library lists more sorts than a TV holds, so the panel
        // stops short of the edges and scrolls with focus.
        padding: EdgeInsets.symmetric(
          vertical: PlatformDetection.isTV ? 57.6 : 16,
        ),
        child: _PanelChrome(
          width: 312,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PanelHeader(
                  l10n.sortBy.toUpperCase(),
                  padding: const EdgeInsets.fromLTRB(12, 4.8, 0, 7.2),
                ),
                for (final option in options)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2.4),
                    child: _PanelRow(
                      autofocus: option == current,
                      onTap: () {
                        Navigator.of(context).pop();
                        unawaited(
                          vm.pickSort(option, bkDefaultDirection(option)),
                        );
                      },
                      builder: (ink) => [
                        Icon(
                          Icons.check,
                          size: 18,
                          color: option == vm.sortBy
                              ? ink
                              : Colors.transparent,
                        ),
                        Expanded(
                          child: Text(
                            bkSortLabel(option, l10n),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _rowText.copyWith(color: ink),
                          ),
                        ),
                        if (option == vm.sortBy) ...[
                          Text(
                            bkDirectionLabel(option, vm.sortDirection, l10n),
                            style: _rowText.copyWith(
                              color: ink.withValues(alpha: 0.6),
                            ),
                          ),
                          Icon(
                            vm.sortDirection == SortDirection.ascending
                                ? Icons.arrow_upward
                                : Icons.arrow_downward,
                            size: 15.6,
                            color: ink,
                          ),
                        ],
                      ],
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

/// The poster sizes, picked and applied at once.
Future<void> showLibraryPosterSizePanel(
  BuildContext context, {
  required String title,
  required PosterSize selected,
  required String Function(PosterSize size) labelFor,
  required ValueChanged<PosterSize> onPick,
}) => showFocusRestoringDialog<void>(
  context: context,
  useRootNavigator: false,
  barrierColor: Colors.black.withValues(alpha: 0.55),
  builder: (dialogContext) => Center(
    child: _PanelChrome(
      width: 312,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PanelHeader(
              title.toUpperCase(),
              padding: const EdgeInsets.fromLTRB(12, 4.8, 0, 7.2),
            ),
            for (final size in PosterSize.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 2.4),
                child: _PanelRow(
                  autofocus: size == selected,
                  onTap: () {
                    Navigator.of(dialogContext).pop();
                    onPick(size);
                  },
                  builder: (ink) => [
                    Icon(
                      Icons.check,
                      size: 18,
                      color: size == selected ? ink : Colors.transparent,
                    ),
                    Text(labelFor(size), style: _rowText.copyWith(color: ink)),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  ),
);

// ============================================================================
// Filter panel
// ============================================================================

/// The filter list, then one filter's values. Changes are kept until the
/// panel closes (Done, Back from the list, or outside it) and then load in
/// one go. [onPosterSize] opens the poster size choice after the panel
/// closes.
Future<void> showLibraryFilterPanel(
  BuildContext context,
  LibraryBrowseViewModel vm, {
  required String posterSizeLabel,
  required VoidCallback onPosterSize,
}) => showFocusRestoringDialog<void>(
  context: context,
  useRootNavigator: false,
  barrierColor: Colors.black.withValues(alpha: 0.55),
  builder: (_) => _FilterPanel(
    vm: vm,
    posterSizeLabel: posterSizeLabel,
    onPosterSize: onPosterSize,
  ),
);

/// One filter: its values and how picking one changes the draft. A single
/// filter holds one value at a time, and picking it again clears it.
class _Facet {
  const _Facet({
    required this.title,
    required this.values,
    required this.isSelected,
    required this.toggle,
    required this.clear,
  });

  final String title;

  /// (value, label) pairs.
  final List<(String, String)> values;
  final bool Function(LibraryFilterDraft draft, String value) isSelected;
  final void Function(LibraryFilterDraft draft, String value) toggle;
  final void Function(LibraryFilterDraft draft) clear;

  int selectedCount(LibraryFilterDraft draft) =>
      values.where((v) => isSelected(draft, v.$1)).length;

  String summary(LibraryFilterDraft draft, AppLocalizations l10n) {
    final picked = values.where((v) => isSelected(draft, v.$1)).toList();
    if (picked.isEmpty) return l10n.any;
    if (picked.length == 1) return picked.single.$2;
    return l10n.itemsSelected(picked.length);
  }

  static _Facet multi(
    String title,
    List<(String, String)> values,
    Set<String> Function(LibraryFilterDraft draft) set,
  ) => _Facet(
    title: title,
    values: values,
    isSelected: (draft, value) => set(draft).contains(value),
    toggle: (draft, value) {
      final values = set(draft);
      if (!values.remove(value)) values.add(value);
    },
    clear: (draft) => set(draft).clear(),
  );

  static _Facet multiEnum<E extends Enum>(
    String title,
    List<(E, String)> options,
    Set<E> Function(LibraryFilterDraft draft) set,
  ) {
    E find(String name) => options.firstWhere((o) => o.$1.name == name).$1;
    return _Facet(
      title: title,
      values: [for (final (e, label) in options) (e.name, label)],
      isSelected: (draft, value) => set(draft).contains(find(value)),
      toggle: (draft, value) {
        final values = set(draft);
        final option = find(value);
        if (!values.remove(option)) values.add(option);
      },
      clear: (draft) => set(draft).clear(),
    );
  }
}

class _FilterPanel extends StatefulWidget {
  const _FilterPanel({
    required this.vm,
    required this.posterSizeLabel,
    required this.onPosterSize,
  });

  final LibraryBrowseViewModel vm;
  final String posterSizeLabel;
  final VoidCallback onPosterSize;

  @override
  State<_FilterPanel> createState() => _FilterPanelState();
}

class _FilterPanelState extends State<_FilterPanel> {
  final _prefs = GetIt.instance<UserPreferences>();
  late final LibraryFilterDraft _draft = widget.vm.filterDraft;
  _Facet? _open;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    widget.vm.addListener(_onVmChanged);
    if (!widget.vm.isPeopleBrowse) {
      unawaited(widget.vm.ensureFacetValuesLoaded());
      unawaited(widget.vm.ensureAudioLanguagesLoaded());
    }
  }

  @override
  void dispose() {
    widget.vm.removeListener(_onVmChanged);
    for (final node in _rowNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// Rows that take focus when the panel moves between the list and a
  /// filter's values: a value list starts on its back row, and the list
  /// comes back to the filter it left.
  final _rowNodes = <String, FocusNode>{};
  static const _backRow = '__back__';

  FocusNode _node(String key) => _rowNodes.putIfAbsent(key, FocusNode.new);

  void _show(_Facet? facet) {
    final returnTo = _open?.title;
    setState(() => _open = facet);
    final target = facet == null ? returnTo : _backRow;
    if (target == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final node = _rowNodes[target];
      if (mounted && node?.context != null) node!.requestFocus();
    });
  }

  void _onVmChanged() {
    if (mounted) setState(() {});
  }

  void _close({VoidCallback? then}) {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop();
    unawaited(widget.vm.applyFilterDraft(_draft));
    then?.call();
  }

  void _back() {
    if (_open != null) {
      _show(null);
    } else {
      _close();
    }
  }

  /// BK's decades, offered whether or not the server lists its years.
  static const _decades = [2020, 2010, 2000, 1990, 1980, 1970, 1960];

  static const _ratingSteps = [8, 7, 6];

  List<_Facet> _facets(AppLocalizations l10n) {
    final vm = widget.vm;
    final facets = vm.facetValues;
    final extra = vm.supportsExtraFilters;
    Set<String> yearsIn(String decade) => {
      for (var year = 0; year < 10; year++) '${int.parse(decade) + year}',
    };
    if (vm.isPeopleBrowse) return const [];
    return [
      if (facets.genres.isNotEmpty)
        _Facet.multi(l10n.librarySortGenre, [
          for (final genre in facets.genres) (genre, genre),
        ], (d) => d.genres),
      if (vm.audioLanguageOptions case final options when options.isNotEmpty)
        _Facet.multi(l10n.audioLanguage, options, (d) => d.languages),
      _Facet(
        title: l10n.libraryFilterDecade,
        values: [for (final decade in _decades) ('$decade', '${decade}s')],
        isSelected: (d, v) => yearsIn(v).any(d.years.contains),
        toggle: (d, v) {
          final years = yearsIn(v);
          if (years.any(d.years.contains)) {
            d.years.removeAll(years);
          } else {
            d.years.addAll(years);
          }
        },
        clear: (d) => d.years.clear(),
      ),
      _Facet(
        title: l10n.libraryFilterWatchStatus,
        values: [
          (PlayedStatusFilter.unwatched.name, l10n.unwatched),
          (PlayedStatusFilter.inProgress.name, l10n.filterInProgress),
          (PlayedStatusFilter.watched.name, l10n.watched),
          if (!vm.favoritesOnly) ('favorite', l10n.favorites),
        ],
        isSelected: (d, v) =>
            v == 'favorite' ? d.favorite : d.played.name == v,
        toggle: (d, v) {
          if (v == 'favorite') {
            d.favorite = !d.favorite;
          } else {
            d.played = d.played.name == v
                ? PlayedStatusFilter.all
                : PlayedStatusFilter.values.byName(v);
          }
        },
        clear: (d) {
          d.played = PlayedStatusFilter.all;
          d.favorite = false;
        },
      ),
      // EmbX's own filters, past BK's.
      _Facet(
        title: l10n.externalRowSortRating,
        values: [for (final score in _ratingSteps) ('$score', '$score+')],
        isSelected: (d, v) => d.minRating == int.parse(v),
        toggle: (d, v) =>
            d.minRating = d.minRating == int.parse(v) ? 0 : int.parse(v),
        clear: (d) => d.minRating = 0,
      ),
      if (vm.isSeriesLibrary && extra)
        _Facet(
          title: l10n.seriesStatus,
          values: [
            (SeriesStatusFilter.continuing.name, l10n.continuing),
            (SeriesStatusFilter.ended.name, l10n.ended),
            if (vm.supportsUnreleasedSeriesFilter)
              (SeriesStatusFilter.unreleased.name, l10n.filterUnreleased),
          ],
          isSelected: (d, v) => d.series.name == v,
          toggle: (d, v) => d.series = d.series.name == v
              ? SeriesStatusFilter.all
              : SeriesStatusFilter.values.byName(v),
          clear: (d) => d.series = SeriesStatusFilter.all,
        ),
      if (facets.tags.isNotEmpty)
        _Facet.multi(l10n.tags, [
          for (final tag in facets.tags) (tag, tag),
        ], (d) => d.tags),
      if (!PlatformDetection.isTV) ..._phoneFacets(l10n),
    ];
  }

  /// The filters phones and tablets had before they took the TV's panel.
  List<_Facet> _phoneFacets(AppLocalizations l10n) {
    final vm = widget.vm;
    final ratings = vm.facetValues.officialRatings;
    final extra = vm.supportsExtraFilters;
    return [
      if (ratings.isNotEmpty)
        _Facet.multi(l10n.groupByParentalRating, [
          for (final rating in ratings) (rating, rating),
        ], (d) => d.ratings),
      if (vm.supportsVideoFilters) ...[
        _Facet.multiEnum(l10n.quality, [
          (LibraryVideoQualityFilter.sd, 'SD'),
          (LibraryVideoQualityFilter.hd, 'HD'),
          if (vm.supportsUhdFilter) (LibraryVideoQualityFilter.uhd, '4K'),
          if (extra) (LibraryVideoQualityFilter.threeD, '3D'),
        ], (d) => d.quality),
        if (extra) ...[
          _Facet.multiEnum(l10n.source, [
            for (final source in LibraryVideoSourceFilter.values)
              (source, source.displayName),
          ], (d) => d.source),
          _Facet.multiEnum(l10n.features, [
            (LibraryFeatureFilter.subtitles, l10n.subtitles),
            (LibraryFeatureFilter.trailer, l10n.filterTrailers),
            (LibraryFeatureFilter.extras, l10n.filterExtras),
            (LibraryFeatureFilter.themeSong, l10n.filterThemeSongs),
            (LibraryFeatureFilter.themeVideo, l10n.filterThemeVideos),
          ], (d) => d.features),
        ],
      ],
      if (extra)
        _Facet(
          title: l10n.personalRatingMine,
          values: [
            (LikedStatusFilter.liked.name, l10n.like),
            (LikedStatusFilter.disliked.name, l10n.dislike),
          ],
          isSelected: (d, v) => d.liked.name == v,
          toggle: (d, v) => d.liked = d.liked.name == v
              ? LikedStatusFilter.all
              : LikedStatusFilter.values.byName(v),
          clear: (d) => d.liked = LikedStatusFilter.all,
        ),
      if (vm.isGenreBrowse && vm.libraries.isNotEmpty)
        _Facet(
          title: l10n.library,
          values: [
            for (final library in vm.libraries)
              ('${library['Id']}', library['Name'] as String? ?? ''),
          ],
          isSelected: (_, v) => vm.libraryFilter == v,
          toggle: (_, v) => unawaited(
            vm.setLibraryFilter(vm.libraryFilter == v ? null : v),
          ),
          clear: (_) => unawaited(vm.setLibraryFilter(null)),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final open = _open;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Center(
        child: _PanelChrome(
          width: 432,
          height: 480,
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            // Left from a value list steps back to the list of filters.
            onKeyEvent: (_, event) {
              if (open != null &&
                  event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.arrowLeft) {
                _show(null);
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: Padding(
              padding: const EdgeInsets.all(19.2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PanelHeader(
                    (open == null ? l10n.libraryFilterBy : l10n.libraryFilter)
                        .toUpperCase(),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 3.6),
                    child: Text(
                      open?.title ?? l10n.filters,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 22.8,
                        height: 27.6 / 22.8,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Container(
                    height: 1.2,
                    margin: const EdgeInsets.symmetric(vertical: 9.6),
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(open?.title),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: open == null
                            ? _list(l10n)
                            : _values(open, l10n),
                      ),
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

  List<Widget> _list(AppLocalizations l10n) {
    final facets = _facets(l10n);
    final preserve = _prefs.get(UserPreferences.libraryPreserveBrowse);
    final canReset = !_draft.isEmpty;
    return [
      for (final (i, facet) in facets.indexed)
        _gap(
          _PanelRow(
            autofocus: i == 0,
            focusNode: _node(facet.title),
            onTap: () => _show(facet),
            builder: (ink) => [
              Text(facet.title, style: _rowText.copyWith(color: ink)),
              const Spacer(),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 168),
                child: Text(
                  facet.summary(_draft, l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _rowText.copyWith(color: ink.withValues(alpha: 0.68)),
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: ink.withValues(alpha: 0.55),
              ),
            ],
          ),
        ),
      _PanelHeader(
        l10n.homeRowOptions.toUpperCase(),
        padding: const EdgeInsets.fromLTRB(14.4, 16.8, 0, 4.8),
      ),
      _gap(
        _PanelRow(
          // With no filters to list, as for people, this row is first.
          autofocus: facets.isEmpty,
          onTap: () {
            unawaited(
              _prefs.set(UserPreferences.libraryPreserveBrowse, !preserve),
            );
            setState(() {});
          },
          builder: (ink) => [
            Icon(
              preserve ? Icons.check_box : Icons.check_box_outline_blank,
              size: 18,
              color: ink,
            ),
            Text(
              l10n.libraryPreserveFilters,
              style: _rowText.copyWith(color: ink),
            ),
          ],
        ),
      ),
      if (!PlatformDetection.isTV && widget.vm.canFolderView)
        _gap(
          _PanelRow(
            onTap: () =>
                unawaited(widget.vm.setFolderView(!widget.vm.folderView)),
            builder: (ink) => [
              Icon(
                widget.vm.folderView
                    ? Icons.check_box
                    : Icons.check_box_outline_blank,
                size: 18,
                color: ink,
              ),
              Text(
                l10n.libraryFolderView,
                style: _rowText.copyWith(color: ink),
              ),
            ],
          ),
        ),
      _gap(
        _PanelRow(
          onTap: () => _close(then: widget.onPosterSize),
          builder: (ink) => [
            Icon(Icons.photo_size_select_large, size: 18, color: ink),
            Text(l10n.posterSize, style: _rowText.copyWith(color: ink)),
            const Spacer(),
            Text(
              widget.posterSizeLabel,
              style: _rowText.copyWith(color: ink.withValues(alpha: 0.68)),
            ),
            Icon(
              Icons.chevron_right,
              size: 18,
              color: ink.withValues(alpha: 0.55),
            ),
          ],
        ),
      ),
      _gap(
        _PanelRow(
          dimmed: !canReset,
          onTap: () {
            if (!canReset) return;
            setState(() {
              final none = LibraryFilterDraft.none();
              _draft
                ..played = none.played
                ..liked = none.liked
                ..series = none.series
                ..favorite = none.favorite
                ..minRating = none.minRating;
              for (final set in <Set<Object>>[
                _draft.features,
                _draft.quality,
                _draft.source,
                _draft.genres,
                _draft.ratings,
                _draft.tags,
                _draft.years,
              ]) {
                set.clear();
              }
            });
          },
          builder: (ink) => [
            Icon(Icons.refresh, size: 18, color: ink),
            Text(l10n.libraryResetFilters, style: _rowText.copyWith(color: ink)),
          ],
        ),
      ),
      _PanelRow(
        onTap: _close,
        builder: (ink) => [
          Icon(Icons.check, size: 18, color: ink),
          Text(
            l10n.done,
            style: _rowText.copyWith(color: ink, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ];
  }

  List<Widget> _values(_Facet facet, AppLocalizations l10n) => [
    _gap(
      _PanelRow(
        focusNode: _node(_backRow),
        onTap: () => _show(null),
        builder: (ink) => [
          Icon(Icons.chevron_left, size: 18, color: ink),
          Text(l10n.libraryAllFilters, style: _rowText.copyWith(color: ink)),
        ],
      ),
    ),
    if (facet.selectedCount(_draft) > 0)
      _gap(
        _PanelRow(
          onTap: () => setState(() => facet.clear(_draft)),
          builder: (ink) => [
            Icon(Icons.cancel_outlined, size: 18, color: ink),
            Text(l10n.libraryClearFilter(facet.title), style: _rowText.copyWith(color: ink)),
          ],
        ),
      ),
    for (final (value, label) in facet.values)
      _gap(
        _PanelRow(
          onTap: () => setState(() => facet.toggle(_draft, value)),
          builder: (ink) => [
            Icon(
              facet.isSelected(_draft, value)
                  ? Icons.check_circle
                  : Icons.circle_outlined,
              size: 18,
              color: ink,
            ),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _rowText.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
  ];

  static Widget _gap(Widget row) =>
      Padding(padding: const EdgeInsets.only(bottom: 2.4), child: row);
}

// ============================================================================
// Shared pieces
// ============================================================================

const _rowText = TextStyle(fontSize: 16.8, height: 20.4 / 16.8);

/// BK's panel: a dark vertical gradient, a hairline that fades downward and a
/// soft drop shadow.
class _PanelChrome extends StatelessWidget {
  const _PanelChrome({required this.width, this.height, required this.child});

  final double width;
  final double? height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(13.2);
    final screen = MediaQuery.sizeOf(context);
    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: math.min(width, screen.width - 32),
        height: switch (height) {
          final height? => math.min(height, screen.height - 32),
          null => null,
        },
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_panelTop, _panelBottom],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.14),
            width: 0.6,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x8C000000),
              blurRadius: 24,
              offset: Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

class _PanelHeader extends StatelessWidget {
  const _PanelHeader(this.text, {this.padding = EdgeInsets.zero});

  final String text;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 16.8,
        height: 21.6 / 16.8,
        letterSpacing: 2.4,
        fontWeight: FontWeight.w600,
        color: _secondaryText,
      ),
    ),
  );
}

/// A full-width panel row: clear at rest, the theme's focus fill with an
/// Accent ring while focused.
class _PanelRow extends StatefulWidget {
  const _PanelRow({
    required this.onTap,
    required this.builder,
    this.autofocus = false,
    this.dimmed = false,
    this.focusNode,
  });

  final VoidCallback onTap;
  final FocusNode? focusNode;
  final List<Widget> Function(Color ink) builder;
  final bool autofocus;
  final bool dimmed;

  @override
  State<_PanelRow> createState() => _PanelRowState();
}

class _PanelRowState extends State<_PanelRow> {
  bool _hasFocus = false;

  /// A finger leaves no focus to follow, so a phone shows none.
  bool get _focused =>
      _hasFocus &&
      (PlatformDetection.isTV ||
          FocusManager.instance.highlightMode != FocusHighlightMode.touch);

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) {
    final fill = AppColorScheme.buttonFocused;
    final ink = lit
        ? readableOnFocusFill(fill)
        : Colors.white.withValues(alpha: widget.dimmed ? 0.45 : 1);
    final children = widget.builder(ink);
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onFocusChange: (focused) => setState(() => _hasFocus = focused),
      onKeyEvent: (_, event) {
        if (!isActivateKey(event)) return KeyEventResult.ignored;
        widget.onTap();
        return KeyEventResult.handled;
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14.4, vertical: 10.8),
          decoration: BoxDecoration(
            color: lit ? fill : Colors.transparent,
            borderRadius: BorderRadius.circular(9.6),
            border: AccentRing.all(
              color: lit ? AppColorScheme.accent : Colors.transparent,
              width: 2.4,
            ),
          ),
          child: Row(
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0 && child is! Spacer) const SizedBox(width: 9.6),
                child,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
