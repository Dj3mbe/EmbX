import '../../../../l10n/app_localizations.dart';

/// The tabs a Marquee page can have. [movies], [shows] and [musicVideos]
/// are a person's.
enum MarqueeTab {
  main,
  people,
  extras,
  movies,
  shows,
  musicVideos,
  similar,
  details,
}

/// The tabs Marquee offers for an item of [type], in order. The cast and
/// crew sit on the first tab, except on a collection, whose first tab holds
/// its films.
List<MarqueeTab> marqueeTabsFor(String? type) => switch (type) {
    // A season or an episode opened to play stays its own page rather than
    // its show's, so it gets a title's tabs.
    'Movie' || 'Video' || 'MusicVideo' || 'Season' || 'Episode' => const [
      MarqueeTab.main,
      MarqueeTab.extras,
      MarqueeTab.similar,
      MarqueeTab.details,
    ],
    'BoxSet' => const [MarqueeTab.main, MarqueeTab.people, MarqueeTab.details],
    'Playlist' => const [MarqueeTab.main, MarqueeTab.details],
    // Music videos only show when there are some.
    'Person' => const [
      MarqueeTab.main,
      MarqueeTab.movies,
      MarqueeTab.shows,
      MarqueeTab.musicVideos,
      MarqueeTab.details,
    ],
    // Anything else has its first tab only.
    _ => const [MarqueeTab.main],
  };

/// One part of a tab: whether the viewer left it on, and whether it has
/// anything to show right now.
typedef MarqueeTabPart = ({bool on, bool has});

/// The tabs to show out of [tabs]. The first one always shows. Another shows
/// once one of its parts that is on has content, and keeps showing after
/// that even if the content goes, so tabs never jump about; it goes only
/// when every part is switched off. [seen] remembers the tabs that had
/// content and is updated here.
List<MarqueeTab> marqueeVisibleTabs(
  List<MarqueeTab> tabs,
  Map<MarqueeTab, List<MarqueeTabPart>> parts,
  Set<MarqueeTab> seen,
) {
  final out = <MarqueeTab>[];
  for (final tab in tabs) {
    if (tab == tabs.first) {
      out.add(tab);
      continue;
    }
    final own = parts[tab] ?? const [];
    if (own.any((p) => p.on && p.has)) seen.add(tab);
    if (own.any((p) => p.on) && seen.contains(tab)) out.add(tab);
  }
  return out;
}

/// The tab's label. The first one names what the page is about.
String marqueeTabLabel(MarqueeTab tab, String? type, AppLocalizations l10n) =>
    switch (tab) {
      MarqueeTab.main => switch (type) {
        'Movie' => l10n.movie,
        'Video' || 'MusicVideo' => l10n.video,
        'Series' => l10n.series,
        'BoxSet' => l10n.collection,
        'Playlist' => l10n.playlist,
        'Person' => l10n.marqueePerson,
        _ => l10n.overview,
      },
      MarqueeTab.movies => l10n.movies,
      MarqueeTab.shows => l10n.series,
      MarqueeTab.musicVideos => l10n.musicVideos,
      MarqueeTab.people => l10n.castAndCrew,
      MarqueeTab.extras => l10n.extras,
      MarqueeTab.similar => l10n.similar,
      MarqueeTab.details => l10n.details,
    };
