import 'package:flutter/material.dart';

import '../../../util/platform_detection.dart';
import '../../widgets/settings/embx_settings_style.dart';

/// Wraps a category's first screen in the Settings panel. On a phone the
/// category pill above already names it, so that screen drops its title bar.
class SettingsCategoryRoot extends InheritedWidget {
  const SettingsCategoryRoot({super.key, required super.child});

  @override
  bool updateShouldNotify(SettingsCategoryRoot oldWidget) => false;
}

PreferredSizeWidget? buildSettingsAppBar(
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
    // BK's pane header. A section's first page carries its glyph and line;
    // the pages it opens show their title alone. Back leaves on a remote, so
    // there is no back arrow.
    final info = EmbxPaneInfo.maybeOf(context);
    return PreferredSize(
      preferredSize: Size.fromHeight(info == null ? 50 : 60),
      child: EmbxSettingsPaneHeader(
        icon: info?.icon,
        title: title,
        blurb: info?.blurb,
        actions: actions,
      ),
    );
  }
  return AppBar(
    title: title,
    actions: actions,
    leading: leading,
    scrolledUnderElevation: 0,
  );
}
