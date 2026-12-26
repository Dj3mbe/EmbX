
import 'package:jellyfin_preference/jellyfin_preference.dart';
import '../data/models/aggregated_item.dart';
import '../preference/detail_section_layout.dart';
import '../preference/user_preferences.dart';

final _htmlTag = RegExp(r'<\/?[a-z0-9]*\b[^>]*>', caseSensitive: false);
final _htmlEntity = RegExp(
  r'&(#x?[0-9a-f]+|[a-z][a-z0-9]*);',
  caseSensitive: false,
);

const _namedEntities = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
};

/// Strips HTML tags and decodes named and numeric entities to their
/// characters. Unknown entities are left as is rather than dropped, so real
/// text is never silently removed. Null or empty input returns an empty string.
String cleanOverview(String? input) {
  if (input == null || input.isEmpty) return '';
  final withoutTags = input.replaceAll(_htmlTag, '');
  return withoutTags.replaceAllMapped(_htmlEntity, (match) {
    final entity = match[1]!.toLowerCase();
    if (entity.startsWith('#x')) {
      final code = int.tryParse(entity.substring(2), radix: 16);
      return code == null ? match[0]! : String.fromCharCode(code);
    }
    if (entity.startsWith('#')) {
      final code = int.tryParse(entity.substring(1));
      return code == null ? match[0]! : String.fromCharCode(code);
    }
    return _namedEntities[entity] ?? match[0]!;
  });
}

/// The overview a details page shows for [item], with its markup stripped, or
/// null when it has none or the viewer hid it.
String? detailOverview(AggregatedItem item, UserPreferences prefs) {
  if (hidesMediaDescription(itemType: item.type, prefs: prefs)) {
    return null;
  }
  final overview = cleanOverview(item.overview).trim();
  return overview.isEmpty ? null : overview;
}

/// Whether [item] is an episode nobody has started, which Settings' spoiler
/// options keep covered.
bool _unwatchedEpisode(AggregatedItem item) =>
    item.type == 'Episode' &&
    !item.isPlayed &&
    (item.playedPercentage ?? 0) <= 0;

/// [detailOverview], except for an unwatched episode while Settings hides
/// their descriptions.
String? spoilerSafeOverview(AggregatedItem item, UserPreferences prefs) {
  if (hidesUnwatchedEpisodeOverview(item, prefs)) {
    return null;
  }
  return detailOverview(item, prefs);
}

/// Whether Settings hides [item]'s description: an unwatched episode with the
/// spoiler option on.
bool hidesUnwatchedEpisodeOverview(
  AggregatedItem item,
  UserPreferences prefs,
) =>
    _unwatchedEpisode(item) &&
    prefs.get(UserPreferences.hideUnwatchedEpisodeOverviews);

/// Whether Settings blurs [item]'s still: an unwatched episode with the
/// spoiler blur on.
bool hidesUnwatchedEpisodeImage(AggregatedItem item, UserPreferences prefs) =>
    _unwatchedEpisode(item) &&
    prefs.get(UserPreferences.hideUnwatchedEpisodeImages);

/// The tagline a details page shows for [item], or null when it has none or
/// the Tagline section is off.
String? detailTagline(AggregatedItem item, DetailSectionVisibility sections) {
  if (!sections.shows(DetailSection.tagline)) return null;
  final tagline = item.tagline?.trim();
  return tagline == null || tagline.isEmpty ? null : tagline;
}

/// The biography a person's page shows, with its markup stripped, or null
/// when they have none or the Biography section is off.
String? detailBiography(
  AggregatedItem item,
  DetailSectionVisibility sections,
) {
  if (!sections.shows(DetailSection.biography)) return null;
  final biography = cleanOverview(item.overview).trim();
  return biography.isEmpty ? null : biography;
}

/// Whether the plot summary is being held back from someone avoiding spoilers
/// or opting out of descriptions on video detail pages. Kids Mode hides it on
/// every video page, and never on other pages.
bool hidesMediaDescription({
  required String? itemType,
  UserPreferences? prefs,
  bool? hideMediaDescription,
}) {
  if (prefs == null) {
    return (hideMediaDescription ?? false) &&
        (itemType == 'Movie' || itemType == 'Episode');
  }
  final kids = prefs.get(UserPreferences.kidsModeEnabled);
  return switch (itemType) {
    'Movie' =>
      kids ||
          _resolvedHideFlag(
            prefs,
            UserPreferences.hideDetailsMediaDescriptionMovie,
          ),
    'Series' =>
      kids || prefs.get(UserPreferences.hideDetailsMediaDescriptionShow),
    'Season' =>
      kids || prefs.get(UserPreferences.hideDetailsMediaDescriptionSeason),
    'Episode' =>
      kids ||
          _resolvedHideFlag(
            prefs,
            UserPreferences.hideDetailsMediaDescriptionEpisode,
          ),
    'BoxSet' =>
      kids || prefs.get(UserPreferences.hideDetailsMediaDescriptionBoxSet),
    _ => false,
  };
}

bool _resolvedHideFlag(UserPreferences prefs, Preference<bool> pref) =>
    prefs.containsPreference(pref)
        ? prefs.get(pref)
        : prefs.get(UserPreferences.hideDetailsMediaDescription);
