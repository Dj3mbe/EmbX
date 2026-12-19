import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/playback/buffering_quality_watcher.dart';
import 'package:moonfin/playback/speed_test_meter.dart';

void main() {
  group('SpeedTestMeter', () {
    test('skips the ramp-up window and averages the settled ones', () {
      final meter = SpeedTestMeter(requestBytes: 100000000);
      meter.onBytes(100, 100000);
      for (var t = 500; t <= 3400; t += 100) {
        meter.onBytes(t, 125000);
      }
      meter.advanceTo(3500);
      expect(meter.bps, 10000000);
    });

    test('counts a window with no bytes as zero', () {
      final meter = SpeedTestMeter(requestBytes: 100000000);
      meter.onBytes(0, 1000);
      meter.onBytes(600, 625000);
      meter.advanceTo(1600);
      expect(meter.bps, 5000000);
    });

    test('averages a transfer that ends before a settled window', () {
      final meter = SpeedTestMeter(requestBytes: 1000000);
      meter.onBytes(0, 500000);
      meter.onBytes(200, 500000);
      meter.onEnd(200);
      expect(meter.bps, 40000000);
    });

    test('reports nothing for a transfer that ended short', () {
      final meter = SpeedTestMeter(requestBytes: 1000000);
      meter.onBytes(0, 1000);
      meter.onEnd(100);
      expect(meter.bps, isNull);
    });

    test('stops at its limit', () {
      final meter = SpeedTestMeter(requestBytes: 100000000, maxMs: 1500);
      meter.advanceTo(2000);
      expect(meter.stopped, isTrue);
    });
  });

  test('isUltraHd flags 4K and wide 4K crops, not 1080p', () {
    expect(isUltraHd(width: 3840, height: 2160), isTrue);
    expect(isUltraHd(width: 3840, height: 1600), isTrue);
    expect(isUltraHd(width: 1920, height: 1080), isFalse);
    expect(isUltraHd(), isFalse);
  });
}
