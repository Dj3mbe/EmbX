import 'package:clock/clock.dart';
import 'package:embx/util/artwork_request_scheduler.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

/// A long scroll leaves hundreds of posters queued that nobody looks at any
/// more. How many of them load before the three on screen?
void main() {
  for (final slots in [4, 2]) {
    test('posters loaded before the three on screen, $slots at once', () {
      fakeAsync((async) {
        withClock(Clock(() => async.getClock(DateTime(2026)).now()), () {
          final s = ArtworkRequestScheduler(slots: slots);
          final order = <String>[];
          void want(String url) => s.acquire(url).then((_) => order.add(url));
          for (var row = 0; row < 60; row++) {
            for (var i = 0; i < 7; i++) {
              want('passed-$row-$i');
            }
            async.elapse(const Duration(milliseconds: 100));
          }
          final before = order.length;
          for (var i = 0; i < 3; i++) {
            want('z-$i');
          }
          async.flushMicrotasks();
          while (!order.contains('z-2')) {
            s.release();
            async.elapse(const Duration(milliseconds: 60));
          }
          final waited = order.length - before - 3;
          // ignore: avoid_print
          print('BACKLOG slots=$slots passed posters loaded first: $waited');
          expect(waited, lessThanOrEqualTo(slots));
        });
      });
    });
  }
}
