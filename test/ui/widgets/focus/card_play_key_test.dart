import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/widgets/focus/locked_focus_row.dart';

void main() {
  testWidgets('a row offers a key to the focused item first', (tester) async {
    final seen = <String>[];
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: LockedFocusRow<String>(
          items: const ['first', 'second'],
          hubKey: 'card_play_key_test',
          focusNode: node,
          itemExtent: 100,
          height: 100,
          onItemKey: (item, event) {
            if (event is KeyDownEvent &&
                event.logicalKey == LogicalKeyboardKey.mediaPlayPause) {
              seen.add(item);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          itemBuilder: (context, item, index, isFocused) => Text(item),
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.mediaPlayPause);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.mediaPlayPause);

    expect(seen, ['first', 'second']);
  });
}
