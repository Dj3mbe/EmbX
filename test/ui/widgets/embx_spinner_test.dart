import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/widgets/embx_spinner.dart';

void main() {
  double at(int ms) => ms / EmbxSpinner.cycle.inMilliseconds;

  test('turns three times a cycle with a quarter turn kick each quarter', () {
    for (final (ms, turns) in [
      (0, 0.0),
      (150, 0.075 + 0.125),
      (300, 0.15 + 0.25),
      (1499, 0.7495 + 0.25),
      (1800, 0.9 + 0.5),
      (3000, 1.5 + 0.5),
      (4800, 2.4 + 1.0),
    ]) {
      expect(spinnerArc(at(ms)).start, closeTo(turns, 0.001), reason: '$ms ms');
    }
  });

  test('grows evenly to the middle, then eases back', () {
    expect(spinnerArc(0).sweep, closeTo(0.1, 0.001));
    expect(spinnerArc(0.25).sweep, closeTo(0.485, 0.001));
    expect(spinnerArc(0.5).sweep, closeTo(0.87, 0.001));
    expect(spinnerArc(0.75).sweep, lessThan(0.25));
    expect(spinnerArc(1).sweep, closeTo(0.1, 0.001));
  });

  test('a cycle ends where the next one starts', () {
    final end = spinnerArc(1);
    expect(end.start % 1, closeTo(spinnerArc(0).start, 0.001));
    expect(end.sweep, closeTo(spinnerArc(0).sweep, 0.001));
  });

  testWidgets('the rainbow draws at any point of its cycle, in plain colors', (
    tester,
  ) async {
    AppColorScheme.accentIsRainbow = true;
    addTearDown(() => AppColorScheme.accentIsRainbow = false);
    await tester.pumpWidget(
      const Center(child: SizedBox.square(dimension: 77, child: EmbxSpinner())),
    );
    final spinner = find.descendant(
      of: find.byType(EmbxSpinner),
      matching: find.byType(CustomPaint),
    );
    for (var i = 0; i < 13; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        spinner,
        paints..everything((method, arguments) {
          if (method != #drawArc) return true;
          return (arguments.last as Paint).shader == null;
        }),
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('draws at any point of its cycle', (tester) async {
    await tester.pumpWidget(
      const Center(child: SizedBox.square(dimension: 77, child: EmbxSpinner())),
    );
    for (var i = 0; i < 13; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(EmbxSpinner)), const Size(77, 77));
  });
}
