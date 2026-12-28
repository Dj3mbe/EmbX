import 'package:embx/app.dart';
import 'package:embx/data/services/connectivity_service.dart';
import 'package:embx/di/providers.dart';
import 'package:embx/ui/navigation/home_refresh_bus.dart';
import 'package:embx/ui/screens/home/home_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Connectivity extends ConnectivityService {
  bool _reachable = true;

  @override
  bool get canReachServer => _reachable;

  void answers(bool value) {
    _reachable = value;
    notifyListeners();
  }
}

void main() {
  group('coming back to a reachable server', () {
    bool reloads({required bool canReach, required bool couldReach}) =>
        HomeViewModel.reloadsOnReachability(
          canReachServer: canReach,
          couldReachServer: couldReach,
        );

    test('loads again once the server answers', () {
      expect(reloads(canReach: true, couldReach: false), isTrue);
    });

    test('leaves a home that was never offline alone', () {
      expect(reloads(canReach: true, couldReach: true), isFalse);
    });

    test('does not load on the way out', () {
      expect(reloads(canReach: false, couldReach: true), isFalse);
    });

    test('does not load while it stays unreachable', () {
      expect(reloads(canReach: false, couldReach: false), isFalse);
    });
  });

  // Home listens for itself, so a second request from the app loaded every row
  // twice when the server came back, and once more when it went.
  testWidgets('the app leaves the reload to Home', (tester) async {
    final connectivity = _Connectivity();
    var requests = 0;
    void count() => requests++;
    homeRefreshBus.addListener(count);
    addTearDown(() => homeRefreshBus.removeListener(count));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectivityServiceProvider.overrideWith((_) => connectivity),
        ],
        child: const MaterialApp(
          home: ConnectivityListener(child: SizedBox()),
        ),
      ),
    );
    connectivity.answers(false);
    await tester.pump();
    await tester.pump();
    connectivity.answers(true);
    await tester.pump();
    await tester.pump();

    expect(requests, 0);
  });
}
