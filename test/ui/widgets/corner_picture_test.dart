import 'dart:typed_data';

import 'package:embx/preference/preference_constants.dart';
import 'package:embx/ui/widgets/corner_picture.dart';
import 'package:embx/ui/widgets/embx_spinner.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The sky behind Young Sheldon, where a hard end to a fade shows most.
const _blue = Color(0xFF8FB4F0);

void main() {
  tearDown(() => PlatformDetection.setTvMode(false));

  for (final platform in const [TargetPlatform.android, TargetPlatform.windows]) {
    for (final screen in const [Size(1920, 1080), Size(1366, 768), Size(1001, 643)]) {
      testWidgets('a title page fades to black evenly, $platform $screen', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = platform;
        PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
        PlatformDetection.setTvMode(true);
        tester.view.physicalSize = screen;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final boundary = GlobalKey();
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: boundary,
              child: const ColoredBox(
                color: Colors.black,
                child: CornerPicture(
                  fade: CornerFade.title,
                  page: Colors.black,
                  child: ColoredBox(color: _blue),
                ),
              ),
            ),
          ),
        );
        debugDefaultTargetPlatformOverride = null;
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final Uint8List image = (await tester.runAsync(() async {
          final picture = await render.toImage();
          final data = await picture.toByteData();
          picture.dispose();
          return data!.buffer.asUint8List();
        }))!;
        final width = screen.width.toInt();
        final height = screen.height.toInt();
        int blue(int x, int y) => image[(y * width + x) * 4 + 2];

        // Black beside the picture and under it, and the picture itself whole.
        expect(blue(width ~/ 4, height ~/ 3), 0);
        expect(blue(width - 5, (height * 0.8).toInt()), 0);
        expect(blue(width - 5, height ~/ 10), closeTo(240, 1));

        void even(List<int> line, String name) {
          for (var i = 1; i < line.length; i++) {
            final step = line[i] - line[i - 1];
            expect(step, inInclusiveRange(-1, 4), reason: '$name at $i');
          }
          // The brightness may not turn a corner anywhere: that is the band.
          const span = 24;
          for (var i = span * 2; i < line.length; i++) {
            final bend =
                (line[i] - line[i - span]) -
                (line[i - span] - line[i - span * 2]);
            expect(bend.abs(), lessThan(12), reason: '$name bends at $i');
          }
        }

        for (final y in [0.02, 0.2, 0.45, 0.6]) {
          final row = (y * height).toInt();
          even([for (var x = 0; x < width; x++) blue(x, row)], 'row $y');
        }
        for (final x in [0.5, 0.7, 0.98]) {
          final column = (x * width).toInt();
          even([
            for (var y = height - 1; y >= 0; y--) blue(column, y),
          ], 'column $x');
        }
      });
    }
  }

  testWidgets('a page waits with the player\'s spinner on a TV', (
    tester,
  ) async {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    PlatformDetection.setTvMode(true);
    await tester.pumpWidget(const MaterialApp(home: PageSpinner()));
    expect(tester.getSize(find.byType(EmbxSpinner)), const Size(77, 77));
  });
}
