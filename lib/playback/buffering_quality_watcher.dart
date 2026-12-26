import 'dart:async';

import 'package:playback_core/playback_core.dart';

/// Watches a playing stream for buffering that keeps coming back, for
/// Settings → Playback → Lower quality when buffering.
///
/// A stall counts once the stream has played a while and the wait lasts past
/// [_minStall]. Two stalls inside [_window], or one longer than [_longStall],
/// report [onStalling] once; [reset] arms it again for a new stream.
class BufferingQualityWatcher {
  BufferingQualityWatcher({
    required PlayerState state,
    required this.isSettling,
    required this.onStalling,
  }) : _state = state;

  final PlayerState _state;

  /// True while buffering is expected: a stream opening or a seek landing.
  final bool Function() isSettling;
  final void Function() onStalling;

  static const _playedBeforeCounting = Duration(seconds: 10);
  static const _minStall = Duration(seconds: 2);
  static const _longStall = Duration(seconds: 8);
  static const _window = Duration(minutes: 2);

  StreamSubscription<bool>? _sub;
  Timer? _longTimer;
  DateTime? _playingSince;
  DateTime? _stallStart;
  final _stalls = <DateTime>[];
  bool _reported = false;

  void start() {
    _sub ??= _state.bufferingStream.listen(_onBuffering);
  }

  /// Forgets what was seen, for a new stream or a new quality.
  void reset() {
    _longTimer?.cancel();
    _playingSince = null;
    _stallStart = null;
    _stalls.clear();
    _reported = false;
  }

  void dispose() {
    _longTimer?.cancel();
    unawaited(_sub?.cancel());
    _sub = null;
  }

  void _onBuffering(bool buffering) {
    final now = DateTime.now();
    if (!buffering) {
      _longTimer?.cancel();
      final start = _stallStart;
      _stallStart = null;
      if (_state.isPaused) return;
      _playingSince ??= now;
      if (start != null && now.difference(start) >= _minStall) {
        _countStall(now);
      }
      return;
    }
    final playingSince = _playingSince;
    if (_reported ||
        _state.isPaused ||
        isSettling() ||
        playingSince == null ||
        now.difference(playingSince) < _playedBeforeCounting) {
      return;
    }
    _stallStart = now;
    _longTimer?.cancel();
    _longTimer = Timer(_longStall, _report);
  }

  void _countStall(DateTime now) {
    _stalls
      ..add(now)
      ..removeWhere((at) => now.difference(at) > _window);
    if (_stalls.length >= 2) _report();
  }

  void _report() {
    if (_reported) return;
    _reported = true;
    onStalling();
  }
}

/// The bitrate one step below what [currentMbps] or, with no cap, the
/// stream's own [sourceMbps] allows, or null when nothing lower is offered.
int? lowerBitrateStepMbps({int? currentMbps, int? sourceMbps}) {
  const steps = [40, 20, 12, 8, 4, 2];
  final ceiling = currentMbps ?? sourceMbps;
  if (ceiling == null) return steps[1];
  for (final step in steps) {
    if (step < ceiling * 0.75) return step;
  }
  return null;
}

/// Whether a video this size is 4K, which this server can't transcode, so
/// lowering its quality would fail instead of helping. Wide crops of 4K count.
bool isUltraHd({int? width, int? height}) =>
    (width ?? 0) >= 3000 || (height ?? 0) >= 2000;
