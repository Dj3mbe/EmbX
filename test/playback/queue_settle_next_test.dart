import 'package:flutter_test/flutter_test.dart';
import 'package:playback_core/playback_core.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlaybackManager manager;
  late QueueService queue;
  late int changes;

  setUp(() {
    manager = PlaybackManager();
    queue = manager.queueService..setQueue(['e1', 'e2', 'e3', 'e4'], startIndex: 1);
    changes = 0;
    queue.queueChangedStream.listen((_) => changes++);
  });

  test('an episode that can play takes its place quietly', () async {
    await pumpEventQueue();
    changes = 0;
    final checked = StringBuffer('e3 with its file');
    manager.settleNextItem(queue.items[2] as Object, checked);
    await pumpEventQueue();

    expect(queue.currentItem, 'e2');
    expect(queue.items, ['e1', 'e2', checked, 'e4']);
    expect(changes, 0);
  });

  test('one with no file ends the queue before it', () async {
    manager.settleNextItem(queue.items[2] as Object, null);

    expect(queue.items, ['e1', 'e2']);
    expect(queue.currentItem, 'e2');
    expect(queue.hasNext, isFalse);
  });

  test('the next season then follows, as after any last episode', () async {
    manager.setNextSeasonItemsProvider((_, _, _) async => ['s2e1']);
    manager.settleNextItem(queue.items[2] as Object, null);
    await pumpEventQueue();

    expect(queue.items, ['e1', 'e2', 's2e1']);
  });

  test('a late answer leaves what already plays alone', () {
    final next = queue.items[2] as Object;
    queue.next();
    manager.settleNextItem(next, null);
    expect(queue.items, hasLength(4));

    queue.setQueue(['film']);
    manager.settleNextItem(next, null);
    expect(queue.items, ['film']);
  });

  test('prerolls and extra files before it stay', () {
    queue.setQueue(['preroll', 'e2', 'e2 part 2', 'e3', 'e4']);
    manager.settleNextItem(queue.items[3] as Object, null);
    expect(queue.items, ['preroll', 'e2', 'e2 part 2']);
  });
}
