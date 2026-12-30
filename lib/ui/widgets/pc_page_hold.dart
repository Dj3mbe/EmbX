import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../util/platform_detection.dart';
import '../navigation/route_lifecycle_observer.dart';

/// Keeps a page on Windows where it was while something opens over it and
/// closes again. A click opens a card without focusing it, so focus comes back
/// to the button at the top of the page, and the page would scroll up after
/// it. The next key lets go.
class PcPageHold with RouteAware {
  ModalRoute<dynamic>? _route;
  bool _holding = false;

  bool get holding => _holding;

  /// Watches the route [context] is on. Does nothing on a TV or a phone.
  void follow(BuildContext context) {
    if (!PlatformDetection.isPc) return;
    final route = ModalRoute.of(context);
    if (route == null || route == _route) return;
    routeLifecycleObserver.unsubscribe(this);
    _route = route;
    routeLifecycleObserver.subscribe(this, route);
  }

  @override
  void didPushNext() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _holding = true;
  }

  @override
  void didPopNext() => HardwareKeyboard.instance.addHandler(_onKey);

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent) {
      _holding = false;
      HardwareKeyboard.instance.removeHandler(_onKey);
    }
    return false;
  }

  void dispose() {
    routeLifecycleObserver.unsubscribe(this);
    HardwareKeyboard.instance.removeHandler(_onKey);
  }
}
