import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/widgets/even_logo.dart';

void main() {
  const max = Size(720, 170);
  const area = 215.0 * 215.0;

  test('shapes between the limits cover the same area', () {
    for (final aspect in [2.5, 4.0, 6.0, 8.0]) {
      final size = evenLogoSize(aspect, area: area, max: max);
      expect(size.width * size.height, closeTo(area, 1));
      expect(size.width / size.height, closeTo(aspect, 0.001));
    }
  });

  test('very tall and very long artwork stays inside the limits', () {
    expect(evenLogoSize(1, area: area, max: max), const Size(170, 170));
    expect(evenLogoSize(12, area: area, max: max), const Size(720, 60));
  });

  testWidgets('sits at the bottom left, and takes no room before it loads', (
    tester,
  ) async {
    Widget logo(ui.Image? image) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: EvenLogo(
          area: area,
          max: max,
          child: RawImage(image: image, fit: BoxFit.contain),
        ),
      ),
    );

    await tester.pumpWidget(logo(null));
    expect(tester.getSize(find.byType(RawImage)), Size.zero);

    final image = (await tester.runAsync(
      () => createTestImage(width: 400, height: 100),
    ))!;
    addTearDown(image.dispose);
    await tester.pumpWidget(logo(image));
    final rect = tester.getRect(find.byType(RawImage));
    expect(rect.width, closeTo(430, 0.01));
    expect(rect.height, closeTo(107.5, 0.01));
    expect(rect.bottomLeft, const Offset(0, 170));
    expect(tester.getSize(find.byType(EvenLogo)), max);
  });

  testWidgets('the clear edges of a picture hang outside the box', (
    tester,
  ) async {
    final image = (await tester.runAsync(
      () => createTestImage(width: 200, height: 100),
    ))!;
    addTearDown(image.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: EvenLogo(
            area: 100 * 100,
            max: max,
            // The middle square.
            content: const Rect.fromLTWH(0.25, 0, 0.5, 1),
            child: RawImage(image: image, fit: BoxFit.contain),
          ),
        ),
      ),
    );
    expect(
      tester.getRect(find.byType(RawImage)),
      const Rect.fromLTWH(-50, 70, 200, 100),
    );
  });
}
