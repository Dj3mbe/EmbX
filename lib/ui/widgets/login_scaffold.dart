import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart';

import '../../l10n/app_localizations.dart';
import '../../util/platform_detection.dart';
import '../screens/detail/phone/phone_detail_parts.dart';
import '../theme/focus_foreground.dart';
import 'embx_spinner.dart';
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
                      : PlatformDetection.useMobileUi
                      ? LoginPhoneCard.decoration()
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
    if (PlatformDetection.useMobileUi) {
      return Scaffold(
        backgroundColor: LoginPhoneCard.page,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const PhoneGlow(),
            SafeArea(child: child),
          ],
        ),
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

/// The TV canvas's glow of the accent from above the top, on a phone.
class PhoneGlow extends StatelessWidget {
  const PhoneGlow({super.key});

  @override
  Widget build(BuildContext context) {
    final accent = AppColorScheme.accent;
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1.16),
            radius: 1.3,
            colors: [
              accent.withValues(alpha: 0.22),
              accent.withValues(alpha: 0.07),
              accent.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ),
        ),
      ),
    );
  }
}

/// A sign-in page on a phone: the logo over [child], or beside it when the
/// phone is on its side.
class LoginPhonePage extends StatelessWidget {
  const LoginPhonePage({
    super.key,
    required this.child,
    this.logoHeight = 132,
    this.onBack,
    this.footer,
  });

  final Widget child;
  final double logoHeight;
  final VoidCallback? onBack;
  final Widget? footer;

  static const _contentWidth = 440.0;
  static const _backHeight = 58.0;

  @override
  Widget build(BuildContext context) {
    final back = onBack == null
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: PhoneRoundButton(
              icon: Icons.arrow_back,
              label: AppLocalizations.of(context).back,
              onTap: onBack!,
            ),
          );
    final logo = Image.asset(
      'assets/images/logo_and_text.png',
      height: logoHeight,
    );
    final content = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _contentWidth),
      child: child,
    );
    return LoginBackdrop(
      child: LayoutBuilder(
        builder: (context, constraints) => PhoneDetail.isWide(context)
            ? Stack(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(child: logo),
                            if (footer case final footer?) ...[
                              const SizedBox(height: 20),
                              footer,
                            ],
                          ],
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(8, 16, 28, 16),
                            child: content,
                          ),
                        ),
                      ),
                    ],
                  ),
                  ?back,
                ],
              )
            : SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            height: _backHeight,
                            child: back == null
                                ? null
                                : Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: back,
                                  ),
                          ),
                          if (onBack == null) const SizedBox(height: 34),
                          logo,
                          const SizedBox(height: 40),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: content,
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: footer,
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

/// A server, or Add Server, on a phone's sign-in page.
class LoginPhoneCard extends StatelessWidget {
  const LoginPhoneCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.onLongPress,
    this.highlighted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Edged in the accent, for the likeliest pick.
  final bool highlighted;

  static const _radius = 16.0;

  static bool get _embx => ThemeRegistry.active.id == ThemeRegistry.embxId;
  static Color get page => _embx ? Colors.black : AppColorScheme.background;
  static Color get ink => _embx ? Colors.white : AppColorScheme.onSurface;

  static BoxDecoration decoration() => BoxDecoration(
    color: ink.withValues(alpha: 0.045),
    borderRadius: BorderRadius.circular(_radius),
    border: Border.all(color: ink.withValues(alpha: 0.12)),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: ink.withValues(alpha: highlighted ? 0.07 : 0.045),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_radius),
        side: BorderSide(
          color: highlighted
              ? AppColorScheme.accent.withValues(alpha: 0.6)
              : ink.withValues(alpha: 0.12),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 25, color: AppColorScheme.accent),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ink.withValues(alpha: 0.6),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right,
                size: 21,
                color: ink.withValues(alpha: 0.78),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A phone's main pill: sends the sign-in form, or takes the avatar. Busy, it shows a spinner.
class LoginPhoneButton extends StatelessWidget {
  const LoginPhoneButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.focusNode,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool busy;

  static const height = 50.0;

  @override
  Widget build(BuildContext context) {
    final fill = AppColorScheme.buttonFocused;
    final text = readableOnFocusFill(fill);
    return FilledButton(
      focusNode: focusNode,
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: fill,
        foregroundColor: text,
        disabledBackgroundColor: fill.withValues(alpha: 0.5),
        disabledForegroundColor: text,
        minimumSize: const Size.fromHeight(height),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      child: busy
          ? SizedBox.square(
              dimension: 20,
              child: EmbxSpinner(strokeWidth: 2, color: text),
            )
          : Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

/// A labelled box to type in. A password can be shown while typing it.
class LoginPhoneField extends StatefulWidget {
  const LoginPhoneField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.enabled,
    required this.textInputAction,
    required this.onSubmitted,
    this.password = false,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final bool enabled;
  final bool password;
  final TextInputAction textInputAction;
  final ValueChanged<String> onSubmitted;

  @override
  State<LoginPhoneField> createState() => _LoginPhoneFieldState();
}

class _LoginPhoneFieldState extends State<LoginPhoneField> {
  late bool _hidden = widget.password;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ink = LoginPhoneCard.ink;
    OutlineInputBorder edge(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: width),
        );
    final resting = edge(ink.withValues(alpha: 0.12));
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 7),
            child: ExcludeSemantics(
              child: Text(
                widget.label,
                style: TextStyle(
                  color: ink.withValues(alpha: 0.78),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Semantics(
            label: widget.label,
            child: TextField(
              controller: widget.controller,
              focusNode: widget.focusNode,
              enabled: widget.enabled,
              obscureText: _hidden,
              autocorrect: false,
              enableSuggestions: !widget.password,
              textInputAction: widget.textInputAction,
              onSubmitted: widget.onSubmitted,
              cursorColor: AppColorScheme.accent,
              style: TextStyle(color: ink, fontSize: 16),
              decoration: InputDecoration(
                filled: true,
                fillColor: ink.withValues(alpha: 0.06),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                border: resting,
                enabledBorder: resting,
                disabledBorder: resting,
                focusedBorder: edge(AppColorScheme.accent, 1.5),
                suffixIcon: widget.password
                    ? IconButton(
                        tooltip: _hidden
                            ? l10n.showPassword
                            : l10n.hidePassword,
                        onPressed: () => setState(() => _hidden = !_hidden),
                        icon: Icon(
                          _hidden ? Icons.visibility : Icons.visibility_off,
                          size: 21,
                          color: ink.withValues(alpha: 0.9),
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ],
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

  /// Shows a back arrow in the corner in a window on Windows. Off for a page
  /// that has one of its own.
  final bool pcArrow;

  const SignInBackScope({
    super.key,
    required this.onBack,
    required this.child,
    this.pcArrow = true,
  });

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
    child: PlatformDetection.isPc && widget.pcArrow
        ? Stack(
            fit: StackFit.expand,
            children: [
              widget.child,
              Positioned(
                left: 28,
                top: 24,
                child: EmbxPcBack(onPressed: _handleBack),
              ),
            ],
          )
        : widget.child,
  );
}
