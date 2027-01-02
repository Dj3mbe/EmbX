import 'package:embx/data/models/media_segment.dart';
import 'package:embx/data/utils/media_segment_actions.dart';
import 'package:embx/preference/home_rows.dart';
import 'package:embx/preference/phone_fixed_settings.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<UserPreferences> _prefs([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues(saved);
  final store = PreferenceStore();
  await store.init();
  return UserPreferences(store);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => PlatformDetection.setInterfaceLayout(InterfaceLayout.phone));
  tearDown(
    () => PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic),
  );

  test('a look saved before is EmbX\'s on a phone and stays on a TV', () async {
    final prefs = await _prefs();
    await prefs.set(UserPreferences.visualTheme, VisualThemeId.eightbitHero);
    await prefs.set(
      UserPreferences.detailScreenStyle,
      DetailScreenStyle.nouveau,
    );
    await prefs.set(UserPreferences.navbarPosition, NavbarPosition.left);
    await prefs.set(UserPreferences.homeRowsStyle, HomeRowsStyle.v2);
    await prefs.set(UserPreferences.themeMusicEnabled, true);
    await prefs.set(UserPreferences.phoneTvColors, false);

    expect(prefs.get(UserPreferences.visualTheme), VisualThemeId.moonfin);
    expect(
      prefs.get(UserPreferences.detailScreenStyle),
      DetailScreenStyle.modern,
    );
    expect(prefs.get(UserPreferences.navbarPosition), NavbarPosition.bottom);
    expect(prefs.get(UserPreferences.homeRowsStyle), HomeRowsStyle.v1);
    expect(prefs.get(UserPreferences.themeMusicEnabled), isFalse);
    expect(prefs.get(UserPreferences.phoneTvColors), isTrue);

    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    expect(prefs.get(UserPreferences.visualTheme), VisualThemeId.eightbitHero);
    expect(prefs.get(UserPreferences.navbarPosition), NavbarPosition.left);
    expect(prefs.get(UserPreferences.themeMusicEnabled), isTrue);
  });

  test('a value this version doesn\'t know reads as EmbX\'s', () async {
    final prefs = await _prefs({
      for (final Preference<Object?> pref in [
        UserPreferences.visualTheme,
        UserPreferences.detailScreenStyle,
        UserPreferences.navbarPosition,
        UserPreferences.homeRowsStyle,
        UserPreferences.libraryStyle,
        UserPreferences.calendarStyle,
        UserPreferences.homeRows,
        UserPreferences.customThemeId,
        UserPreferences.detailButtonOrderMobile,
        UserPreferences.hiddenDetailSectionsMobile,
        UserPreferences.mediaSegmentActions,
        UserPreferences.bottomNavbarTabs,
      ])
        pref.key: 'from a newer version, {"or": an older',
    });
    expect(prefs.get(UserPreferences.visualTheme), VisualThemeId.moonfin);
    expect(
      prefs.get(UserPreferences.detailScreenStyle),
      DetailScreenStyle.modern,
    );
    expect(prefs.get(UserPreferences.navbarPosition), NavbarPosition.bottom);
    expect(
      prefs.get(UserPreferences.libraryStyle),
      UserPreferences.libraryStyle.defaultValue,
    );
    expect(
      prefs.get(UserPreferences.calendarStyle),
      UserPreferences.calendarStyle.defaultValue,
    );
    expect(prefs.get(UserPreferences.customThemeId), isEmpty);
    expect(prefs.get(UserPreferences.hiddenDetailSectionsMobile), isEmpty);
    expect(
      () => parseMediaSegmentActions(
        prefs.get(UserPreferences.mediaSegmentActions),
      ),
      returnsNormally,
    );
    expect(prefs.homeRowsSettings, same(PhoneFixedSettings.homeRows));
  });

  test('every Home row looks the same, whatever each was set to', () async {
    final prefs = await _prefs();
    await prefs.setHomeRows(
      const HomeRowsSettings(
        allType: HomeRowKind.classic,
        allDetails: false,
      ),
    );
    expect(
      prefs.homeRowsSettings.encode(),
      PhoneFixedSettings.homeRows.encode(),
    );
  });

  test('title art is the one part of a title page to hide', () async {
    final prefs = await _prefs({
      UserPreferences.hiddenDetailSectionsMobile.key: 'cast,logo,extras',
    });
    expect(prefs.get(UserPreferences.hiddenDetailSectionsMobile), 'logo');
  });

  test(
    'commercials and previews are never skipped, intros still are',
    () async {
      final prefs = await _prefs();
      var actions = prefs.get(UserPreferences.mediaSegmentActions);
      for (final type in [
        MediaSegmentType.intro,
        MediaSegmentType.commercial,
        MediaSegmentType.preview,
      ]) {
        actions = withMediaSegmentAction(
          actions,
          type,
          MediaSegmentAction.skip,
        );
      }
      await prefs.set(UserPreferences.mediaSegmentActions, actions);

      final read = parseMediaSegmentActions(
        prefs.get(UserPreferences.mediaSegmentActions),
      );
      expect(read[MediaSegmentType.intro], MediaSegmentAction.skip);
      for (final type in [
        MediaSegmentType.commercial,
        MediaSegmentType.preview,
      ]) {
        expect(
          read[type] ?? MediaSegmentAction.nothing,
          MediaSegmentAction.nothing,
        );
      }
    },
  );
}
