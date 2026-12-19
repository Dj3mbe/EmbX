import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

/// BK's startup splash for EmbX: the logo with gold rays turning behind it,
/// for BK's four seconds while Home loads underneath. It starts as the launch
/// screen's still logo, so the hand-over shows no change of screen.
abstract final class StartupSplash {
  static final visible = ValueNotifier<bool>(true);

  /// How long it plays, as BK's splash video.
  static const length = Duration(seconds: 4);

  /// The longest it stays up when Home is still loading after [length].
  static const cap = Duration(seconds: 6);

  static final _shown = Stopwatch()..start();
  static Timer? _ending;

  /// Home (or a sign-in, PIN or warning screen) is ready: the splash ends
  /// once it has played [length]. Safe to call at any time, any number of
  /// times.
  static void finish() {
    if (!visible.value || _ending != null) return;
    final left = length - _shown.elapsed;
    _ending = Timer(left.isNegative ? Duration.zero : left, () {
      visible.value = false;
    });
  }
}

class StartupSplashOverlay extends StatelessWidget {
  const StartupSplashOverlay({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: StartupSplash.visible,
    builder: (context, visible, _) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: visible ? const _Splash() : const SizedBox.shrink(),
    ),
  );
}

class _Splash extends StatefulWidget {
  const _Splash();

  @override
  State<_Splash> createState() => _SplashState();
}

class _SplashState extends State<_Splash> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: StartupSplash.cap,
  )..forward();

  /// The rays fade in over the first 0.6 s, as BK's open from black.
  late final _raysIn = CurvedAnimation(
    parent: _clock,
    curve: const Interval(0, 0.1, curve: Curves.easeOut),
  );

  /// The rays turn slowly, about 12 degrees over BK's four seconds.
  late final _turn = Tween<double>(begin: 0, end: 1 / 20).animate(_clock);

  Timer? _cap;

  @override
  void initState() {
    super.initState();
    _cap = Timer(StartupSplash.cap, StartupSplash.finish);
  }

  @override
  void dispose() {
    _cap?.cancel();
    _raysIn.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final cover = sqrt(size.width * size.width + size.height * size.height);
    return AbsorbPointer(
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          alignment: Alignment.center,
          children: [
            OverflowBox(
              maxWidth: cover,
              maxHeight: cover,
              child: RepaintBoundary(
                child: FadeTransition(
                  opacity: _raysIn,
                  child: RotationTransition(
                    turns: _turn,
                    child: Image.asset(
                      'assets/images/embx_splash_rays.jpg',
                      width: cover,
                      height: cover,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.low,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              ),
            ),
            Image.asset(
              'assets/images/embx_launch_logo.png',
              scale: MediaQuery.devicePixelRatioOf(context),
            ),
          ],
        ),
      ),
    );
  }
}
