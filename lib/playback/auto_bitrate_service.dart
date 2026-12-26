import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/offline/connectivity_aware_media_server_client.dart';
import '../data/services/log_service.dart';
import '../data/services/media_server_client_factory.dart';
import 'speed_test_meter.dart';

/// Measures what the link to the active server can carry, so an Auto bitrate
/// setting means a measured ceiling. A request is never left without one.
///
/// Emby serves a throwaway body from BitrateTest, and the time it takes to
/// arrive gives bits per second.
///
/// Each server address keeps its last measurement across launches.
class AutoBitrateService {
  AutoBitrateService(this._clientFactory);

  final MediaServerClientFactory _clientFactory;

  /// Each probe after the first runs only when the one before beat its entry
  /// in [_nextProbeAboveBps], so a slow link answers on a small body and a
  /// fast one gets a body big enough to time.
  static const _probeBytes = [500000, 1000000, 3000000];
  static const _nextProbeAboveBps = [500000, 20000000];

  static const _requestTimeout = Duration(seconds: 8);
  static const _probeBudget = Duration(seconds: 5);
  static const _cacheLifetime = Duration(minutes: 15);
  static const _storeKey = 'auto_bitrate_measurements';

  /// The ceiling the bitrate setting starts on, used when nothing could be
  /// measured.
  static const _fallbackBps = 120000000;

  /// Jellyfin reads the ceiling into a 32 bit int, and a server on the same
  /// machine measures faster than that holds.
  static const _maxBps = 2147483647;

  /// Leaves room under what the link actually managed, since a stream has to
  /// share it with everything else the device is doing.
  static const _safetyFactor = 0.8;

  final _cache = <String, ({int bps, DateTime measuredAt})>{};
  final _inFlight = <String, Future<int?>>{};
  late final Future<void> _loaded = _load();

  /// Bits per second to cap the active server's streams at, measured now
  /// unless the saved measurement is recent, or null offline or with no
  /// server, where there's nothing to cap.
  Future<int?> measuredBpsForActiveServer() async {
    final client = _measurableClient();
    if (client == null) return null;
    await _loaded;

    final key = client.baseUrl;
    final cached = _cache[key];
    if (cached != null &&
        DateTime.now().difference(cached.measuredAt) < _cacheLifetime) {
      return cached.bps;
    }

    // One measurement per server at a time, so a burst of plays does not
    // spend the link on its own tests.
    return _inFlight[key] ??= _measure(client).whenComplete(() {
      _inFlight.remove(key);
    });
  }

  /// The last measurement saved for the active server however old it is, or
  /// the starting ceiling before the first one. Never runs a test.
  Future<int?> savedBpsForActiveServer() async {
    final client = _measurableClient();
    if (client == null) return null;
    await _loaded;
    return _cache[client.baseUrl]?.bps ?? _fallbackBps;
  }

  /// What the link to the active server managed at the last measurement,
  /// before the safety margin, with when it was taken. Null before the first
  /// one or with no server to measure. Never runs a test.
  Future<({int bps, DateTime measuredAt})?> lastMeasurement() async {
    final client = _measurableClient();
    if (client == null) return null;
    await _loaded;
    final saved = _cache[client.baseUrl];
    if (saved == null) return null;
    return (bps: (saved.bps / _safetyFactor).round(), measuredAt: saved.measuredAt);
  }

  /// What four downloads at once managed in the last Settings test, before
  /// the safety margin, for comparison only: playback reads one stream, so
  /// Auto goes by the single reading.
  int? lastParallelBps;

  /// Settings' speed test: measures the active server's link now, whatever
  /// was saved, and returns the new measurement, or null when nothing could
  /// be measured. [compare] adds the four-at-once reading.
  Future<({int bps, DateTime measuredAt})?> testNow({
    bool compare = true,
  }) async {
    final client = _measurableClient();
    if (client == null) return null;
    await _loaded;
    final key = client.baseUrl;
    final before = _cache[key]?.measuredAt;
    await (_inFlight[key] ??= _measureForTest(client, compare: compare).whenComplete(() {
      _inFlight.remove(key);
    }));
    final after = _cache[key];
    if (after == null || after.measuredAt == before) return null;
    return (bps: (after.bps / _safetyFactor).round(), measuredAt: after.measuredAt);
  }

  MediaServerClient? _measurableClient() {
    if (_clientFactory.clients.isEmpty) return null;
    // Offline playback would otherwise wait out the probe's timeout before
    // the local file starts.
    if (shouldUseOfflineCatalog()) return null;
    // The signed in server, since the newest client the factory made can be
    // another saved server's.
    final client = _clientFactory.clientForServerOrActive(null);
    if (!client.features.supportsBandwidthTest) return null;
    return client;
  }

