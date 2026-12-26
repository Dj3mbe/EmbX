import 'package:dio/dio.dart';

import '../../util/platform_detection.dart';

/// Hands error reports to the embx-reports Worker, which files each error once
/// in a private GitHub repo. The Worker holds the GitHub key; the app has none.
class ErrorReportClient {
  ErrorReportClient({required this.app, required this.version, Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: 'https://embx-reports.dddrumzzz.workers.dev',
              connectTimeout: const Duration(seconds: 5),
              sendTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
              validateStatus: (_) => true,
            ),
          );

  /// The name this build was published under, such as "EmbX Dec 25 v1".
  static const _label = String.fromEnvironment('EMBX_LABEL');

  final String app;
  final String version;
  final Dio _dio;

  Future<bool> send(String signature, String text) async {
    final response = await _dio.post<Object?>(
      '/report',
      data: {
        'signature': signature,
        'app': app,
        'version': version,
        'label': _label,
        'device': PlatformDetection.deviceModel ?? 'unknown',
        'text': text,
      },
    );
    final status = response.statusCode ?? 0;
    // One the Worker can't read never will be, so it isn't kept either.
    return (status >= 200 && status < 300) || status == 400 || status == 413;
  }
}
