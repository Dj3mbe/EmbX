import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:embx/ui/widgets/artwork_retry.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers with [picture], or fails with [error] when there is none.
class _Picture extends ImageProvider<_Picture> {
  _Picture({this.picture, this.error});

  final ui.Image? picture;
  final Object? error;

  @override
  Future<_Picture> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Picture key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(
        picture == null
            ? Future<ImageInfo>.error(error!)
            : SynchronousFuture(ImageInfo(image: picture!.clone())),
      );
}

void main() {
  const lost = SocketException('gone');
  const missing = HttpExceptionWithStatus(404, 'Invalid statusCode: 404');

  late int asked;
  setUp(() => asked = 0);

  Widget card(
    List<_Picture> answers, {
    Object error = lost,
    bool shown = true,
  }) => MaterialApp(
    home: TickerMode(
      enabled: shown,
      child: ArtworkRetry(
        error: error,
        image: () => answers[asked++],
        child: const Text('no picture'),
      ),
    ),
  );

  test('only what may pass by itself is asked for again', () {
    expect(ArtworkRetry.mayRecover(lost), isTrue);
    expect(ArtworkRetry.mayRecover(TimeoutException('slow')), isTrue);
    expect(
      ArtworkRetry.mayRecover(const HttpExceptionWithStatus(503, 'busy')),
      isTrue,
    );
    for (final status in [401, 404, 429]) {
      expect(
        ArtworkRetry.mayRecover(HttpExceptionWithStatus(status, 'no')),
        isFalse,
        reason: '$status',
      );
    }
    expect(ArtworkRetry.mayRecover(Exception('Invalid image data')), isFalse);
  });

  testWidgets('the picture shows once it arrives', (tester) async {
    final picture = (await tester.runAsync(
      () => createTestImage(cache: false),
    ))!;
    addTearDown(picture.dispose);
    await tester.pumpWidget(
      card([_Picture(error: lost), _Picture(picture: picture)]),
    );
    expect(find.text('no picture'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(asked, 1);
    expect(find.text('no picture'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(asked, 2);
    expect(find.text('no picture'), findsNothing);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('it stops after three tries', (tester) async {
    await tester.pumpWidget(
      card([for (var i = 0; i < 4; i++) _Picture(error: lost)]),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 20));
      await tester.pump();
    }
    expect(asked, 3);
    expect(find.text('no picture'), findsOneWidget);
  });

  testWidgets('a picture the server does not have is left alone', (
    tester,
  ) async {
    await tester.pumpWidget(card(const [], error: missing));
    await tester.pump(const Duration(minutes: 1));
    expect(asked, 0);
  });

  testWidgets('a covered page waits until it shows again', (tester) async {
    final picture = (await tester.runAsync(
      () => createTestImage(cache: false),
    ))!;
    addTearDown(picture.dispose);
    final answers = [_Picture(picture: picture)];
    await tester.pumpWidget(card(answers, shown: false));
    await tester.pump(const Duration(minutes: 1));
    expect(asked, 0);

    await tester.pumpWidget(card(answers));
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(asked, 1);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('a card that is gone asks no more', (tester) async {
    await tester.pumpWidget(card(const []));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
    expect(asked, 0);
  });
}
