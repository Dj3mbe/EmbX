import 'dart:async';

import 'package:flutter/material.dart';
import 'package:moonfin_design/moonfin_design.dart' show AppColorScheme;

/// The EmbX logo over everything from launch until Home has rows to show,
/// as BK's startup splash plays until its root is ready. It starts as the
/// launch screen's still logo, so the hand-over shows no change of screen.
abstract final class StartupSplash {
  static final visible = ValueNotifier<bool>(true);

  /// The longest it stays up, whatever is still loading.
  static const cap = Duration(seconds: 6);

  /// Takes the splash down. Safe to call at any time, any number of times.
  static void finish() {
    if (!visible.value) return;
    // Callers can be mid-build; the overlay rebuilds on the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => visible.value = false);
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}

class StartupSplashOverlay extends StatelessWidget {
  const StartupSplashOverlay({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: StartupSplash.visible,
    builder: (context, visible, _) =>
        visible ? const _Splash() : const SizedBox.shrink(),
  );
}

class _Splash extends StatefulWidget {
  const _Splash();

  @override
  State<_Splash> createState() => _SplashState();
}

class _SplashState extends State<_Splash> with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  Timer? _cap;

  @override
  void initState() {
    super.initState();
    // A short still beat first, as the launch screen left it.
    Future.delayed(const Duration(milliseconds: 250), () {
      if (mounted) unawaited(_sweep.repeat());
    });
    _cap = Timer(StartupSplash.cap, StartupSplash.finish);
  }

  @override
  void dispose() {
    _cap?.cancel();
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      'assets/images/embx_launch_logo.png',
      scale: MediaQuery.devicePixelRatioOf(context),
    );
    final accent = AppColorScheme.accent;
    return AbsorbPointer(
      child: ColoredBox(
        color: Colors.black,
        child: Center(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _sweep,
              child: logo,
              builder: (context, child) {
                final t = _sweep.value;
                // A band of light in the theme accent crosses the logo.
                return ShaderMask(
                  blendMode: BlendMode.srcATop,
                  shaderCallback: (bounds) => LinearGradient(
                    begin: Alignment(-1 + 3 * t - 1, -0.3),
                    end: Alignment(-1 + 3 * t, 0.3),
                    colors: [
                      Colors.transparent,
                      accent.withValues(alpha: 0.55),
                      Colors.transparent,
                    ],
                    stops: const [0.2, 0.5, 0.8],
                  ).createShader(bounds),
                  child: child,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
