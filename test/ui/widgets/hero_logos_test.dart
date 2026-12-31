import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/widgets/hero_logos.dart';

void main() {
  test('looks nearest first, and stays within the row', () {
    expect(heroLogoOrder(5, 20), [5, 6, 4, 7, 8, 9, 3]);
    expect(heroLogoOrder(0, 3), [0, 1, 2]);
    expect(heroLogoOrder(2, 3), [2, 1, 0]);
  });
}
