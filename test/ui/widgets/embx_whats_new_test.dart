import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/widgets/embx_whats_new.dart';

List<String> _lines(int count) => [for (var i = 1; i <= count; i++) 'Note $i'];

void main() {
  test('finds the notes of its own release in the file', () {
    const file = '{"whats_new": {"EmbX Dec 26 v1": [" One ", "", "Two"]}}';
    expect(EmbxWhatsNew.notesIn(file, 'EmbX Dec 26 v1'), ['One', 'Two']);
    expect(EmbxWhatsNew.notesIn(file, 'EmbX Dec 26 v2'), isNull);
    expect(EmbxWhatsNew.notesIn('{}', 'EmbX Dec 26 v1'), isNull);
  });

  test('six notes stay on one page, more go on two even ones', () {
    expect(EmbxWhatsNew.pagesOf(_lines(6)), [_lines(6)]);
    expect(EmbxWhatsNew.pagesOf(_lines(7)).map((p) => p.length), [4, 3]);
    expect(EmbxWhatsNew.pagesOf(_lines(12)).map((p) => p.length), [6, 6]);
  });

  testWidgets('Next turns the page, Back returns, Got it closes', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => WhatsNewDialog(
                release: 'EmbX Dec 26 v1',
                pages: EmbxWhatsNew.pagesOf(_lines(8)),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('EmbX Dec 26 v1 · 1 of 2'), findsOneWidget);
    expect(find.text('Note 4'), findsOneWidget);
    expect(find.text('Note 5'), findsNothing);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Note 5'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Note 1'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.byType(WhatsNewDialog), findsNothing);
  });
}
