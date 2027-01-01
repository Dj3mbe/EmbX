import 'package:flutter_test/flutter_test.dart';

import 'package:embx/ui/screens/playback/tv/tv_controls.dart';
import 'package:embx/ui/screens/playback/tv/tv_controls_model.dart';

const _all = [
  TvControlsButton.playPause,
  TvControlsButton.subtitles,
  TvControlsButton.audio,
  TvControlsButton.playback,
];

TvControlsModel _model({
  List<TvControlsButton> buttons = _all,
  int chapters = 8,
  int episodes = 3,
  bool hasCorner = false,
  int Function(TvControlsRow row)? firstCard,
}) => TvControlsModel(firstCard: firstCard)
  ..update(
    buttons: buttons,
    rows: {
      TvControlsRow.chapters: chapters,
      TvControlsRow.episodes: episodes,
      TvControlsRow.info: 1,
    },
    hasCorner: hasCorner,
  );

void main() {
  group('moves', () {
    test('opens on Pause', () {
      expect(_model().isOn(TvControlsButton.playPause), isTrue);
    });

    test('Up from the buttons is the timeline, and Down goes back to Pause, '
        'so no menu is under it', () {
      final model = _model()
        ..side(1)
        ..side(1)
        ..up();
      expect(model.onTimeline, isTrue);
      model.down();
      expect(model.isOn(TvControlsButton.playPause), isTrue);
    });

    test('the buttons stop at both ends', () {
      final model = _model()..side(-1);
      expect(model.isOn(TvControlsButton.playPause), isTrue);
      for (var i = 0; i < 9; i++) {
        model.side(1);
      }
      expect(model.isOn(TvControlsButton.playback), isTrue);
    });

    test('the corner is above the timeline, when there is one', () {
      final model = _model(hasCorner: true)
        ..up()
        ..up();
      expect(model.onCorner, isTrue);
      model.down();
      expect(model.onTimeline, isTrue);
      expect((_model()..up()..up()).onTimeline, isTrue);
    });

    test('the rows come in the order they are given', () {
      final model = _model()
        ..update(
          buttons: _all,
          rows: const {
            TvControlsRow.episodes: 2,
            TvControlsRow.chapters: 8,
            TvControlsRow.info: 1,
          },
          hasCorner: false,
        )
        ..down();
      expect(model.rowInView, TvControlsRow.episodes);
      model.down();
      expect(model.rowInView, TvControlsRow.chapters);
    });

    test('Down walks the rows in order and stops at the last', () {
      final model = _model()..down();
      expect(model.rowInView, TvControlsRow.chapters);
      model.down();
      expect(model.rowInView, TvControlsRow.episodes);
      model
        ..down()
        ..down();
      expect(model.rowInView, TvControlsRow.info);
      model
        ..up()
        ..up()
        ..up();
      expect(model.isOn(TvControlsButton.playPause), isTrue);
    });

    test('a row with nothing in it is not there', () {
      final model = _model(chapters: 0, episodes: 0)..down();
      expect(model.rowInView, TvControlsRow.info);
      expect(model.rows, [TvControlsRow.info]);
    });

    test('a row opens at its first card and is left where it was', () {
      final model = _model(
        firstCard: (row) => row == TvControlsRow.chapters ? 4 : 0,
      )..down();
      expect(model.cardOf(TvControlsRow.chapters), 4);
      model
        ..side(1)
        ..up()
        ..down();
      expect(model.cardOf(TvControlsRow.chapters), 5);
      model
        ..reset()
        ..down();
      expect(model.cardOf(TvControlsRow.chapters), 4);
    });

    test('quick presses all count, whatever has been drawn', () {
      final model = _model()
        ..down()
        ..side(1)
        ..side(1)
        ..down()
        ..side(1)
        ..up()
        ..side(-1);
      expect(model.rowInView, TvControlsRow.chapters);
      expect(model.cardOf(TvControlsRow.chapters), 1);
      expect(model.cardOf(TvControlsRow.episodes), 1);
    });

    test('Back leaves a row for the buttons and nothing else', () {
      final model = _model()..down();
      expect(model.leaveRow(), isTrue);
      expect(model.isOn(TvControlsButton.playPause), isTrue);
      expect(model.leaveRow(), isFalse);
    });

    test('Up and Down stay on the timeline while a place is picked', () {
      final model = _model(hasCorner: true)..picking = true;
      model
        ..up()
        ..down();
      expect(model.onTimeline, isTrue);
    });
  });

  group('what goes away', () {
    test('a button that goes gives way to Pause', () {
      final model = _model()
        ..focusButton(TvControlsButton.audio)
        ..update(
          buttons: const [TvControlsButton.playPause, TvControlsButton.playback],
          rows: const {TvControlsRow.info: 1},
          hasCorner: false,
        );
      expect(model.isOn(TvControlsButton.playPause), isTrue);
    });

    test('the corner gives way to the buttons', () {
      final model = _model(hasCorner: true)
        ..focusCorner()
        ..update(
          buttons: _all,
          rows: const {TvControlsRow.info: 1},
          hasCorner: false,
        );
      expect(model.part, TvControlsPart.buttons);
    });

    test('a row that goes gives way to the one under it', () {
      final model = _model()
        ..down()
        ..update(
          buttons: _all,
          rows: const {TvControlsRow.episodes: 2, TvControlsRow.info: 1},
          hasCorner: false,
        );
      expect(model.rowInView, TvControlsRow.episodes);
    });

    test('a shorter row keeps its focus on a card', () {
      final model = _model(firstCard: (_) => 7)
        ..down()
        ..update(
          buttons: _all,
          rows: const {TvControlsRow.chapters: 3, TvControlsRow.info: 1},
          hasCorner: false,
        );
      expect(model.cardOf(TvControlsRow.chapters), 2);
    });
  });

  group('subtitles', () {
    double covered({
      bool shown = true,
      bool rowsOpen = false,
      bool previewing = false,
      bool peeking = false,
    }) => TvControlsMetrics.covered(
      shown: shown,
      rowsOpen: rowsOpen,
      previewing: previewing,
      peeking: peeking,
    );

    test('rise with the controls, and further with an open row', () {
      expect(covered(shown: false), 0);
      expect(covered(shown: false, peeking: true), lessThan(covered()));
      expect(covered(rowsOpen: true), greaterThan(covered()));
      expect(covered(previewing: true), greaterThan(covered()));
    });
  });

  group('the title before', () {
    late DateTime now;
    late TvTitleReturns<String> returns;
    TvTitleReturn<String> at(String id) => TvTitleReturn(
      itemId: id,
      position: const Duration(minutes: 5),
      queue: [id],
      index: 0,
    );
    bool tick({bool playing = true, bool shown = false, String id = 'two'}) =>
        returns.tick(
          id,
          const Duration(seconds: 10),
          playing: playing,
          controlsShown: shown,
        );

    setUp(() {
      now = DateTime(2027);
      returns = TvTitleReturns(now: () => now);
    });

    test('is offered only while the one picked plays', () {
      returns.picked(at('one'), 'two');
      expect(returns.whilePlaying('two')?.itemId, 'one');
      expect(returns.whilePlaying('one'), isNull);
      returns.onItem('three');
      expect(returns.isOffered, isFalse);
    });

    test('a second wrong pick still leads back to the first', () {
      returns
        ..picked(at('one'), 'two')
        ..picked(at('two'), 'three');
      expect(returns.whilePlaying('three')?.itemId, 'one');
    });

    test('picking the first title again ends it', () {
      returns
        ..picked(at('one'), 'two')
        ..picked(at('two'), 'one');
      expect(returns.isOffered, isFalse);
    });

    test('goes after thirty seconds of play', () {
      returns.picked(at('one'), 'two');
      expect(tick(), isFalse);
      expect(tick(playing: false), isFalse);
      expect(tick(), isFalse);
      expect(tick(), isTrue);
      expect(returns.isOffered, isFalse);
    });

    test('never goes while the controls are up', () {
      returns.picked(at('one'), 'two');
      for (var i = 0; i < 9; i++) {
        expect(tick(shown: true), isFalse);
      }
      expect(tick(), isTrue);
    });

    test('a pick that never starts takes it back', () {
      returns.picked(at('one'), 'two');
      now = now.add(const Duration(seconds: 61));
      expect(tick(playing: false), isTrue);
    });
  });
}
