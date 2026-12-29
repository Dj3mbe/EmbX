import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:server_core/server_core.dart';
import 'package:test/test.dart';

void main() {
  const limit = Duration(milliseconds: 200);

  group('giveUpAfter', () {
    late HttpServer server;
    late Dio dio;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      // Anything under /hang is taken and never answered.
      server.listen((request) async {
        if (request.uri.path.startsWith('/hang')) return;
        request.response.statusCode = HttpStatus.noContent;
        await request.response.close();
      });
      dio = Dio(
        BaseOptions(baseUrl: 'http://${server.address.address}:${server.port}'),
      );
      configureServerDio(dio);
    });

    tearDown(() async {
      dio.close(force: true);
      await server.close(force: true);
    });

    Future<Object?> outcome(Future<Object?> work) =>
        work.then<Object?>((r) => r, onError: (Object e) => e);

    test('stops the requests, so their slots are free at once', () async {
      // More than all the slots there are.
      final given = await Future.wait([
        for (var i = 0; i < 12; i++)
          outcome(giveUpAfter(limit, () => dio.get<void>('/hang$i'))),
      ]);
      expect(given, everyElement(isA<TimeoutException>()));

      final after = await dio
          .get<void>('/after')
          .timeout(const Duration(seconds: 5));
      expect(after.statusCode, HttpStatus.noContent);
    });

    test('keeps an answer that is in time', () async {
      final response = await giveUpAfter(
        const Duration(seconds: 5),
        () => dio.get<void>('/quick'),
      );
      expect(response.statusCode, HttpStatus.noContent);
    });

    test('closing the scope around it stops it', () async {
      final around = RequestScope(stopsRunning: true);
      final work = outcome(
        runInRequestScope(
          () => giveUpAfter(
            const Duration(minutes: 1),
            () => dio.get<void>('/hang'),
          ),
          around,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      around.close();
      expect(
        await work.timeout(const Duration(seconds: 5)),
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.cancel,
        ),
      );
    });
  });

  test('a scope within another closes with it, not the other way', () {
    final around = RequestScope();
    final first = RequestScope(within: around);
    final second = RequestScope(within: around);
    first.close();
    expect(around.isClosed, isFalse);
    expect(second.isClosed, isFalse);
    around.close();
    expect(second.isClosed, isTrue);
    expect(second.whenClosed, completes);
  });

  test('only an answer that took too long is no answer', () {
    final options = RequestOptions(path: '/');
    DioException error(DioExceptionType type) =>
        DioException(requestOptions: options, type: type);

    expect(isNoAnswer(TimeoutException('')), isTrue);
    expect(isNoAnswer(error(DioExceptionType.receiveTimeout)), isTrue);
    for (final type in DioExceptionType.values) {
      if (type == DioExceptionType.receiveTimeout) continue;
      expect(isNoAnswer(error(type)), isFalse, reason: type.name);
    }
    expect(isNoAnswer(Exception('no')), isFalse);
  });
}
