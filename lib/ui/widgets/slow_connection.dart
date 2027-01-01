import 'dart:async';

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../util/platform_detection.dart';
import '../../util/tv_ui_scale.dart';
import '../screens/browse/library_bk_panels.dart';
import 'embx_spinner.dart';

/// Says so when [child] has been [loading] for a while, with a button that asks
/// again. Loading carries on behind it, and [child] is back once it is done.
class SlowConnection extends StatefulWidget {
  const SlowConnection({
    super.key,
    required this.loading,
    required this.onRetry,
    required this.child,
    this.retryFocusNode,
    this.onShown,
    this.onUp,
  });

  static const patience = Duration(seconds: 15);

  final bool loading;
  final VoidCallback onRetry;
  final Widget child;
  final FocusNode? retryFocusNode;

  /// Takes care of the focus. Without it the button has it where nothing on
  /// the page does.
  final VoidCallback? onShown;
  final VoidCallback? onUp;

  @override
  State<SlowConnection> createState() => _SlowConnectionState();
}

class _SlowConnectionState extends State<SlowConnection> {
  final _ownNode = FocusNode(debugLabel: 'slow_connection_retry');
  Timer? _patience;
  bool _slow = false;

  FocusNode get _node => widget.retryFocusNode ?? _ownNode;

  @override
  void initState() {
    super.initState();
    if (widget.loading) _wait();
  }

  @override
  void didUpdateWidget(SlowConnection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading == oldWidget.loading) return;
    _patience?.cancel();
    _slow = false;
    if (widget.loading) _wait();
  }

  @override
  void dispose() {
    _patience?.cancel();
    _ownNode.dispose();
    super.dispose();
  }

  void _wait() {
    _patience?.cancel();
    _patience = Timer(SlowConnection.patience, () {
      setState(() => _slow = true);
      WidgetsBinding.instance.addPostFrameCallback((_) => _takeFocus());
    });
  }

  void _takeFocus() {
    if (!mounted || !_slow) return;
    if (widget.onShown case final onShown?) {
      onShown();
      return;
    }
    final focused = FocusManager.instance.primaryFocus;
    if ((focused == null || focused is FocusScopeNode) &&
        (ModalRoute.of(context)?.isCurrent ?? true)) {
      _node.requestFocus();
    }
  }

  void _retry() {
    setState(() => _slow = false);
    _wait();
    widget.onRetry();
  }

  @override
  Widget build(BuildContext context) {
    if (!_slow) return widget.child;
    final l10n = AppLocalizations.of(context);
    final phone = PlatformDetection.useMobileUi;
    final ink = AppColorScheme.onSurface;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: phone ? 40 : 77,
            child: EmbxSpinner(strokeWidth: phone ? 4 : 5),
          ),
          SizedBox(height: phone ? 20 : 26),
          Text(
            l10n.slowConnection,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ink,
              fontSize: phone ? 18 : 23,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.slowConnectionHint,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ink.withValues(alpha: 0.7),
              fontSize: phone ? 14 : 17,
            ),
          ),
          SizedBox(height: phone ? 20 : tvPx(40)),
          if (phone)
            FilledButton(onPressed: _retry, child: Text(l10n.tryAgain))
          else
            LibraryBkPill(
              focusNode: _node,
              icon: Icons.refresh,
              label: l10n.tryAgain,
              onTap: _retry,
              onUp: widget.onUp ?? () {},
              onDown: () {},
            ),
        ],
      ),
    );
  }
}
