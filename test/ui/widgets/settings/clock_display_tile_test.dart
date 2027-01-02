import 'package:embx/preference/phone_fixed_settings.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/widgets/settings/clock_display_tile.dart';
import 'package:embx/ui/widgets/settings/preference_tiles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // The phone itself ignores these older looks.
  setUp(() => PhoneFixedSettings.enabled = false);
  tearDown(() => PhoneFixedSettings.enabled = true);

  late UserPreferences prefs;

  /// Opens the setting with [saved] on the device, or nothing.
  Future<void> open(WidgetTester tester, [String? saved]) async {
    SharedPreferences.setMockInitialValues({'pref_clock_behavior': ?saved});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    await GetIt.instance.reset();
    GetIt.instance
      ..registerSingleton<PreferenceStore>(store)
      ..registerSingleton<UserPreferences>(prefs);
    addTearDown(GetIt.instance.reset);
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: ClockDisplayTile()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String choice) async {
    await tester.tap(find.byType(ClockDisplayTile));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPickerOption), findsNWidgets(2));
    await tester.tap(
      find.descendant(
        of: find.byType(SettingsPickerOption),
        matching: find.text(choice),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final (saved, label, shows) in const [
    (null, 'On', true),
    ('always', 'On', true),
    ('inMenus', 'On', true),
    ('never', 'Off', false),
  ]) {
    testWidgets('${saved ?? 'nothing'} saved reads as $label', (tester) async {
      await open(tester, saved);
      expect(find.text(label), findsOneWidget);
      expect(prefs.showsClock, shows);
    });
  }

  testWidgets('Off hides the clock and On brings it back', (tester) async {
    await open(tester, 'inMenus');
    await pick(tester, 'Off');
    expect(prefs.get(UserPreferences.clockBehavior), ClockBehavior.never);
    expect(prefs.showsClock, isFalse);
    expect(find.text('Off'), findsOneWidget);

    await pick(tester, 'On');
    expect(prefs.get(UserPreferences.clockBehavior), ClockBehavior.always);
    expect(prefs.showsClock, isTrue);
  });
}
