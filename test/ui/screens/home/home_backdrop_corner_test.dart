import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/screens/home/home_backdrop.dart';

void main() {
  for (final screen in const [
    Size(1920, 1080),
    Size(3840, 2160),
    Size(1366, 768),
  ]) {
    testWidgets('a white picture leaves no line at its edges on $screen', (
      tester,
    ) async {
      tester.view.physicalSize = screen;
      tester.view.devicePixelRatio = screen.width / 1150;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: boundary,
            child: ColoredBox(
              color: Colors.black,
              child: HomeBackdrop.cornerLayout(
                const ColoredBox(color: Colors.white),
              ),
            ),
          ),
        ),
      );

      final render =
          boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final (pixels, width, height) = (await tester.runAsync(() async {
        final image = await render.toImage(
          pixelRatio: tester.view.devicePixelRatio,
        );
        final data = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        final size = (data!, image.width, image.height);
        image.dispose();
        return size;
      }))!;
      int red(double x, double y) => pixels.getUint8(
        ((y * height).floor() * width + (x * width).floor()) * 4,
      );

      expect(red(0.95, 0.2), greaterThan(240), reason: 'the picture shows');
      for (final line in [
        [for (var i = -4; i <= 4; i++) red(0.36 + i / width, 0.2)],
        [for (var i = -4; i <= 4; i++) red(0.95, 0.7 + i / height)],
      ]) {
        expect(line.every((value) => value < 24), isTrue, reason: '$line');
      }
    });
  }
}
