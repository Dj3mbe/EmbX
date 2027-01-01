import 'package:flutter/foundation.dart';

/// The buttons under the timeline, in their order from the left. Those of a
/// menu stand at the right.
enum TvControlsButton { playPause, returnToTitle, subtitles, audio, playback }

/// The rows that come up from under the buttons.
enum TvControlsRow { chapters, episodes, onDeck, info }

enum TvControlsPart {
  timeline,
  buttons,

  /// The button over the end of the timeline that comes by itself: Skip Intro
  /// or Return to.
  corner,
  rows,
}

/// Where the remote is in the TV player's controls.
///
/// The player keeps the keyboard focus and moves this instead, so a press
/// always counts from where the last one went, however late the screen is.
class TvControlsModel extends ChangeNotifier {
  TvControlsModel({this.firstCard});

  /// The card a row opens at, such as the chapter that plays.
  final int Function(TvControlsRow row)? firstCard;

  List<TvControlsButton> _buttons = const [TvControlsButton.playPause];
  Map<TvControlsRow, int> _rows = const {TvControlsRow.info: 1};
  bool _hasCorner = false;

  TvControlsPart _part = TvControlsPart.buttons;
  TvControlsButton _button = TvControlsButton.playPause;
  TvControlsRow? _row;
  bool _picking = false;

  /// The card each row was left at, until the controls close.
  final _cards = <TvControlsRow, int>{};

  List<TvControlsButton> get buttons => _buttons;
  List<TvControlsRow> get rows => [
    for (final MapEntry(key: row, value: count) in _rows.entries)
      if (count > 0) row,
  ];

  TvControlsPart get part => _part;

  /// The button with focus, or the one that had it last.
  TvControlsButton get button => _button;

  /// A place is being picked on the timeline.
  bool get picking => _picking;
  set picking(bool value) {
    if (value == _picking) return;
    _picking = value;
    if (value) _part = TvControlsPart.timeline;
    notifyListeners();
  }

  bool get onTimeline => _part == TvControlsPart.timeline;
  bool get onCorner => _part == TvControlsPart.corner;
  bool get rowsOpen => _part == TvControlsPart.rows;
  bool isOn(TvControlsButton button) =>
      _part == TvControlsPart.buttons && _button == button;

  /// The open row, or the one that opens first.
  TvControlsRow? get rowInView => rowsOpen ? _row : rows.firstOrNull;

  /// The card of [row] that has focus, or that will when the row opens.
  int cardOf(TvControlsRow row) {
    final count = _rows[row] ?? 0;
    if (count == 0) return 0;
    return (_cards[row] ?? firstCard?.call(row) ?? 0).clamp(0, count - 1);
  }

  /// What is there now, the rows from the top. A spot that has gone gives way
  /// to the nearest one.
  /// It tells nobody, since it runs while the controls are being built.
  void update({
    required List<TvControlsButton> buttons,
    required Map<TvControlsRow, int> rows,
    required bool hasCorner,
  }) {
    final below = [..._rows.keys].reversed.takeWhile((r) => r != _row).toSet();
    _buttons = buttons;
    _rows = rows;
    _hasCorner = hasCorner;
    if (!buttons.contains(_button)) _button = buttons.first;
    if (_part == TvControlsPart.corner && !hasCorner) {
      _part = TvControlsPart.buttons;
      _button = buttons.first;
    }
    if (_part == TvControlsPart.rows && (_rows[_row] ?? 0) == 0) {
      final left = this.rows;
      if (left.isEmpty) {
        _part = TvControlsPart.buttons;
      } else {
        _row = left.where(below.contains).firstOrNull ?? left.last;
      }
    }
  }

  void focusButton(TvControlsButton button) {
    _button = _buttons.contains(button) ? button : _buttons.first;
    _go(TvControlsPart.buttons);
  }

  /// To Pause, so that coming back to the buttons never opens a menu.
  void focusButtons() => focusButton(_buttons.first);

  void focusTimeline() => _go(TvControlsPart.timeline);

  void focusCorner() {
    if (_hasCorner) _go(TvControlsPart.corner);
  }

