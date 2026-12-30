import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/screens/browse/library_bk_panels.dart';

void main() {
  testWidgets('a pill keeps its size when it takes focus', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: LibraryBkPill(
            focusNode: node,
            icon: Icons.swap_vert,
            label: 'Sort',
            onTap: () {},
            onUp: () {},
            onDown: () {},
          ),
        ),
      ),
    );
    final resting = tester.getSize(find.byType(LibraryBkPill));

    node.requestFocus();
    await tester.pumpAndSettle();
    expect(node.hasPrimaryFocus, isTrue);
    expect(tester.getSize(find.byType(LibraryBkPill)), resting);
  });
}
