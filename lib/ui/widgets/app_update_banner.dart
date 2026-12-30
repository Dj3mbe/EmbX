import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:embx_design/embx_design.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/services/app_update_service.dart';
import '../../l10n/app_localizations.dart';
import '../../util/platform_detection.dart';
import '../navigation/app_router.dart';
import '../navigation/destinations.dart';
import 'embx_whats_new.dart';
import 'pc_update_dialog.dart';
import 'status_banner_pill.dart';

/// Floating glass pill announcing a newer GitHub release. Mirrors the offline
/// banner: slides in, auto-dismisses on a countdown, and stays non-focusable
/// on TV so it never steals d-pad focus from the content underneath.
class AppUpdateBanner extends StatefulWidget {
  /// Overrides the update lookup in tests. Defaults to the registered
  /// [AppUpdateService]'s cooldown-respecting check.
  final Future<DesktopUpdateInfo?> Function()? checkForUpdate;

  /// Stands in for the app's own router in tests.
  final GoRouter? router;

  const AppUpdateBanner({super.key, this.checkForUpdate, this.router});

  @override
  State<AppUpdateBanner> createState() => _AppUpdateBannerState();
}

class _AppUpdateBannerState extends State<AppUpdateBanner>
    with SingleTickerProviderStateMixin {
  static const _autoDismissDuration = Duration(seconds: 7);

  // Built in initState, not as field initializers: a banner that never becomes
  // visible would otherwise run them from dispose, and creating a ticker on a
  // deactivated element throws.
  late final AnimationController _entrance;
  late final CurvedAnimation _entranceCurve;

  DesktopUpdateInfo? _update;
  bool _dismissed = false;
  Timer? _autoDismissTimer;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _entranceCurve = CurvedAnimation(
      parent: _entrance,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    if (PlatformDetection.isPc) {
      _router.routerDelegate.addListener(_onPcPage);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_check());
    });
  }

  @override
  void dispose() {
    if (PlatformDetection.isPc) {
      _router.routerDelegate.removeListener(_onPcPage);
    }
    _autoDismissTimer?.cancel();
    _entranceCurve.dispose();
    _entrance.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      final check =
          widget.checkForUpdate ??
          GetIt.instance<AppUpdateService>().checkForUpdateIfDue;
      final update = await check();
      if (!mounted || update == null) return;
      if (PlatformDetection.isPc) {
        await _offerPcUpdate(update);
        return;
      }
      setState(() => _update = update);
      _entrance.forward();
      _autoDismissTimer = Timer(_autoDismissDuration, _dismiss);
    } catch (error) {
      _step = '$error';
    }
  }

  /// A window on Windows gets the card a TV's updater asks with, in the app's
  /// navigator, which this banner is outside of. The pages before Home replace
  /// each other and would take the card with them, so it waits for Home. Never
  /// over a video.
  Future<void> _offerPcUpdate(DesktopUpdateInfo update) async {
    _step = 'offered';
    _onPcPage();
    while (!_canOfferPcUpdate) {
      final moved = _pcPageMoved = Completer<void>();
      await moved.future;
      if (!mounted) return;
    }
    _step = 'at Home';
    await EmbxWhatsNew.homeHasFocus();
    _step = 'focused';
    if (!mounted) return;
    if (!_canOfferPcUpdate) return _offerPcUpdate(update);
    final page = _router.routerDelegate.navigatorKey.currentContext;
    if (page == null || !page.mounted) return;
    await showPcUpdate(page, update);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(FlagProperty('reachedHome', value: _reachedHome, ifTrue: 'reached Home', ifFalse: 'before Home'))
      ..add(DiagnosticsProperty('waits', _pcPageMoved))
      ..add(StringProperty('step', _step));
  }

  String _step = 'none';
  bool _reachedHome = false;
  Completer<void>? _pcPageMoved;

  GoRouter get _router => widget.router ?? appRouter;
  String get _path => _router.routerDelegate.currentConfiguration.uri.path;

  bool get _canOfferPcUpdate => _reachedHome && !_path.startsWith('/player/');

  void _onPcPage() {
    if (_path == Destinations.home) _reachedHome = true;
    final moved = _pcPageMoved;
    _pcPageMoved = null;
    moved?.complete();
  }

  Future<void> _dismiss() async {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    await _entrance.reverse();
    if (mounted) setState(() => _dismissed = true);
  }

  @override
  Widget build(BuildContext context) {
    final update = _update;
    if (update == null || _dismissed) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final isTv = PlatformDetection.useLeanbackUi;
    final tint = AppColorScheme.statusAvailable;

    final pill = StatusBannerPill(
      icon: Icons.system_update_alt_rounded,
      tint: tint,
      title: l10n.updateAvailableVersion(update.version),
      trailing: [
        if (isTv)
          BannerCountdownBar(duration: _autoDismissDuration, color: tint)
        else ...[
          BannerActionCapsule(
            label: l10n.download,
            tint: tint,
            onTap: () {
              unawaited(
                launchUrl(
                  update.downloadUri,
                  mode: LaunchMode.externalApplication,
                ),
              );
              unawaited(_dismiss());
            },
          ),
          const SizedBox(width: 2),
          IconButton(
            onPressed: _dismiss,
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: AppColorScheme.onSurface.withValues(alpha: 0.45),
            ),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ],
    );

    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, -0.4),
        end: Offset.zero,
      ).animate(_entranceCurve),
      child: FadeTransition(
        opacity: _entranceCurve,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: pill,
            ),
          ),
        ),
      ),
    );
  }
}
