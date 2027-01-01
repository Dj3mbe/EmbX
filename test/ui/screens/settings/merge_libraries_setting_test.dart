import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/settings/settings_side_panel.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late UserPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    GetIt.instance
      ..registerSingleton<PreferenceStore>(store)
      ..registerSingleton<UserPreferences>(prefs);
    PlatformDetection.setInterfaceLayout(InterfaceLayout.desktop);
  });

  tearDown(() async {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic);
    await GetIt.instance.reset();
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: librariesSettingsScreenForTesting(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the Libraries page offers neither multi-server libraries nor '
      'merging them', (tester) async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    await pump(tester);

    expect(find.text(l10n.libraryVisibility), findsOneWidget);
    expect(find.text(l10n.libraryOrder), findsOneWidget);
    expect(find.text(l10n.multiServerLibraries), findsNothing);
    expect(find.text(l10n.mergeLibrariesByType), findsNothing);
  });

  test('merging only counts with multi-server libraries, and keeps its value '
      'when they are turned off', () async {
    expect(prefs.get(UserPreferences.enableMultiServerLibraries), isFalse);
    expect(prefs.get(UserPreferences.mergeLibrariesByType), isFalse);

    await prefs.set(UserPreferences.mergeLibrariesByType, true);
    expect(prefs.effectiveMergeLibrariesByType, isFalse);

    await prefs.set(UserPreferences.enableMultiServerLibraries, true);
    expect(prefs.effectiveMergeLibrariesByType, isTrue);

    await prefs.set(UserPreferences.enableMultiServerLibraries, false);
    expect(prefs.effectiveMergeLibrariesByType, isFalse);
    expect(prefs.get(UserPreferences.mergeLibrariesByType), isTrue);
  });
}
