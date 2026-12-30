import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/data/services/app_update_service.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/ui/widgets/app_update_banner.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/ui/navigation/destinations.dart';
import 'package:embx/ui/widgets/pc_update_dialog.dart';
import 'package:embx/ui/widgets/settings/embx_settings_style.dart';
import 'package:embx/ui/widgets/status_banner_pill.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:go_router/go_router.dart';

void main() {
  Widget wrap(Future<DesktopUpdateInfo?> Function() check) {
    return MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: AppUpdateBanner(checkForUpdate: check)),
    );
  }

  final update = DesktopUpdateInfo(
    version: '2.3.3',
    downloadUri: Uri.parse('https://example.invalid/EmbX.apk'),
    releaseNotesUrl: 'https://example.invalid/notes',
  );

  testWidgets('shows the version, then dismisses itself', (tester) async {
    await tester.pumpWidget(wrap(() async => update));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(StatusBannerPill), findsOneWidget);
    expect(find.textContaining('2.3.3'), findsOneWidget);

    // Past the auto-dismiss timer the banner leaves on its own, untouched.
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();

    expect(find.byType(StatusBannerPill), findsNothing);
  });

  testWidgets('stays hidden when there is no update', (tester) async {
    await tester.pumpWidget(wrap(() async => null));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(StatusBannerPill), findsNothing);
  });

  testWidgets('a failed check leaves the banner hidden', (tester) async {
    await tester.pumpWidget(wrap(() async => throw Exception('offline')));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(StatusBannerPill), findsNothing);
  });

  testWidgets("waits for Home on Windows, where it's a card", (tester) async {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    PlatformDetection.setTvMode(true);
    addTearDown(() {
      PlatformDetection.setTvMode(false);
      PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic);
    });
    GoRoute page(String path) => GoRoute(
      path: path,
      builder: (_, _) => Focus(
        autofocus: true,
        child: SizedBox(key: ValueKey(path)),
      ),
    );
    final router = GoRouter(
      initialLocation: '/startup',
      routes: [page('/startup'), page(Destinations.home), page('/item')],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (_, child) => Stack(
          children: [
            child!,
            AppUpdateBanner(checkForUpdate: () async => update, router: router),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(EmbxPickerCard), findsNothing);

    router.go(Destinations.home);
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    debugPrint(
      'TESTFAIL now ${PlatformDetection.isPc} '
      '${router.routerDelegate.currentConfiguration.uri} '
      '${FocusManager.instance.primaryFocus} '
      '${find.byType(StatusBannerPill).evaluate().length} '
      '${find.byType(Dialog).evaluate().length}',
    );
    try {
      showPcUpdate(
        router.routerDelegate.navigatorKey.currentContext!,
        update,
      ).then((_) {}, onError: (Object e) => debugPrint('TESTFAIL later $e'));
      await tester.pump(const Duration(seconds: 1));
    } catch (e) {
      debugPrint('TESTFAIL threw $e');
    }
    debugPrint('TESTFAIL cards ${find.byType(EmbxPickerCard).evaluate().length}');
    expect(find.byType(EmbxPickerCard), findsOneWidget);
    expect(find.textContaining('2.3.3'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    expect(find.byType(EmbxPickerCard), findsOneWidget);

    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.byType(EmbxPickerCard), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
