import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../util/platform_detection.dart';
import '../navigation/route_lifecycle_observer.dart';

/// Keeps a page on Windows where it was while something opens over it and
/// closes again. A click opens a card without focusing it, so focus comes back
/// to the button at the top of the page, and the page would scroll up after
/// it. The next key or press of the mouse lets go.
class PcPageHold with RouteAware {
  ModalRoute<dynamic>? _route;
  bool _holding = false;
  bool _listening = false;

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
    _listen(false);
    _holding = true;
  }

  @override
  void didPopNext() => _listen(true);

  void _listen(bool on) {
    if (on == _listening) return;
    _listening = on;
    final keyboard = HardwareKeyboard.instance;
    final pointers = GestureBinding.instance.pointerRouter;
    if (on) {
      keyboard.addHandler(_onKey);
      pointers.addGlobalRoute(_onPointer);
    } else {
      keyboard.removeHandler(_onKey);
      pointers.removeGlobalRoute(_onPointer);
    }
  }

  void _letGo() {
    _holding = false;
    _listen(false);
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent) _letGo();
    return false;
  }

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) _letGo();
  }

  void dispose() {
    routeLifecycleObserver.unsubscribe(this);
    _listen(false);
  }
}
