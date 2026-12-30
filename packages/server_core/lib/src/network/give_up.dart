import 'dart:async';

import 'package:dio/dio.dart';

import 'request_priority.dart';

/// How long Play waits for the server to say how a title plays. A file the
/// server hasn't read yet is read first, which can take minutes.
const playAnswerWait = Duration(minutes: 3);

/// Runs [body] and throws a [TimeoutException] when it isn't done after
/// [limit]. Unlike [Future.timeout] alone, its server requests are stopped
/// then too, so they no longer hold a slot. Closing the scope around it stops
/// them as well.
Future<T> giveUpAfter<T>(Duration limit, Future<T> Function() body) {
  final scope = RequestScope(stopsRunning: true, within: currentRequestScope);
  return runInRequestScope(body, scope).timeout(
    limit,
    onTimeout: () {
      scope.close();
      throw TimeoutException('No answer in time', limit);
    },
  );
}

/// Whether [error] means the server was reached but didn't answer in time.
/// A connection that failed, an error it sent and a stopped request don't
/// count.
bool isNoAnswer(Object error) =>
    error is TimeoutException ||
    error is DioException && error.type == DioExceptionType.receiveTimeout;
