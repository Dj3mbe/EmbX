import 'package:embx/ui/widgets/info_area.dart';
import 'package:embx/util/tv_ui_scale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const long = 'Harry Potter and the Half-Blood Prince';

  Future<Text> show(
    WidgetTester tester,
    String title, {
    required bool shrinkLong,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: tvPx(880),
            child: HeroTitle(title, shrinkLong: shrinkLong),
          ),
        ),
      ),
    );
    return tester.widget<Text>(find.text(title));
  }

  testWidgets('a title that needs two lines is drawn smaller', (tester) async {
    final text = await show(tester, long, shrinkLong: true);
    expect(text.style!.fontSize, tvPx(56));
  });

  testWidgets('a title on one line keeps its size', (tester) async {
    final text = await show(tester, 'Elf', shrinkLong: true);
    expect(text.style!.fontSize, tvPx(88));
  });

  testWidgets('Home keeps every title at full size', (tester) async {
    final text = await show(tester, long, shrinkLong: false);
    expect(text.style!.fontSize, tvPx(88));
  });
}
