import 'package:flutter/widgets.dart' show StringCharacters;

import '../../../data/models/aggregated_item.dart';
import '../../../l10n/app_localizations.dart';
import '../../../util/date_format_util.dart';

/// A person's dates for the line under their name: when they were born,
/// then when they died or else how old they are. Empty with neither date.
List<String> personDateParts(
  AggregatedItem person,
  AppLocalizations l10n, {
  required String locale,
  DateTime? now,
}) {
  String format(DateTime d) => formatMediumDate(d, locale: locale);
  final birth = person.premiereDate;
  final death = person.endDate;
  final age = birth == null || death != null
      ? null
      : _ageAt(birth, now ?? DateTime.now());
  return [
    if (birth != null) l10n.born(format(birth)),
    if (death != null) l10n.died(format(death)),
    if (age != null && age > 0) l10n.age(age),
  ];
}

/// Whole years from [birth] to [at].
int _ageAt(DateTime birth, DateTime at) {
  var age = at.year - birth.year;
  if (at.month < birth.month ||
      (at.month == birth.month && at.day < birth.day)) {
    age--;
  }
  return age;
}

/// BK's badges under a person's name: when they were born, how old they are or
/// when they died and at what age, and where they are from.
List<String> personBadges(
  AggregatedItem person,
  AppLocalizations l10n, {
  required String locale,
  DateTime? now,
}) {
  String format(DateTime d) => formatMediumDate(d, locale: locale);
  final birth = person.premiereDate;
  final death = person.endDate;
  final years = birth == null
      ? 0
      : _ageAt(birth, death ?? now ?? DateTime.now());
  final place = person.productionLocations.firstOrNull?.trim() ?? '';
  return [
    if (birth != null) l10n.born(format(birth)),
    if (death != null)
      years > 0
          ? '${l10n.died(format(death))} ($years)'
          : l10n.died(format(death))
    else if (years > 0)
      l10n.personYearsOld(years),
    if (place.isNotEmpty) place,
  ];
}

/// The first letters of a person's first two names, for one with no picture.
String personInitials(String name) {
  final words = name.split(' ').where((word) => word.isNotEmpty).take(2);
  final letters = words.map((word) => word.characters.first).join();
  return letters.isEmpty ? '?' : letters.toUpperCase();
}

/// A biography without the note on its source that TMDB adds to those it takes
/// from Wikipedia, and without the dots left where the text was cut off.
String? personBiography(String? text) {
  if (text == null) return null;
  var bio = text.trim();
  final source = bio.toLowerCase().indexOf(
    'description above from the wikipedia',
  );
  if (source > 0) bio = bio.substring(0, source).trim();
  if (bio.endsWith('…') || bio.endsWith('...')) {
    bio = bio.replaceFirst(RegExp(r'[.…\s]+$'), '');
    if (RegExp(r'[\p{L}\p{N}]$', unicode: true).hasMatch(bio)) bio = '$bio.';
  }
  return bio.isEmpty ? null : bio;
}
