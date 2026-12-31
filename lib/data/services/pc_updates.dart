import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import '../../util/platform_detection.dart';
import 'app_update_service.dart';

/// Updates for EmbX on Windows. They come from a release of their own, never
/// from the latest one, which is the TV's.
abstract final class PcUpdates {
  /// The release this copy was built for: the tests, or the one for everyone.
  /// It takes updates from no other, so the two never cross.
  static const tag = String.fromEnvironment(
    'EMBX_WINDOWS_RELEASE',
    defaultValue: 'windows-test',
  );
  static const forEveryone = 'embx-windows';

  /// [version] as Support & About shows it. A copy that takes the tests says
  /// so, since both install as the same app.
  static String versionLabel(String version, {String release = tag}) =>
      PlatformDetection.isPc && release != forEveryone
      ? '$version Test'
      : version;

  static const releasePath = '/repos/Dj3mbe/EmbX/releases/tags/$tag';
  static const fileName = 'EmbX-Windows-Setup.exe';

  static const _downloads =
      'https://github.com/Dj3mbe/EmbX/releases/download/$tag/';

  /// The installer a [release] from GitHub carries, or null when it has none.
  /// Its version is the end of its name, since its tag never changes.
  static DesktopUpdateInfo? read(Map<String, dynamic> release) {
    final version = RegExp(
      r'(\d+\.\d+\.\d+)\s*$',
    ).firstMatch('${release['name'] ?? ''}')?.group(1);
    final assets = release['assets'];
    if (version == null || assets is! List) return null;
    for (final asset in assets) {
      if (asset is! Map || asset['name'] != fileName) continue;
      final address = '${asset['browser_download_url'] ?? ''}';
      if (!address.startsWith(_downloads)) return null;
      final digest = '${asset['digest'] ?? ''}';
      return DesktopUpdateInfo(
        version: version,
        downloadUri: Uri.parse(address),
        releaseNotesUrl: '${release['html_url'] ?? ''}',
        sha256: digest.startsWith('sha256:') ? digest.substring(7) : null,
      );
    }
    return null;
  }

  static Future<DesktopUpdateInfo?> latest() async {
    final client = HttpClient()
      ..userAgent = 'EmbX-Updater'
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(
        Uri.https('api.github.com', releasePath),
      );
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      if (response.statusCode != HttpStatus.ok) return null;
      final release = jsonDecode(await utf8.decodeStream(response));
      return release is Map<String, dynamic> ? read(release) : null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Downloads [update]'s installer, reporting how far it is from 0 to 1, and
  /// returns it once it's all there and the file GitHub published. Null when
  /// [cancelled] turns true on the way.
  static Future<File?> download(
    DesktopUpdateInfo update, {
    required void Function(double done) onProgress,
    required bool Function() cancelled,
  }) async {
    final folder = await getTemporaryDirectory();
    final file = File('${folder.path}${Platform.pathSeparator}$fileName');
    final client = HttpClient()
      ..userAgent = 'EmbX-Updater'
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(update.downloadUri);
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw PcUpdateException(
          'The download server answered HTTP ${response.statusCode}.',
        );
      }
      final total = response.contentLength;
      var done = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk in response.timeout(
          const Duration(seconds: 30),
        )) {
          if (cancelled()) return null;
          sink.add(chunk);
          done += chunk.length;
          if (total > 0) onProgress(done / total);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (cancelled()) return null;
      final expected = update.sha256;
      final whole = expected == null
          ? total <= 0 || done == total
          : '${await sha256.bind(file.openRead()).first}' == expected;
      if (!whole) {
        throw const PcUpdateException("The download didn't arrive whole.");
      }
      return file;
    } finally {
      client.close(force: true);
    }
  }

  /// Hands over to [installer], which replaces EmbX once it has closed and
  /// opens it again.
  static Future<Never> install(File installer) async {
    await Process.start(installer.path, const [
      '/SILENT',
      '/NORESTART',
    ], mode: ProcessStartMode.detached);
    exit(0);
  }

  /// What went wrong, in words.
  static String reason(Object error) => switch (error) {
    PcUpdateException(:final message) => message,
    TimeoutException() => 'The download timed out.',
    SocketException() || HttpException() || HandshakeException() =>
      "No internet connection, or GitHub couldn't be reached.",
    FileSystemException() => "The download couldn't be saved on this PC.",
    ProcessException() => "Windows didn't open the installer.",
    _ => 'The download failed (${error.runtimeType}).',
  };
}

class PcUpdateException implements Exception {
  const PcUpdateException(this.message);

  final String message;
}
