import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/widgets/hero_logos.dart';

void main() {
  test('looks nearest first, and stays within the row', () {
    expect(heroLogoOrder(5, 20), [5, 6, 4, 7, 8, 9, 3]);
    expect(heroLogoOrder(0, 3), [0, 1, 2]);
    expect(heroLogoOrder(2, 3), [2, 1, 0]);
  });

  test('looks both ways as far for a mouse', () {
    expect(pcHeroLogoOrder(1, 4), [1, 2, 0, 3]);
    expect(pcHeroLogoOrder(20, 40).last, 12);
  });

  test('finds the part of a picture that shows', () {
    final rgba = Uint8List(4 * 2 * 4);
    void dot(int x, int y, int alpha) => rgba[(y * 4 + x) * 4 + 3] = alpha;
    dot(0, 0, 20);
    dot(1, 1, 255);
    dot(2, 1, 255);
    expect(visiblePart(rgba, 4, 2), const Rect.fromLTRB(0.25, 0.5, 0.75, 1));
    expect(
      visiblePart(Uint8List(4 * 2 * 4), 4, 2),
      const Rect.fromLTWH(0, 0, 1, 1),
    );
  });
}
