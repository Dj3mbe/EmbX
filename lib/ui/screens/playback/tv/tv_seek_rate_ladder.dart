/// Speeds for hold-to-seek and how a held press climbs through them, as BK
/// and the Apple clients have them: a signed ladder of 1x to 32x, a 100 ms
/// tick, and two seconds of video per tick per step of rate.
abstract final class TvSeekRateLadder {
  static const tick = Duration(milliseconds: 100);
  static const secondsPerTickAt1x = 2.0;
  static const baseRate = 1;
  static const rates = [1, 2, 4, 8, 16, 32];

  /// A held press climbs 1, 2, 4, 8 on this beat while the controls are
  /// hidden. On the focused timeline it keeps its rate and taps change it.
  static const rampRates = [2, 4, 8];
  static const rampStep = Duration(milliseconds: 1200);

  /// How long a press lasts before it counts as a hold.
  static const holdThreshold = Duration(milliseconds: 300);

  /// Video covered by [rate] over [elapsed] of wall-clock time. Measured from
  /// the clock rather than counted in ticks, so a busy box that runs a tick
  /// late still moves at the speed shown.
  static Duration advance(int rate, Duration elapsed) => Duration(
    microseconds:
        (rate * secondsPerTickAt1x * 1e6 *
                elapsed.inMicroseconds /
                tick.inMicroseconds)
            .round(),
  );

  /// The rate next to [current] after a tap while seeking: a step [delta]
  /// along -32 … -1, 1 … 32, clamped at the ends. Stepping past 1x the other
  /// way reverses.
  static int bumped(int current, int delta) {
    final signed = [for (final r in rates.reversed) -r, ...rates];
    final index = signed.indexOf(current);
    if (index < 0) return current;
    return signed[(index + delta).clamp(0, signed.length - 1)];
  }
}
