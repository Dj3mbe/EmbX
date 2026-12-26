import 'package:flutter/material.dart';

import '../../data/models/aggregated_library.dart';
import '../../preference/library_page_layout.dart';
import 'destinations.dart';

/// The route a library tile opens, for every entry point: home tiles, the
/// sidebar, the top toolbar and the mobile bottom nav. [browse] goes straight
/// to the grid of a library that has a Recommended page too.
String libraryRoute(
  String id,
  String? collectionType,
  String name, {
  String? serverId,
  bool browse = false,
}) => (collectionType ?? '').toLowerCase() == 'livetv'
    ? Destinations.liveTvGuide
    : Destinations.library(
        id,
        serverId: serverId,
        kind: LibraryPageLayout.offeredFor(collectionType, name)
            ? collectionType!.toLowerCase()
            : null,
        browse: browse,
      );

/// The icon for a library's type, shared by Library Order and the nav buttons.
IconData libraryIcon(AggregatedLibrary library) =>
    libraryTypeIcon(library.collectionType);

IconData libraryTypeIcon(String collectionType) =>
    switch (collectionType.toLowerCase()) {
      'movies' => Icons.movie_rounded,
      'tvshows' => Icons.tv_rounded,
      'livetv' => Icons.live_tv_rounded,
      'homevideos' || 'photos' => Icons.photo_library_rounded,
      'boxsets' => Icons.collections_bookmark_rounded,
      'playlists' => Icons.playlist_play_rounded,
      _ => Icons.video_library_rounded,
    };
