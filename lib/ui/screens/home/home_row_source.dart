import 'package:flutter/foundation.dart';
import 'package:server_core/server_core.dart';

import '../../../data/models/aggregated_item.dart';
import '../../../data/models/home_row.dart';

/// How many titles an Explore all page asks for of Continue Watching and Next
/// Up, and of a library's recent titles, which cost the server more to list.
const fullPlaybackRow = 100;
const fullRecentRow = 60;

/// The row an Explore all page opens on, and where its titles come from.
typedef HomeRowPageArgs = ({HomeRow row, HomeRowSource source});

/// The rows a [HomeRowList] draws.
abstract interface class HomeRowSource implements Listenable {
  List<HomeRow> get rows;
  bool get isLoading;

  Future<void> refresh({
    bool preserveExisting = true,
    bool newMediaBar = false,
  });
  Future<void> loadMoreForRow(int rowIndex);

  /// Everything [row] stands for, for its Explore all page.
  Future<List<AggregatedItem>> loadFullRow(HomeRow row);
  ImageApi imageApiForServer(String serverId);

  /// Rows held back until the list scrolls near them.
  bool get hasDeferredSections;
  void loadSectionsNear(Iterable<HomeRow> nearRows);
}
