import 'dart:async';

final _backgroundKey = Object();
final _scopeKey = Object();

/// What a screen still has to load. Once it is closed, its requests that
/// haven't gone out are dropped instead of sent, and with [stopsRunning] the
/// ones still waiting for an answer are given up too. One [within] another
/// closes with it.
class RequestScope {
  RequestScope({this.stopsRunning = false, RequestScope? within})
    : _within = within {
    within?.whenClosed.then((_) => close());
  }

  final bool stopsRunning;
  final RequestScope? _within;

  final _closing = Completer<void>();
  bool get isClosed => _closing.isCompleted || (_within?.isClosed ?? false);
  Future<void> get whenClosed => _closing.future;

  void close() {
    if (!_closing.isCompleted) _closing.complete();
  }
}

/// Runs [body] with every server request it starts belonging to [scope].
Future<T> runInRequestScope<T>(
  Future<T> Function() body,
  RequestScope scope,
) => runZoned(body, zoneValues: {_scopeKey: scope});

/// Runs [body] with every server request it starts marked as background
/// work, which waits behind requests from the screen in front for a slot.
/// With a [scope], closing it drops the ones still waiting.
Future<T> runAsBackgroundRequests<T>(
  Future<T> Function() body, {
  RequestScope? scope,
}) => runZoned(
  body,
  zoneValues: {_backgroundKey: true, _scopeKey: ?scope},
);

/// Whether the request starting now came from inside
/// [runAsBackgroundRequests].
bool get isBackgroundRequest => Zone.current[_backgroundKey] == true;

/// The scope of the request starting now, if it has one.
RequestScope? get currentRequestScope =>
    Zone.current[_scopeKey] as RequestScope?;
