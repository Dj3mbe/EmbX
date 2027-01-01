import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../preference/user_preferences.dart';
import '../../util/platform_detection.dart';

const rainbowBarGradient = LinearGradient(
  colors: [
    Color(0xFFFF3B30),
    Color(0xFFFF9500),
    Color(0xFFFFD60A),
    Color(0xFF30D158),
    Color(0xFF0A84FF),
    Color(0xFFAF52DE),
  ],
);

/// How far a title has been watched, along the foot of its card: in the accent
/// colour, or the rainbow of the player's bar when that is on.
class WatchProgressLine extends StatelessWidget {
  const WatchProgressLine({
    super.key,
    required this.value,
    required this.background,
    this.height = 4,
  });

  final double value;
  final Color background;
  final double height;

  @override
  Widget build(BuildContext context) {
    final line = LinearProgressIndicator(
      value: value,
      minHeight: height,
      backgroundColor: background,
      color: AppColorScheme.accent,
    );
    // Phones have no rainbow, in the player either.
    if (PlatformDetection.useMobileUi ||
        !GetIt.instance.isRegistered<UserPreferences>()) {
      return line;
    }
    final prefs = GetIt.instance<UserPreferences>();
    return ListenableBuilder(
      listenable: prefs,
      child: line,
      builder: (context, line) =>
          prefs.get(UserPreferences.rainbowProgressBar)
          ? Container(
              height: height,
              color: background,
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: value.clamp(0.0, 1.0),
                heightFactor: 1,
                child: const DecoratedBox(
                  decoration: BoxDecoration(gradient: rainbowBarGradient),
                ),
              ),
            )
          : line!,
    );
  }
}
