import 'package:embx/data/services/phone_defaults.dart';
import 'package:embx/preference/accent_preset.dart';
import 'package:embx/preference/home_section_config.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<UserPreferences> _prefs([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues({
    'pref_last_server_id': 'server',
    'pref_last_user_id': 'user',
    'embx_look_server_user': 4,
    ...saved,
  });
  final store = PreferenceStore();
  await store.init();
  final prefs = UserPreferences(store);
  await prefs.migrateHomeRows(['server_user']);
  return prefs;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => PlatformDetection.setInterfaceLayout(InterfaceLayout.phone));
  tearDown(
    () => PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic),
  );

  test('an untouched phone takes the default colours and Home', () async {
    final prefs = await _prefs();
    await PhoneDefaults.prepareColors(prefs);
    await PhoneDefaults.prepareHome(prefs);
    expect(prefs.get(UserPreferences.phoneTvColors), isTrue);
    expect(prefs.get(UserPreferences.defaultThemeFollowed), isTrue);
    expect(prefs.get(UserPreferences.defaultHomeFollowed), isTrue);
  });

  test('a picked accent stays, over the colours every phone has', () async {
    final prefs = await _prefs({'embx_accent_color': 'teal'});
    await PhoneDefaults.prepareColors(prefs);
    await PhoneDefaults.prepareHome(prefs);
    expect(prefs.get(UserPreferences.phoneTvColors), isTrue);
    expect(prefs.get(UserPreferences.defaultThemeFollowed), isFalse);
    expect(prefs.get(UserPreferences.defaultHomeFollowed), isTrue);
  });

  test('an arranged Home is kept', () async {
    final prefs = await _prefs();
    await prefs.setHomeSectionsConfig(const [
      HomeSectionConfig(type: HomeSectionType.nextUp, order: 0),
    ]);
    await PhoneDefaults.prepareHome(prefs);
    expect(prefs.get(UserPreferences.defaultHomeFollowed), isFalse);
  });

  test('old row styles don\'t keep a phone from the default Home', () async {
    final prefs = await _prefs();
    await prefs.setHomeRows(
      prefs.homeRowsSettings.withAll(details: true),
    );
    await PhoneDefaults.prepareHome(prefs);
    expect(prefs.get(UserPreferences.defaultHomeFollowed), isTrue);
  });

  test('it is decided once, so later changes count as the viewer\'s', () async {
    final prefs = await _prefs();
    await PhoneDefaults.prepareColors(prefs);
    await PhoneDefaults.prepareHome(prefs);
    prefs.homeEdited();
    await prefs.set(UserPreferences.mergeContinueWatchingNextUp, true);
    await prefs.set(UserPreferences.defaultThemeFollowed, false);
    await prefs.set(UserPreferences.accentPreset, AccentPreset.cyan);
    await PhoneDefaults.prepareColors(prefs);
    await PhoneDefaults.prepareHome(prefs);
    expect(prefs.get(UserPreferences.defaultHomeFollowed), isFalse);
    expect(prefs.get(UserPreferences.defaultThemeFollowed), isFalse);
  });

  test('a TV is left alone', () async {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    final prefs = await _prefs();
    await PhoneDefaults.prepareColors(prefs);
    await PhoneDefaults.prepareHome(prefs);
    expect(prefs.containsPreference(UserPreferences.phoneTvColors), isFalse);
    expect(prefs.get(UserPreferences.defaultHomeFollowed), isFalse);
    expect(prefs.get(UserPreferences.phoneTvHomeChecked), isFalse);
  });
}
