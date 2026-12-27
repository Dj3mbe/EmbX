import 'package:server_core/server_core.dart';

import 'aggregated_item.dart';

enum HomeRowType {
  resume,
  nextUp,
  latestMedia,
  recentlyReleased,
  favorites,
  collections,
  genres,
  studios,
  libraryTiles,
  libraryTilesSmall,
  playlists,
  liveTv,
  liveTvOnNow,
  activeRecordings,
  mediaBar,
  pluginDynamic,
  liveTvFavorites,
}

/// The most cards a row with a full page draws, as BK's rows do. The rest are
/// behind its Explore all card.
const homeRowMaxItems = 20;

class HomeRow {
  final String id;
  final String title;
  final String? subtitle;
  final List<AggregatedItem> items;
  final HomeRowType rowType;
  final bool isLoading;
  final int totalCount;
  final bool isAudio;

  /// Takes All rows' look whatever its own row settings say, as Seerr
  /// Discover's rows do.
  final bool followsAllRows;

  const HomeRow({
    required this.id,
    required this.title,
    this.subtitle,
    this.items = const [],
    required this.rowType,
    this.isLoading = false,
    this.totalCount = 0,
    this.isAudio = false,
    this.followsAllRows = false,
  });

  HomeRow copyWith({
    String? id,
    String? title,
    String? subtitle,
    List<AggregatedItem>? items,
    HomeRowType? rowType,
    bool? isLoading,
    int? totalCount,
    bool? isAudio,
    bool? followsAllRows,
  }) =>
      HomeRow(
        id: id ?? this.id,
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        items: items ?? this.items,
        rowType: rowType ?? this.rowType,
        isLoading: isLoading ?? this.isLoading,
        totalCount: totalCount ?? this.totalCount,
        isAudio: isAudio ?? this.isAudio,
        followsAllRows: followsAllRows ?? this.followsAllRows,
      );

  bool get isEmpty => items.isEmpty && !isLoading;
  bool get hasMore => items.length < totalCount;
}