  void up() {
    switch (_part) {
      case TvControlsPart.timeline:
        if (!_picking) focusCorner();
      case TvControlsPart.corner:
        return;
      case TvControlsPart.buttons:
        _go(TvControlsPart.timeline);
      case TvControlsPart.rows:
        final at = rows.indexOf(_row!);
        at <= 0 ? focusButtons() : _openRow(rows[at - 1]);
    }
  }

  void down() {
    switch (_part) {
      case TvControlsPart.timeline:
        if (!_picking) focusButtons();
      case TvControlsPart.corner:
        _go(TvControlsPart.timeline);
      case TvControlsPart.buttons:
        if (rows.firstOrNull case final first?) _openRow(first);
      case TvControlsPart.rows:
        final next = rows.indexOf(_row!) + 1;
        if (next < rows.length) _openRow(rows[next]);
    }
  }

  /// Left (-1) or Right (1) among the buttons or a row's cards, stopping at
  /// the ends. The timeline takes those keys itself.
  void side(int direction) {
    switch (_part) {
      case TvControlsPart.timeline || TvControlsPart.corner:
        return;
      case TvControlsPart.buttons:
        final next = _buttons.indexOf(_button) + direction;
        if (next < 0 || next >= _buttons.length) return;
        _button = _buttons[next];
        notifyListeners();
      case TvControlsPart.rows:
        final row = _row!;
        final from = cardOf(row);
        final to = (from + direction).clamp(0, _rows[row]! - 1);
        if (to == from) return;
        _cards[row] = to;
        notifyListeners();
    }
  }

  /// Back from a row, to the buttons. False anywhere else.
  bool leaveRow() {
    if (!rowsOpen) return false;
    focusButtons();
    return true;
  }

  /// The controls closed: the next time they open on Pause, and each row at
  /// its own start.
  void reset() {
    _cards.clear();
    _row = null;
    _picking = false;
    focusButtons();
  }

  void _openRow(TvControlsRow row) {
    _row = row;
    _cards[row] = cardOf(row);
    _part = TvControlsPart.rows;
    notifyListeners();
  }

  void _go(TvControlsPart part) {
    _part = part;
    notifyListeners();
  }
}

/// A title left for another one by a pick in the player, and the way back.
class TvTitleReturn<T> {
  const TvTitleReturn({
    required this.itemId,
    required this.position,
    required this.queue,
    required this.index,
  });

  final String itemId;
  final Duration position;
  final List<T> queue;
  final int index;
}

/// The offer to go back to the title before, such as "Return to E1".
///
/// It stands for 30 s of play from the first picture, and never goes while
/// the controls are up. Another wrong pick still leads back to the first
/// title. A pick that doesn't start within a minute takes it back.
class TvTitleReturns<T> {
  TvTitleReturns({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static const _stands = Duration(seconds: 30);
  static const _startsWithin = Duration(seconds: 60);

  final DateTime Function() _now;
  bool get isOffered => _left != null;
  TvTitleReturn<T>? _left;
  String? _playing;
  DateTime? _pickedAt;
  Duration _rest = Duration.zero;
  bool _started = false;

  /// The way back while [itemId] plays.
  TvTitleReturn<T>? whilePlaying(String? itemId) =>
      itemId != null && itemId == _playing ? _left : null;

  /// The viewer picks [next] over [current].
  void picked(TvTitleReturn<T> current, String next) {
    final left = whilePlaying(current.itemId) ?? current;
    if (left.itemId == next) return clear();
    _left = left;
    _playing = next;
    _pickedAt = _now();
    _rest = _stands;
    _started = false;
  }

  /// Another item plays now. Ends an offer that isn't for it.
  void onItem(String? itemId) {
    if (_left != null && itemId != _playing) clear();
  }

  /// Counts [step] of [itemId] on screen. True when the offer has just ended.
  bool tick(
    String? itemId,
    Duration step, {
    required bool playing,
    required bool controlsShown,
  }) {
    if (_left == null) return false;
    if (!_started) {
      if (_now().difference(_pickedAt!) > _startsWithin) {
        clear();
        return true;
      }
      if (!playing || itemId != _playing) return false;
      _started = true;
    }
    if (playing && _rest > Duration.zero) _rest -= step;
    if (_rest > Duration.zero || controlsShown) return false;
    clear();
    return true;
  }

  void clear() {
    _left = null;
    _playing = null;
  }
}
