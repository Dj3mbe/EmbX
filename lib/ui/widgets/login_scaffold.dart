import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart';

import '../../util/platform_detection.dart';
import 'overlay_sheet.dart';
import 'settings/embx_settings_style.dart';

const _kCardRadius = 20.0;
const _kCardMaxWidth = 700.0;
const _kEmbxCardColor = Color(0xCC111528);
const _kEmbxCardBorderColor = Color(0x33FFFFFF);

class LoginScaffold extends StatelessWidget {
  final double maxWidth;
  final Widget child;
  final Widget? header;
  final Widget? footer;

  const LoginScaffold({
    super.key,
    this.maxWidth = _kCardMaxWidth,
    this.header,
    this.footer,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isEmbx = ThemeRegistry.active.id == ThemeRegistry.embxId;
    final cardColor = isEmbx
        ? _kEmbxCardColor
        : AppColorScheme.surface.withAlpha(0xCC);
    final cardBorder = isEmbx
        ? Border.all(color: _kEmbxCardBorderColor)
        : Border.fromBorderSide(ThemeRegistry.active.borders.cardBorder);
    return LoginBackdrop(
      child: Align(
        alignment: const Alignment(0, -0.6),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?header,
                Container(
                  decoration: PlatformDetection.isTV
                      ? EmbxPanel.decoration(radius: _kCardRadius)
                      : BoxDecoration(
                          color: cardColor,
                          borderRadius: AppRadius.circular(_kCardRadius),
                          border: cardBorder,
                        ),
                  padding: const EdgeInsets.all(32),
                  child: child,
                ),
                ?footer,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The sign-in pages' background, for a page that lays itself out rather
/// than sitting in [LoginScaffold]'s card.
class LoginBackdrop extends StatelessWidget {
  final Widget child;

  const LoginBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // On TV, Settings' Theatre Glass canvas, so sign-in matches it.
    if (PlatformDetection.isTV) {
      return Scaffold(
        backgroundColor: EmbxSettingsMetrics.background,
        body: EmbxSettingsCanvas(child: SafeArea(child: child)),
      );
    }
    final isEmbx = ThemeRegistry.active.id == ThemeRegistry.embxId;
    final gradientColors = isEmbx
        ? const [Color(0xFF0a0a0a), Color(0xFF1a1a2e), Color(0xFF16213e)]
        : [
            AppColorScheme.background,
            AppColorScheme.surfaceVariant,
            AppColorScheme.surface,
          ];
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
        ),
        child: SafeArea(child: child),
      ),
    );
  }
}

/// Sign-in pages are opened with go, so the router has nothing to pop and Back
/// would offer to exit the app, or on newer Android close it outright. This
/// hands Back to [onBack] instead, unless a dialog sits on top of the page.
class SignInBackScope extends StatefulWidget {
  final VoidCallback onBack;
  final Widget child;

  const SignInBackScope({super.key, required this.onBack, required this.child});

  @override
  State<SignInBackScope> createState() => _SignInBackScopeState();
}

class _SignInBackScopeState extends State<SignInBackScope> {
  @override
  void initState() {
    super.initState();
    InlineBackInterceptor.push(_handleBack);
  }

  @override
  void dispose() {
    InlineBackInterceptor.remove(_handleBack);
    super.dispose();
  }

  bool _handleBack() {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return false;
    widget.onBack();
    return true;
  }

  // The scope is what makes Android hand Back to the app on a first page.
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _handleBack();
    },
    child: widget.child,
  );
}
