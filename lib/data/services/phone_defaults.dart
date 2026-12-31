import '../../preference/home_layout_export.dart';
import '../../preference/home_rows.dart';
import '../../preference/user_preferences.dart';
import '../../util/platform_detection.dart';

/// Puts phones, and Windows installs from before it took the defaults, on the
/// TV's colours and Home, once, wherever the viewer never chose their own.
abstract final class PhoneDefaults {
  /// The settings that give the app its colours. One saved value means the
  /// viewer has been there, and their phone stays as it is.
  static final _colorPreferences = [
    ...themeColorPreferences,
    UserPreferences.visualTheme,
    UserPreferences.customThemeId,
    UserPreferences.focusColor,
    UserPreferences.navbarColor,
    UserPreferences.navbarOpacity,
    UserPreferences.oledMode,
  ];

  static bool get _applies =>
      PlatformDetection.useMobileUi || PlatformDetection.isPc;

  /// Runs before the first frame, so the colours never change on screen.
  static Future<void> prepareColors(UserPreferences prefs) async {
    if (!_applies ||
        prefs.containsPreference(UserPreferences.phoneTvColors)) {
      return;
    }
    final untouched = !_colorPreferences.any(prefs.containsPreference);
    await prefs.set(UserPreferences.phoneTvColors, untouched);
    if (untouched) await prefs.set(UserPreferences.defaultThemeFollowed, true);
  }

  /// Runs for each account the first time its Home opens.
  static Future<void> prepareHome(UserPreferences prefs) async {
    if (!_applies ||
        prefs.get(UserPreferences.phoneTvHomeChecked)) {
      return;
    }
    if (!_homeChanged(prefs)) {
      await prefs.set(UserPreferences.defaultHomeFollowed, true);
    }
    await prefs.set(UserPreferences.phoneTvHomeChecked, true);
  }

  /// Every account has its row styles saved, changed or not, so those are
  /// compared with what an untouched account gets.
  static bool _homeChanged(UserPreferences prefs) =>
      prefs.containsPreference(UserPreferences.homeSectionsJson) ||
      prefs.containsPreference(UserPreferences.mergeContinueWatchingNextUp) ||
      prefs.homeRowsSettings.encode() !=
          HomeRowsSettings.fromLegacy((
            style: UserPreferences.homeRowsStyle.defaultValue,
            overlay: UserPreferences.homeRowInfoOverlay.defaultValue,
            modernCardsOnMyMedia:
                UserPreferences.modernCardsOnMyMediaRow.defaultValue,
            universalImageType:
                UserPreferences.homeRowsUniversalOverride.defaultValue
                ? UserPreferences.homeRowsUniversalImageType.defaultValue
                : null,
            rowImageTypes: const {},
          )).encode();
}