  Future<void> _load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_storeKey);
      if (raw == null) return;
      (jsonDecode(raw) as Map<String, dynamic>).forEach((url, entry) {
        if (entry case [final int bps, final int measuredAt]) {
          _cache[url] = (
            bps: bps,
            measuredAt: DateTime.fromMillisecondsSinceEpoch(measuredAt),
          );
        }
      });
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      await (await SharedPreferences.getInstance()).setString(
        _storeKey,
        jsonEncode({
          for (final MapEntry(:key, :value) in _cache.entries)
            key: [value.bps, value.measuredAt.millisecondsSinceEpoch],
        }),
      );
    } catch (_) {}
  }

  /// Runs [sample] over the probe sizes and returns the last rate it got, or
  /// null when the first probe failed.
  @visibleForTesting
  static Future<int?> stepThroughProbes(
    Future<int?> Function(int bytes) sample,
  ) async {
    int? bps;
    for (var i = 0; i < _probeBytes.length; i++) {
      final measured = await sample(_probeBytes[i]);
      if (measured == null) break;
      bps = measured;
      if (i < _nextProbeAboveBps.length && measured < _nextProbeAboveBps[i]) {
        break;
      }
    }
    return bps;
  }

  /// How the last Settings test measured, for EmbX Lab: the method, what
  /// each download got, how long the reading took and how many ended early.
  String? lastTestMethod;

  /// The Settings test: one BitrateTest download, which is what a stream
  /// gets and what Auto uses, then four at once on one clock, as BK's test
  /// reads, shown beside it. Falls back to the short probes playback starts
  /// with.
  Future<int?> _measureForTest(
    MediaServerClient client, {
    required bool compare,
  }) async {
    lastTestMethod = null;
    lastParallelBps = null;
    final single = await _measureDownloads(client, 1);
    if (single != null) {
      if (!compare) return single;
      final singleMethod = lastTestMethod;
      final parallel = await _measureDownloads(client, 4, store: false);
      lastParallelBps = parallel;
      lastTestMethod = [singleMethod, lastTestMethod].nonNulls.join('; ');
      return single;
    }
    final failed = lastTestMethod;
    lastTestMethod = failed == null
        ? 'short probes'
        : 'short probes (download failed: $failed)';
    return _measure(client);
  }

  static const _testBytes = 100000000;

  /// Times [streams] downloads at once. With [store] the reading becomes the
  /// server's saved ceiling and the margined rate is returned; without, the
  /// raw rate is returned and nothing is saved.
  Future<int?> _measureDownloads(
    MediaServerClient client,
    int streams, {
    bool store = true,
  }) async {
    final log = GetIt.instance<LogService>();
    log.log(LogCategory.playback, 'Speed test: measuring, $streams streams');
    final base = client.baseUrl.endsWith('/')
        ? client.baseUrl.substring(0, client.baseUrl.length - 1)
        : client.baseUrl;
    final _DownloadReading reading;
    try {
      reading = await _readInBackground(
        _DownloadTest(
          url: '$base/Playback/BitrateTest?size=$_testBytes',
          headers: serverAuthHeaders(client),
          streams: streams,
          requestBytes: _testBytes,
          timeout: _requestTimeout,
          maxMs: streams > 1 ? 7000 : 8000,
        ),
      );
    } catch (e) {
      lastTestMethod = 'background read failed ($e)';
      return null;
    }
    final failure = reading.failure;
    if (failure != null) {
      log.log(LogCategory.playback, 'Speed test: stream failed ($failure)');
    }
    final mb = reading.received.fold<int>(0, (sum, b) => sum + b) ~/ 1000000;
    final seconds = (reading.elapsedMs / 1000).toStringAsFixed(1);
    final early = reading.endedEarly == 0
        ? ''
        : ', ${reading.endedEarly} ended early';
    lastTestMethod =
        '${streams == 1 ? '1 stream' : '$streams streams'} $mb MB '
        'in $seconds s$early';
    if (reading.received.contains(0)) return null;
    final measured = reading.bps;
    if (measured == null) return null;
    if (!store) return measured;
    final bps = min((measured * _safetyFactor).round(), _maxBps);
    _cache[client.baseUrl] = (bps: bps, measuredAt: DateTime.now());
    unawaited(_save());
    log.log(LogCategory.playback, 'Speed test: measured ${measured}bps');
    return bps;
  }

  /// Static, so the isolate's closure carries the request and nothing of the
  /// service.
  static Future<_DownloadReading> _readInBackground(_DownloadTest test) =>
      Isolate.run(() => _readDownloads(test));

  Future<int> _measure(MediaServerClient client) async {
    // The probe runs on its own client, so without these lines it is
    // invisible in the network log and a start waiting on it looks hung.
    final log = GetIt.instance<LogService>();
    log.log(LogCategory.playback, 'Auto bitrate: measuring');
    final base = client.baseUrl.endsWith('/')
        ? client.baseUrl.substring(0, client.baseUrl.length - 1)
        : client.baseUrl;

    final dio = Dio(
      BaseOptions(
        responseType: ResponseType.stream,
        receiveTimeout: _requestTimeout,
        connectTimeout: _requestTimeout,
        // Send the same Authorization header the server clients use.
        headers: serverAuthHeaders(client),
      ),
    );

    try {
      final measured = await stepThroughProbes(
        (bytes) =>
            _sample(dio, '$base/Playback/BitrateTest?size=$bytes', bytes, log),
      );
      if (measured == null) {
        log.log(
          LogCategory.playback,
          'Auto bitrate: nothing measured, using ${_fallbackBps}bps',
        );
        return _fallbackBps;
      }
      final bps = min((measured * _safetyFactor).round(), _maxBps);
      _cache[client.baseUrl] = (bps: bps, measuredAt: DateTime.now());
      unawaited(_save());
      log.log(LogCategory.playback, 'Auto bitrate: measured ${bps}bps');
      return bps;
    } finally {
      dio.close();
    }
  }

  /// Times one body from the moment its headers arrive, so the connection
  /// setup and the server's own turnaround don't count against the link.
  /// Past [_probeBudget] it stops reading and times what came.
  Future<int?> _sample(
    Dio dio,
    String url,
    int bytes,
    LogService log,
  ) async {
    try {
      final response = await dio.get<ResponseBody>(url);
      final body = response.data;
      if (body == null) return null;

      final stopwatch = Stopwatch()..start();
      var received = 0;
      var outOfTime = false;
      await for (final chunk in body.stream.timeout(_requestTimeout)) {
        received += chunk.length;
        if (stopwatch.elapsed >= _probeBudget) {
          outOfTime = true;
          break;
        }
      }
      final seconds = stopwatch.elapsedMicroseconds / 1000000;
      // A body that ended short on its own measures the server giving up,
      // not the link.
      if (!outOfTime && received < bytes ~/ 4) return null;
      if (received == 0 || seconds <= 0) return null;
      return (received * 8 / seconds).round();
    } catch (e) {
      log.log(
        LogCategory.playback,
        'Auto bitrate: $bytes byte probe failed ($e)',
      );
      return null;
    }
  }
}

