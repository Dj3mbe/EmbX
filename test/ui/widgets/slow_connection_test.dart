import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/ui/widgets/embx_spinner.dart';
import 'package:embx/ui/widgets/slow_connection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  var retries = 0;

  setUp(() async {
    retries = 0;
    await GetIt.instance.reset();
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    GetIt.instance.registerSingleton<UserPreferences>(UserPreferences(store));
    PlatformDetection.setTvMode(true);
  });

  tearDown(() async {
    PlatformDetection.setTvMode(false);
    await GetIt.instance.reset();
  });

  Future<void> show(WidgetTester tester, {required bool loading}) =>
      tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SlowConnection(
              loading: loading,
              onRetry: () => retries++,
              child: Text(loading ? 'loading' : 'page'),
            ),
          ),
        ),
      );

  testWidgets('a page that loads in time never says so', (tester) async {
    await show(tester, loading: true);
    await tester.pump(const Duration(seconds: 14));
    expect(find.text('loading'), findsOneWidget);
    await show(tester, loading: false);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('page'), findsOneWidget);
    expect(find.byType(EmbxSpinner), findsNothing);
  });

  testWidgets('a slow one does, and OK asks again and waits again', (
    tester,
  ) async {
    await show(tester, loading: true);
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    await tester.pump();
    expect(find.text('Your connection is slow'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(retries, 1);
    expect(find.text('loading'), findsOneWidget);
    await tester.pump(const Duration(seconds: 15));
    expect(find.text('Your connection is slow'), findsOneWidget);
    await show(tester, loading: false);
    expect(find.text('page'), findsOneWidget);
  });
}
