/// How the server said an item would play, asked before Play was pressed.
///
/// Each answer belongs to one exact request and is used once, since it names
/// the play session the server made for it.
class PlaybackAnswers {
  PlaybackAnswers({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static final shared = PlaybackAnswers();

  static const freshFor = Duration(minutes: 5);
  static const _limit = 4;

  final DateTime Function() _clock;
  final _answers =
      <String, ({Future<Map<String, dynamic>> answer, DateTime at})>{};

  bool _isFresh(DateTime at) => _clock().difference(at) <= freshFor;

  /// Sends [ask] unless its answer is already here or on its way.
  void askOnce(String key, Future<Map<String, dynamic>> Function() ask) {
    final known = _answers.remove(key);
    if (known != null && _isFresh(known.at)) {
      _answers[key] = known;
      return;
    }
    if (_answers.length >= _limit) _answers.remove(_answers.keys.first);
    final answer = ask()..ignore();
    _answers[key] = (answer: answer, at: _clock());
  }

  /// The answer to [key], if it was asked for lately. A failed one throws.
  Future<Map<String, dynamic>?> take(String key) async {
    final known = _answers.remove(key);
    if (known == null || !_isFresh(known.at)) return null;
    return known.answer;
  }
}
