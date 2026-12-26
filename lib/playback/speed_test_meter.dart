/// The arithmetic of Settings' connection speed test, apart from any I/O.
///
/// Times are milliseconds after the first byte of the response body. Bytes
/// count in the [windowMs] window they arrive in, and window 0, where the
/// connection is still ramping up, never counts. The rate is taken over the
/// last [settleWindows] complete windows. A transfer that ends before one
/// window after window 0 completes is averaged over the whole transfer, which
/// can only read low.
class SpeedTestMeter {
  SpeedTestMeter({
    required this.requestBytes,
    this.maxMs = 8000,
    this.settleWindows = 6,
  });

  static const windowMs = 500;
  static const _minBps = 100000;

  /// The size the test asked the server for.
  final int requestBytes;

  /// How long after the first byte the test reads at most.
  final int maxMs;

  /// How many complete windows the settled rate is taken over.
  final int settleWindows;

  final _closed = <int>[];
  int _openBytes = 0;
  int _totalBytes = 0;
  int? _endMs;
  bool _stopped = false;

  /// True once the test has read enough and further bytes are ignored.
  bool get stopped => _stopped;

  /// Closes every window that ended by [nowMs], so a window in which nothing
  /// arrived still counts as zero.
  void advanceTo(int nowMs) {
    while (!_stopped && (_closed.length + 1) * windowMs <= nowMs) {
      _closed.add(_openBytes);
      _openBytes = 0;
      if (_closed.length * windowMs >= maxMs) _stopped = true;
    }
  }

  /// [bytes] arrived at [atMs].
  void onBytes(int atMs, int bytes) {
    advanceTo(atMs);
    if (_stopped) return;
    _openBytes += bytes;
    _totalBytes += bytes;
  }

  /// The transfer ended at [atMs], its last byte.
  void onEnd(int atMs) {
    advanceTo(atMs);
    if (_stopped) return;
    _stopped = true;
    _endMs = atMs;
  }

  /// Bits per second, or null when nothing usable was measured.
  int? get bps {
    final counted = _closed.length > 1
        ? _closed.sublist(1).reversed.take(settleWindows).toList()
        : const <int>[];
    final int rate;
    if (counted.isNotEmpty) {
      rate = counted.reduce((a, b) => a + b) * 8000 ~/ (counted.length * windowMs);
    } else {
      final end = _endMs;
      if (end == null || _totalBytes < requestBytes) return null;
      rate = _totalBytes * 8000 ~/ (end < 1 ? 1 : end);
    }
    return rate < _minBps ? null : rate;
  }
}
