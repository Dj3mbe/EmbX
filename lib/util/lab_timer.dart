import 'package:flutter/material.dart';

import 'embx_build.dart';

/// EmbX Lab's stopwatch: times the waits a user feels (opening a page,
/// starting a video) and shows the latest ones in a corner. Does nothing in
/// EmbX itself.
abstract final class LabTimer {
  static final _running = <String, Stopwatch>{};

  /// The latest results, newest first.
  static final results = ValueNotifier<List<String>>(const []);

  static void start(String key) {
    if (!isEmbxLab) return;
    _running[key] = Stopwatch()..start();
  }

  /// Records [label] with the time since [key] started and keeps it running,
  /// to show which step of a wait takes the time.
  static void lap(String key, String label) {
    if (!isEmbxLab) return;
    final watch = _running[key];
    if (watch == null) return;
    _record(label, watch);
  }

  /// Seconds since [key] started, or null when it isn't running.
  static double? elapsed(String key) {
    if (!isEmbxLab) return null;
    final watch = _running[key];
    return watch == null ? null : watch.elapsedMilliseconds / 1000;
  }

  /// Records [label] with the time since [key] started, once per start.
  static void stop(String key, String label) {
    if (!isEmbxLab) return;
    final watch = _running.remove(key);
    if (watch == null) return;
    _record(label, watch);
  }

  /// Records a plain [line] with no time, for what a step ended up doing.
  /// Lines starting with [replacing] are dropped first, so a status that
  /// changes keeps one line.
  static void note(String line, {String? replacing}) {
    if (!isEmbxLab) return;
    if (replacing != null) {
      results.value = [
        for (final old in results.value)
          if (!old.startsWith(replacing)) old,
      ];
    }
    _push(line);
  }

  static void _record(String label, Stopwatch watch) {
    final seconds = (watch.elapsedMilliseconds / 1000).toStringAsFixed(2);
    _push('$label  ${seconds}s');
  }

  static void _push(String line) {
    results.value = [line, ...results.value.take(5)];
  }
}

/// The corner readout of [LabTimer]'s results.
class LabTimerReadout extends StatelessWidget {
  const LabTimerReadout({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ValueListenableBuilder<List<String>>(
      valueListenable: LabTimer.results,
      builder: (context, lines, _) {
        if (lines.isEmpty) return const SizedBox.shrink();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < lines.length; i++)
                Text(
                  lines[i],
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: i == 0 ? 1 : 0.6),
                    fontSize: 13,
                    fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}
