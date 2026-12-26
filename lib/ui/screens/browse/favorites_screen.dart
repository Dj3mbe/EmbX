import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import 'library_browse_screen.dart';

/// The kinds of favorite, one tab each. Movies also holds favorite videos and
/// collections and Series holds seasons, so no favorite is left without a tab.
enum FavoritesTab {
  movies(['Movie', 'Video', 'MusicVideo', 'BoxSet']),
  series(['Series', 'Season']),
  episodes(['Episode']),
  people(['Person']);

  const FavoritesTab(this.itemTypes);

  final List<String> itemTypes;

  String label(AppLocalizations l10n) => switch (this) {
    movies => l10n.movies,
    series => l10n.series,
    episodes => l10n.episodes,
    people => l10n.people,
  };
}

/// Favorites: the library page over favorites only, with a tab per kind.
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) => const LibraryBrowseScreen(
    libraryId: '',
    favoritesOnly: true,
    favoriteTabs: true,
  );
}
