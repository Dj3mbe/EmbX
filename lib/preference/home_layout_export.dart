import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';

import 'home_section_config.dart';
import 'preference_constants.dart';
import 'user_preferences.dart';

/// Stands for the signed-in server's address, which never leaves the device.
const exportedServerPlaceholder = '*';

/// The preferences that make up the theme's colours.
final themeColorPreferences = <Preference<Object>>[
  UserPreferences.themeLook,
  UserPreferences.accentPreset,
  UserPreferences.accentCustomColor,
  UserPreferences.selectedPreset,
  UserPreferences.selectedCustomColor,
  UserPreferences.selectedGlass,
];

/// The colours by preference key, enums by name.
Map<String, Object> exportTheme(UserPreferences prefs) => {
  for (final pref in themeColorPreferences)
    pref.key: switch (prefs.get(pref)) {
      final Enum value => value.name,
      final value => value,
    },
};

/// Home's layout as text to carry in QR codes: the rows with their order and
/// whether each is shown, how rows are drawn, whether Next Up is part of
/// Continue Watching, and the theme's colours. Gzipped JSON in base64, split into parts of at most
/// [partLength] characters, each headed `EMBXHOME1:n/of:`.
List<String> exportHomeLayout(UserPreferences prefs, {int partLength = 800}) {
  final rows = prefs.homeSectionsConfig
      .where((row) => row.type != HomeSectionType.mediaBar)
      .toList()
    ..sort((a, b) => a.order.compareTo(b.order));

  // Row styles are saved under ids that hold the server's address.
  final ids = <String, String>{};
  final exported = <Map<String, dynamic>>[];
  for (final row in rows) {
    final onServer =
        row.serverId != null &&
        row.pluginSource != HomeSectionPluginSource.custom;
    final portable = onServer
        ? row.copyWith(serverId: exportedServerPlaceholder)
        : row;
    ids[row.stableId] = portable.stableId;
    exported.add(portable.toJson());
  }

  final styles =
      jsonDecode(prefs.homeRowsSettings.encode()) as Map<String, dynamic>;
  final json = jsonEncode({
    'merge': prefs.get(UserPreferences.mergeContinueWatchingNextUp),
    'rows': exported,
    'styles': {
      for (final MapEntry(:key, :value) in styles.entries)
        if (key == 'all') key: value else if (ids[key] case final id?) id: value,
    },
    'theme': exportTheme(prefs),
  });

  final text = base64Encode(GZipEncoder().encodeBytes(utf8.encode(json)));
  final count = (text.length / partLength).ceil();
  return [
    for (var i = 0; i < count; i++)
      'EMBXHOME1:${i + 1}/$count:'
          '${text.substring(i * partLength, (i * partLength + partLength).clamp(0, text.length))}',
  ];
}
