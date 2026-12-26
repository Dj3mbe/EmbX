import 'dart:ui' as ui;

import 'package:embx/ui/screens/detail/detail_backdrop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _textTop = 300.0;

void main() {
  /// Pumps the shade over a white picture and reads its brightness, 0 to 255,
  /// at each height in [heights].
  Future<List<int>> brightness(
    WidgetTester tester,
    List<int> heights, {
    double scrolled = 0,
  }) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: key,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Colors.white),
              DetailTextShade(textTop: _textTop, controller: controller),
              SingleChildScrollView(
                controller: controller,
                child: const SizedBox(height: 2000),
              ),
            ],
          ),
        ),
      ),
    );
    controller.jumpTo(scrolled);
    await tester.pump();

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!;
    });
    return [for (final y in heights) bytes!.getUint8((y * 400 + 200) * 4)];
  }

  testWidgets('a white picture is dark wherever there is text', (tester) async {
    final [top, info, bottom] = await brightness(tester, [20, 360, 790]);
    expect(top, greaterThan(180));
    expect(info, lessThan(50));
    expect(bottom, lessThan(50));
  });

  testWidgets('the shade follows text scrolled to the top', (tester) async {
    final [top] = await brightness(tester, [20], scrolled: 400);
    expect(top, lessThan(50));
  });

  testWidgets('two pages on one controller, as when a phone turns', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Widget page() => SingleChildScrollView(
      controller: controller,
      child: const SizedBox(height: 2000),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            page(),
            page(),
            DetailTextShade(textTop: _textTop, controller: controller),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
