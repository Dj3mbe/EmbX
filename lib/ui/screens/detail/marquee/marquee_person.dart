import '../../../../data/models/aggregated_item.dart';
import '../../../../l10n/app_localizations.dart';
import '../person_dates.dart';

/// The episodes in [filmography] whose show the person isn't credited on as
/// a whole: their guest appearances.
List<AggregatedItem> marqueeGuestEpisodes(List<AggregatedItem> filmography) {
  final shows = {
    for (final i in filmography)
      if (i.type == 'Series') i.id,
  };
  return [
    for (final i in filmography)
      if (i.type == 'Episode' && !shows.contains(i.seriesId)) i,
  ];
}

/// The line under a person's name: born, died or age, birthplace. Null with
/// none of them.
String? marqueePersonLine(
  AggregatedItem person,
  AppLocalizations l10n, {
  required String locale,
  required bool birthplace,
  DateTime? now,
}) {
  final place = birthplace
      ? person.productionLocations.firstOrNull?.trim()
      : null;
  final parts = [
    ...personDateParts(person, l10n, locale: locale, now: now),
    if (place != null && place.isNotEmpty) place,
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Under a title on a person's page: their role in it and its year
/// ("Walter White · 2008"). Null with neither.
String? marqueeRoleLine(AggregatedItem title) {
  final role = title.personRole?.trim();
  final parts = [
    if (role != null && role.isNotEmpty) role,
    if (title.productionYear case final year?) '$year',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Whether [item] isn't out yet, so its kicker says "Coming soon".
bool marqueeComingSoon(AggregatedItem item, {DateTime? now}) {
  final date = item.premiereDate;
  return date != null && date.isAfter(now ?? DateTime.now());
}
