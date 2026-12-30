import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/screens/detail/minimalist/widgets/embx_row_entry.dart';

Widget _row(String name, int count) => EmbxRowEntry(
  child: SizedBox(
    height: 100,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      itemCount: count,
      itemBuilder: (_, index) => Focus(
        debugLabel: '$name $index',
        child: const SizedBox(width: 150, height: 100),
      ),
    ),
  ),
);

String? get _focused => FocusManager.instance.primaryFocus?.debugLabel;

void main() {
  testWidgets('Left and Right stop at the ends of a row', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Column(children: [_row('cast', 30), _row('related', 8)]),
      ),
    );
    final first = FocusManager.instance.rootScope.descendants.firstWhere(
      (node) => node.debugLabel == 'related 0',
    );
    first.requestFocus();
    await tester.pump();

    for (var i = 1; i < 8; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_focused, 'related $i');
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(_focused, 'related 7');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(_focused, 'cast 0');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(_focused, 'cast 0');
  });
}
