import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/screens/home/home_backdrop.dart';
import 'package:embx_design/embx_design.dart';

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

      Future<Uint8List> pixels(Widget? picture) async {
        final boundary = GlobalKey();
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: boundary,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(gradient: GlassBackdrop.sheen),
                  ),
                  ColoredBox(color: AppColorScheme.background),
                  if (picture != null) HomeBackdrop.cornerLayout(picture),
                ],
              ),
            ),
          ),
        );
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        return (await tester.runAsync(() async {
          final image = await render.toImage(
            pixelRatio: tester.view.devicePixelRatio,
          );
          final data = await image.toByteData();
          image.dispose();
          return data!.buffer.asUint8List();
        }))!;
      }

      final width = screen.width.toInt();
      final height = screen.height.toInt();
      final page = await pixels(null);
      final shown = await pixels(const ColoredBox(color: Colors.white));
      List<int> at(Uint8List image, double x, double y, int dx, int dy) {
        final i =
            (((y * height).floor() + dy) * width + (x * width).floor() + dx) *
            4;
        return image.sublist(i, i + 3);
      }

      expect(at(shown, 0.95, 0.2, 0, 0).first, greaterThan(240));
      // Whole from 0.68 across, going from 0.58 down, and even in between.
      for (final x in [0.05, 0.2, 0.34, 0.5, 0.62, 0.8, 0.97]) {
        for (final y in [0.05, 0.3, 0.55, 0.66, 0.8, 0.95]) {
          final share =
              (x / 0.68).clamp(0.0, 1.0) * ((1 - y) / 0.42).clamp(0.0, 1.0);
          final (sx, sy) = (0.36 + 0.64 * x, 0.7 * y);
          final before = at(page, sx, sy, 0, 0);
          final after = at(shown, sx, sy, 0, 0);
          for (var c = 0; c < 3; c++) {
            expect(
              after[c],
              closeTo(before[c] + (255 - before[c]) * share, 5),
              reason: '$x across, $y down: page $before, shown $after',
            );
          }
        }
      }
      for (var i = -6; i <= 6; i++) {
        for (final (x, y, dx, dy) in [
          (0.36, 0.05, i, 0),
          (0.36, 0.35, i, 0),
          (0.36, 0.65, i, 0),
          (0.45, 0.7, 0, i),
          (0.7, 0.7, 0, i),
          (0.99, 0.7, 0, i),
        ]) {
          final before = at(page, x, y, dx, dy);
          final after = at(shown, x, y, dx, dy);
          for (var c = 0; c < 3; c++) {
            expect(
              (after[c] - before[c]).abs(),
              lessThan(9),
              reason: '$x, $y, $i px: page $before, with the picture $after',
            );
          }
        }
      }
    });
  }
}
