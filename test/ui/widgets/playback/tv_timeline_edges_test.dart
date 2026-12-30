import 'package:embx/ui/screens/playback/tv/tv_player_chrome.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const width = 1000.0;
  List<double> edges(List<double> chapters) =>
      TvTimelineBar.edgesFor(chapters, width);

  test('one short chapter leaves the other gaps', () {
    expect(edges([0, 0.25, 0.255, 0.5, 0.75]), [0, 250, 500, 750, 1000]);
  });

  test('a gap too close to either end is left out', () {
    expect(edges([0.005, 0.5, 0.995]), [0, 500, 1000]);
  });

  test('chapters in any order split the bar in order', () {
    expect(edges([0.5, 0.25]), [0, 250, 500, 1000]);
  });

  test('no chapters is one bar', () {
    expect(edges(const []), [0, 1000]);
    expect(edges([0]), [0, 1000]);
  });
}
