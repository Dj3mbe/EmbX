import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/util/focus/input_mode_tracker.dart';
import 'package:embx/util/platform_detection.dart';

/// The Focus Border Color the user picked. Theme Default follows the theme.
Color userFocusColor() {
  return Color(
    GetIt.instance<UserPreferences>().get(UserPreferences.focusColor).colorValue,
  );
}

mixin FocusStateMixin<T extends StatefulWidget> on State<T> {
  bool _focused = false;
  bool _hovered = false;

  bool get focused => _focused;
  bool get hovered => _hovered;
  /// A pointer left resting on a TV screen isn't focus.
  bool get showFocusBorder {
    if (PlatformDetection.isPc && InputModeTracker.pointerIsLive(context)) {
      return _hovered;
    }
    return _focused || (_hovered && !PlatformDetection.isTV);
  }
  
  Color get focusColor => userFocusColor();

  bool get cardFocusExpansion =>
      GetIt.instance<UserPreferences>().get(UserPreferences.cardFocusExpansion);

  void setFocused(bool value) => setState(() => _focused = value);
  void setHovered(bool value) => setState(() => _hovered = value);
}
