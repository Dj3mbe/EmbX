import 'package:embx_design/embx_design.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const accent = Color(0xFFFEFEFE);

  setUp(() => AppColorScheme.accentOverride = accent);
  tearDown(() {
    AppColorScheme.accentOverride = null;
    AppColorScheme.accentIsRainbow = false;
  });

  test('only the accent is a rainbow, and only while it is picked', () {
    expect(AccentRing.all(color: accent), isNot(isA<AccentRing>()));
    AppColorScheme.accentIsRainbow = true;
    expect(AccentRing.all(color: accent), isA<AccentRing>());
    for (final other in const [Color(0x00000000), Color(0xFFFFFFFF)]) {
      expect(AccentRing.all(color: other), isNot(isA<AccentRing>()));
    }
  });

  test('the rainbow starts at the lower left and comes back to it', () {
    expect(rainbowAt(0.375), rainbowColors.first);
    expect(rainbowAt(1.375), rainbowColors.first);
    expect(rainbowAt(0.374).r, greaterThan(0.9));
  });

  testWidgets('it draws on rounded, square and round boxes', (tester) async {
    AppColorScheme.accentIsRainbow = true;
    final ring = AccentRing.all(color: accent, width: 3);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            for (final decoration in [
              BoxDecoration(border: ring),
              BoxDecoration(
                border: ring,
                borderRadius: BorderRadius.circular(8),
              ),
              BoxDecoration(border: ring, shape: BoxShape.circle),
            ])
              SizedBox.square(
                dimension: 40,
                child: DecoratedBox(decoration: decoration),
              ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
