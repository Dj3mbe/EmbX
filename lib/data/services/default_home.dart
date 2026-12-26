import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:server_core/server_core.dart';

import '../../preference/home_layout_export.dart';
import '../../preference/home_rows.dart';
import '../../preference/home_section_config.dart';
import '../../preference/preference_constants.dart';
import '../../preference/user_preferences.dart';
import '../../ui/screens/settings/home_sections_screen.dart';
import 'phone_defaults.dart';

/// The owner's Home layout and colours, kept in a file on GitHub. A new install
/// takes them and follows later changes, each until the viewer changes their own.
class DefaultHome {
  DefaultHome._();

  static const _url =
      'https://raw.githubusercontent.com/Dj3mbe/EmbX/embx-config/default-home.json';
  static const _refresh = Duration(days: 1);

  static Future<void>? _running;

  /// Called once for a new install, before anything can be changed.
  static Future<void> followFromNewInstall(UserPreferences prefs) async {
    await prefs.set(UserPreferences.defaultHomeFollowed, true);
    await prefs.set(UserPreferences.defaultThemeFollowed, true);
  }

  /// "Use BingeKings Home" in Home Sections: follows the default again, from a
  /// fresh copy of the file. Without one, Home stays as it is and this is false.
  static Future<bool> restore(UserPreferences prefs) async {
    await _running;
    if (!await _download(prefs)) return false;
    await prefs.set(UserPreferences.defaultHomeApplied, '');
    await prefs.set(UserPreferences.defaultHomeRows, '');
    await prefs.set(UserPreferences.defaultHomeFollowed, true);
    await sync(prefs);
    return prefs.get(UserPreferences.defaultHomeRows).isNotEmpty;
  }

  static Future<void> sync(UserPreferences prefs) =>
      _running ??= _sync(prefs).whenComplete(() => _running = null);

  static Future<void> _sync(UserPreferences prefs) async {
    final signedIn = GetIt.instance.isRegistered<MediaServerClient>();
    if (signedIn) {
      await _keepEarlierEdits(prefs);
      await PhoneDefaults.prepareHome(prefs);
    }
    final home = signedIn && prefs.get(UserPreferences.defaultHomeFollowed);
    final theme = prefs.get(UserPreferences.defaultThemeFollowed);
    if (!home && !theme) return;

    // The colours here now are the starting point, taken before waiting on the
    // file so a change made meanwhile still counts as the viewer's.
    if (theme && prefs.get(UserPreferences.defaultThemeApplied).isEmpty) {
      await prefs.set(UserPreferences.defaultThemeApplied, _themeState(prefs));
    }

    final file = await _file(prefs);
    if (file == null) return;
    try {
      if (home) await _applyHome(prefs, file);
      if (theme) await _applyTheme(prefs, file);
    } catch (_) {
      // A bad file leaves the layout as it is.
    }
  }

  /// The file, fetched at most once a day; the last good copy otherwise.
  static Future<Map<String, dynamic>?> _file(UserPreferences prefs) async {
    final age = DateTime.now().millisecondsSinceEpoch -
        prefs.get(UserPreferences.defaultHomeCheckedAt);
    if (prefs.get(UserPreferences.defaultHomeFile).isEmpty ||
        age >= _refresh.inMilliseconds) {
      await _download(prefs);
    }
    final body = prefs.get(UserPreferences.defaultHomeFile);
    return body.isEmpty ? null : jsonDecode(body) as Map<String, dynamic>;
  }

  /// False when there's no new copy, which leaves the last one in place.
  static Future<bool> _download(UserPreferences prefs) async {
    try {
      final response = await http
          .get(Uri.parse(_url))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200 ||
          jsonDecode(response.body) is! Map<String, dynamic>) {
        return false;
      }
      await prefs.set(UserPreferences.defaultHomeFile, response.body);
      await prefs.set(
        UserPreferences.defaultHomeCheckedAt,
        DateTime.now().millisecondsSinceEpoch,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Builds up to 1.0.139 found the viewer's changes by comparing Home with a
  /// copy. One made just before updating is still honoured, once.
  static Future<void> _keepEarlierEdits(UserPreferences prefs) async {
    final applied = prefs.get(UserPreferences.defaultHomeApplied);
    if (applied.isEmpty) return;
    final now = jsonEncode([
      HomeSectionConfig.toJsonString(prefs.homeSectionsConfig),
      prefs.homeRowsSettings.encode(),
      prefs.get(UserPreferences.mergeContinueWatchingNextUp),
    ]);
    if (now != applied) prefs.homeEdited();
    await prefs.set(UserPreferences.defaultHomeApplied, '');
  }

  static String _themeState(UserPreferences prefs) =>
      jsonEncode(exportTheme(prefs));

  static Future<void> _applyHome(
    UserPreferences prefs,
    Map<String, dynamic> file,
  ) async {
    if (file['rows'] case final List<dynamic> entries) {
      // The viewer may have changed Home while the file was on its way.
      if (!prefs.get(UserPreferences.defaultHomeFollowed)) return;
      final wanted = jsonEncode([entries, file['styles'], file['merge']]);
      if (wanted == prefs.get(UserPreferences.defaultHomeRows) &&
          prefs.get(UserPreferences.homeSectionsJson).isNotEmpty) {
        return;
      }
      final server = GetIt.instance<MediaServerClient>().baseUrl;
      final rows = [
        for (final entry in entries.cast<Map<String, dynamic>>())
          HomeSectionConfig.fromJson(entry),
      ];
      final layout = [
        for (final row in rows)
          row.serverId == exportedServerPlaceholder
              ? row.copyWith(serverId: server)
              : row,
        ...prefs.homeSectionsConfig.where(
          (row) => row.type == HomeSectionType.mediaBar,
        ),
      ];
      final styles = HomeRowsSettings.decode(
        jsonEncode({
          for (final MapEntry(:key, :value)
              in (file['styles'] as Map<String, dynamic>).entries)
            key.replaceFirst(':$exportedServerPlaceholder:', ':$server:'):
                value,
        }),
      );
      syncHomeSectionSwitches(prefs, layout);
      syncHomeFamilySwitches(prefs, layout);
      await prefs.set(
        UserPreferences.mergeContinueWatchingNextUp,
        file['merge'] as bool,
      );
      if (styles != null) await prefs.setHomeRows(styles);
      await prefs.setHomeSectionsConfig(layout);
      await prefs.set(UserPreferences.defaultHomeRows, wanted);
    }
  }

  static Future<void> _applyTheme(
    UserPreferences prefs,
    Map<String, dynamic> file,
  ) async {
    if (file['theme'] case final Map<String, dynamic> theme) {
      if (_themeState(prefs) != prefs.get(UserPreferences.defaultThemeApplied)) {
        await prefs.set(UserPreferences.defaultThemeFollowed, false);
        return;
      }
      for (final pref in themeColorPreferences) {
        final value = theme[pref.key];
        if (pref is EnumPreference) {
          final match = pref.values.where((e) => e.name == value).firstOrNull;
          if (match != null) await prefs.set<Enum>(pref, match);
        } else if (value != null && value.runtimeType == pref.defaultValue.runtimeType) {
          await prefs.set<Object>(pref, value as Object);
        }
      }
      await prefs.set(UserPreferences.defaultThemeApplied, _themeState(prefs));
    }
  }
}
