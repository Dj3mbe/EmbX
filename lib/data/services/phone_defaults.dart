import '../../preference/home_layout_export.dart';
import '../../preference/home_rows.dart';
import '../../preference/user_preferences.dart';
import '../../util/platform_detection.dart';

/// Puts phones, and Windows installs from before it took the defaults, on the
/// TV's colours and Home, once, wherever the viewer never chose their own.
abstract final class PhoneDefaults {
  /// The settings that give a PC its colours. One saved value means the viewer
  /// has been there, and it stays as it is.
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

  /// Runs before the first frame, so the colours never change on screen. Every
  /// phone draws the TV's colours, with the viewer's own accent if they picked
  /// one.
  static Future<void> prepareColors(UserPreferences prefs) async {
    if (PlatformDetection.useMobileUi) {
      if (!prefs.get(UserPreferences.defaultThemeFollowed) &&
          !themeColorPreferences.any(prefs.containsPreference)) {
        await prefs.set(UserPreferences.defaultThemeFollowed, true);
      }
      return;
    }
    if (!_applies ||
        prefs.containsPreference(UserPreferences.phoneTvColors)) {
      return;
    }
    final untouched = !_colorPreferences.any(prefs.containsPreference);
    await prefs.set(UserPreferences.phoneTvColors, untouched);
    if (untouched) await prefs.set(UserPreferences.defaultThemeFollowed, true);
  }

  /// Runs when an account's Home opens, and settles a PC the first time.
  static Future<void> prepareHome(UserPreferences prefs) async {
    if (!_applies) return;
    final phone = PlatformDetection.useMobileUi;
    if (phone
        ? prefs.get(UserPreferences.defaultHomeFollowed)
        : prefs.get(UserPreferences.phoneTvHomeChecked)) {
      return;
    }
    if (!_homeChanged(prefs)) {
      await prefs.set(UserPreferences.defaultHomeFollowed, true);
    }
    await prefs.set(UserPreferences.phoneTvHomeChecked, true);
  }

  /// Every account has its row styles saved, changed or not, so those are
  /// compared with what an untouched account gets. A phone's rows have one look,
  /// so there only the rows themselves count.
  static bool _homeChanged(UserPreferences prefs) =>
      prefs.containsPreference(UserPreferences.homeSectionsJson) ||
      prefs.containsPreference(UserPreferences.mergeContinueWatchingNextUp) ||
      !PlatformDetection.useMobileUi &&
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
