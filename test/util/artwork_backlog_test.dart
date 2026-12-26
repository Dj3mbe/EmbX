import 'package:clock/clock.dart';
import 'package:embx/ui/widgets/image_source.dart';
import 'package:embx/util/artwork_request_scheduler.dart';
import 'package:embx/util/image_fetch_priority.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Scrolls past 420 posters in six seconds, none of which gets to load, then
/// stops on three. Counts the ones scrolled past that load before those three.
int _loadedFirst({required int slots, required bool leaving}) {
  var waited = 0;
  fakeAsync((async) {
    withClock(Clock(() => async.getClock(DateTime(2026)).now()), () {
      final s = ArtworkRequestScheduler(slots: slots);
      final order = <String>[];
      void want(String url) => s.acquire(url).then((_) => order.add(url));
      void leaveRow(int row) {
        for (var i = 0; leaving && i < 7; i++) {
          s.leave('passed-$row-$i');
        }
      }

      for (var row = 0; row < 60; row++) {
        for (var i = 0; i < 7; i++) {
          want('passed-$row-$i');
        }
        async.elapse(const Duration(milliseconds: 100));
        if (row >= 4) leaveRow(row - 4);
      }
      for (var row = 56; row < 60; row++) {
        leaveRow(row);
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
      waited = order.length - before - 3;
    });
  });
  return waited;
}

void main() {
  for (final slots in [4, 2]) {
    test('what was scrolled past waits for what is on screen, $slots at once', () {
      expect(_loadedFirst(slots: slots, leaving: true), 0);
    });

    test('without that, it all loads first, $slots at once', () {
      expect(_loadedFirst(slots: slots, leaving: false), 420 - slots);
    });
  }

  testWidgets('a request is left once the last widget showing it goes', (
    tester,
  ) async {
    final left = <String>[];
    artworkRequestLeaver = left.add;
    addTearDown(() => artworkRequestLeaver = null);
    Widget cards(List<String> urls) => Column(
      children: [
        for (final (i, url) in urls.indexed)
          ArtworkInterest(
            key: ValueKey(i),
            url: url,
            child: const SizedBox.shrink(),
          ),
      ],
    );
    await tester.pumpWidget(cards(['a', 'a', 'b']));
    await tester.pumpWidget(cards(['a', 'c', 'b']));
    expect(left, isEmpty);
    await tester.pumpWidget(cards(['d', 'c']));
    expect(left, unorderedEquals(['a', 'b']));
  });
}
