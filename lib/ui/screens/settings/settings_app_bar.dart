import 'package:flutter/material.dart';

import '../../../util/platform_detection.dart';

/// Wraps a category's first screen in the Settings panel. On a phone the
/// category pill above already names it, so that screen drops its title bar.
class SettingsCategoryRoot extends InheritedWidget {
  const SettingsCategoryRoot({super.key, required super.child});

  @override
  bool updateShouldNotify(SettingsCategoryRoot oldWidget) => false;
}

AppBar? buildSettingsAppBar(
  BuildContext context,
  Widget title, {
  List<Widget>? actions,
  Widget? leading,
}) {
  if (PlatformDetection.useMobileUi &&
      context.getInheritedWidgetOfExactType<SettingsCategoryRoot>() != null) {
    return null;
  }
  if (PlatformDetection.isTV) {
    // BK's pane header: a bold title flush with the rows under it, with no
    // back arrow, since the remote's Back key leaves.
    return AppBar(
      title: DefaultTextStyle.merge(
        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
        child: title,
      ),
      actions: actions,
      automaticallyImplyLeading: false,
      leadingWidth: 0,
      titleSpacing: 4,
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
    );
  }
  return AppBar(
    title: title,
    actions: actions,
    leading: leading,
    scrolledUnderElevation: 0,
  );
}