/// One Settings download test, in plain values that can cross to a background
/// isolate.
class _DownloadTest {
  const _DownloadTest({
    required this.url,
    required this.headers,
    required this.streams,
    required this.requestBytes,
    required this.timeout,
    required this.maxMs,
  });

  final String url;
  final Map<String, String> headers;
  final int streams;
  final int requestBytes;
  final Duration timeout;
  final int maxMs;
}

/// What a [_DownloadTest] read: bytes per stream, the shared clock's time,
/// streams that ended before the meter was done, the rate, and the first
/// error a stream hit.
class _DownloadReading {
  const _DownloadReading({
    required this.received,
    required this.elapsedMs,
    required this.endedEarly,
    required this.bps,
    required this.failure,
  });

  final List<int> received;
  final int elapsedMs;
  final int endedEarly;
  final int? bps;
  final String? failure;
}

/// Reads [test.streams] downloads at once on one clock, from the first byte
/// any of them gets. It runs in its own isolate, so the chunks of a fast link
/// are counted off the UI thread, which Home and the page animations share.
Future<_DownloadReading> _readDownloads(_DownloadTest test) async {
  final dio = Dio(
    BaseOptions(
      responseType: ResponseType.stream,
      receiveTimeout: test.timeout,
      connectTimeout: test.timeout,
      headers: test.headers,
    ),
  );
  final meter = SpeedTestMeter(
    requestBytes: test.requestBytes * test.streams,
    maxMs: test.maxMs,
  );
  final clock = Stopwatch();
  final received = List.filled(test.streams, 0);
  var endedEarly = 0;
  String? failure;

  Future<void> read(int index) async {
    try {
      final response = await dio.get<ResponseBody>(test.url);
      final body = response.data;
      if (body == null) return;
      await for (final chunk in body.stream.timeout(test.timeout)) {
        if (meter.stopped) break;
        if (!clock.isRunning) clock.start();
        meter.onBytes(clock.elapsedMilliseconds, chunk.length);
        received[index] += chunk.length;
        if (meter.stopped) {
          // The others are cut off rather than read to their next chunk.
          dio.close(force: true);
          break;
        }
      }
      if (!meter.stopped) endedEarly++;
    } catch (e) {
      if (!meter.stopped) failure ??= '$e';
    }
  }

  try {
    await Future.wait([for (var i = 0; i < test.streams; i++) read(i)]);
    if (!meter.stopped) meter.onEnd(clock.elapsedMilliseconds);
    return _DownloadReading(
      received: received,
      elapsedMs: clock.elapsedMilliseconds,
      endedEarly: endedEarly,
      bps: meter.bps,
      failure: failure,
    );
  } finally {
    dio.close(force: true);
  }
}
