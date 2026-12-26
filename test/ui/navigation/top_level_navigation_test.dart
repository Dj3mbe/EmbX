import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:embx/ui/navigation/destinations.dart';
import 'package:embx/ui/widgets/navigation_layout.dart';
import 'package:embx/util/platform_detection.dart';

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  static int created = 0;

  @override
  void initState() {
    super.initState();
    created++;
  }

  @override
  Widget build(BuildContext context) => const Text('home');
}

GoRouter _router() => GoRouter(
  initialLocation: Destinations.home,
  routes: [
    GoRoute(path: Destinations.home, builder: (_, _) => const _Home()),
    for (final path in ['/movies', '/shows', '/title'])
      GoRoute(
        path: path,
        builder: (_, _) => Scaffold(body: Text(path)),
      ),
  ],
);

void main() {
  setUp(() => _HomeState.created = 0);
  tearDown(() => PlatformDetection.setTvMode(false));

  testWidgets('Back from the last of several top pages is Home', (
    tester,
  ) async {
    PlatformDetection.setTvMode(true);
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    tester.element(find.text('home')).navigateTopLevel('/movies');
    await tester.pumpAndSettle();
    router.push('/title');
    await tester.pumpAndSettle();
    tester.element(find.text('/title')).navigateTopLevel('/shows');
    await tester.pumpAndSettle();
    expect(find.text('/shows'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(router.canPop(), isFalse);
    expect(_HomeState.created, 1, reason: 'Home keeps its rows and focus');
  });

  testWidgets('a covered page offers the top bar no play button', (
    tester,
  ) async {
    final play = FocusNode();
    addTearDown(play.dispose);
    addTearDown(
      () => NavigationLayout.focusDetailsPlayButtonNotifier.value = null,
    );
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: Focus(focusNode: play, child: const Text('title')),
      ),
    );
    NavigationLayout.focusDetailsPlayButtonNotifier.value = play;
    expect(
      NavigationLayout.detailsPlayButtonFor(tester.element(find.text('title'))),
      play,
    );

    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Text('search')),
    );
    await tester.pumpAndSettle();
    expect(
      NavigationLayout.focusDetailsPlayButton(
        tester.element(find.text('search')),
      ),
      isFalse,
    );
  });
}
