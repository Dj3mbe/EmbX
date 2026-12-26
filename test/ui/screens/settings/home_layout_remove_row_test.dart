import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/data/repositories/user_views_repository.dart';
import 'package:embx/data/services/plugin_sync_service.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/home_section_config.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/settings/home_layout_screen.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockViews extends Mock implements UserViewsRepository {}

class _MockSyncService extends Mock implements PluginSyncService {}

class _MockMediaServerClient extends Mock implements MediaServerClient {}

void main() {
  late UserPreferences prefs;

  setUpAll(() => registerFallbackValue(HomeSectionType.none));

  setUp(() async {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    GetIt.instance.registerSingleton<PreferenceStore>(store);
    GetIt.instance.registerSingleton<UserPreferences>(prefs);

    final views = _MockViews();
    when(views.getAllViewsIncludingHidden).thenAnswer((_) async => []);
    when(views.getUserConfiguration)
        .thenAnswer((_) async => const UserConfiguration());
    GetIt.instance.registerSingleton<UserViewsRepository>(views);

    final sync = _MockSyncService();
    when(() => sync.pluginAvailable).thenReturn(false);
    when(() => sync.externalRowAvailable(any())).thenReturn(null);
    GetIt.instance.registerSingleton<PluginSyncService>(sync);

    final client = _MockMediaServerClient();
    when(() => client.baseUrl).thenReturn('http://emby.test');
    GetIt.instance.registerSingleton<MediaServerClient>(client);

    await prefs.setHomeSectionsConfig([
      const HomeSectionConfig(type: HomeSectionType.resume, order: 0),
      HomeSectionConfig.pluginDynamic(
        serverId: 'http://emby.test',
        pluginSection: 'collection',
        pluginAdditionalData: '1',
        pluginDisplayText: 'Christmas',
        order: 1,
      ),
    ]);
  });

  tearDown(() async {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic);
    await GetIt.instance.reset();
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HomeLayoutScreen(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
  }

  Iterable<String?> savedNames() =>
      prefs.homeSectionsConfig.map((row) => row.pluginDisplayText);

  testWidgets('only an added row has a bin, and it asks first', (tester) async {
    await pump(tester);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(find.text('Christmas'), findsOneWidget);
  });

  testWidgets('a removed row leaves the list and stays gone', (tester) async {
    await pump(tester);
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Christmas'), findsNothing);
    expect(savedNames(), isNot(contains('Christmas')));
    expect(prefs.get(UserPreferences.defaultHomeFollowed), isFalse);
  });
}
