import 'package:flutter/material.dart';

import '../../../util/platform_detection.dart';
import '../pc_scrollbar.dart';
import 'embx_settings_style.dart';

/// Opens [page] over the whole screen in BK's Settings look, as BK opens its
/// Home Sections editor. Pages and pickers opened from it keep that look,
/// since they open on its own navigator, and Back closes them first.
Future<T?> pushEmbxFullScreen<T>(BuildContext context, Widget page) =>
    Navigator.of(context, rootNavigator: true).push<T>(
      PageRouteBuilder<T>(
        pageBuilder: (_, _, _) => _EmbxFullScreen(page: page),
        transitionDuration: const Duration(milliseconds: 160),
        reverseTransitionDuration: const Duration(milliseconds: 130),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );

/// BK's full-screen editor frame: 48dp by 24dp margins, at most 824dp wide.
abstract final class EmbxFullScreenMetrics {
  static const padding = EdgeInsets.fromLTRB(58, 29, 58, 0);
  static const maxWidth = 989.0;

  static const phonePadding = EdgeInsets.fromLTRB(
    EmbxPhoneMetrics.side,
    8,
    EmbxPhoneMetrics.side,
    0,
  );
}

class _EmbxFullScreen extends StatefulWidget {
  const _EmbxFullScreen({required this.page});

  final Widget page;

  @override
  State<_EmbxFullScreen> createState() => _EmbxFullScreenState();
}

class _EmbxFullScreenState extends State<_EmbxFullScreen> {
  final _navigator = GlobalKey<NavigatorState>();

  void _back() {
    final navigator = _navigator.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    } else {
      Navigator.of(context).pop();
    }
  }

  Widget _margins({required Widget child}) => PlatformDetection.useMobileUi
      ? SafeArea(
          bottom: false,
          child: Padding(
            padding: EmbxFullScreenMetrics.phonePadding,
            child: child,
          ),
        )
      : Padding(padding: EmbxFullScreenMetrics.padding, child: child);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: EmbxSettingsScope(
        child: Theme(
          data: Theme.of(context).copyWith(
            scaffoldBackgroundColor: Colors.transparent,
          ),
          child: EmbxSettingsCanvas(
            child: Material(
              type: MaterialType.transparency,
              child: _margins(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: EmbxFullScreenMetrics.maxWidth,
                    ),
                    child: PcScrollbar.everywhere(
                      Navigator(
                        key: _navigator,
                        onGenerateRoute: (_) => PageRouteBuilder<void>(
                          pageBuilder: (_, _, _) => widget.page,
                          transitionDuration: Duration.zero,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
