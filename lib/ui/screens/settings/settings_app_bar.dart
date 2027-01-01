import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';

import '../../../util/platform_detection.dart';
import '../../widgets/settings/embx_settings_style.dart';

/// Wraps a category's first screen in the Settings panel. On a phone the
/// header above already names it, so that screen drops its title bar.
class SettingsCategoryRoot extends InheritedWidget {
  const SettingsCategoryRoot({super.key, required super.child});

  @override
  bool updateShouldNotify(SettingsCategoryRoot oldWidget) => false;
}

/// Over a phone's Settings, whose own header has the Back button. The pages in
/// it name themselves in a plain line.
class SettingsPhoneFrame extends InheritedWidget {
  const SettingsPhoneFrame({super.key, required super.child});

  static bool holds(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SettingsPhoneFrame>() != null;

  @override
  bool updateShouldNotify(SettingsPhoneFrame oldWidget) => false;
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
        onBack: PlatformDetection.isPc && Navigator.of(context).canPop()
            ? () => Navigator.of(context).maybePop()
            : null,
      ),
    );
  }
  if (SettingsPhoneFrame.holds(context)) {
    return AppBar(
      title: title,
      actions: actions,
      automaticallyImplyLeading: false,
      toolbarHeight: 46,
      titleSpacing: 18,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppColorScheme.onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      backgroundColor: AppColorScheme.background,
      scrolledUnderElevation: 0,
      primary: false,
    );
  }
  // A page opened from one of EmbX's editors, over its background.
  if (PlatformDetection.useMobileUi && EmbxSettingsScope.of(context)) {
    return AppBar(
      title: title,
      actions: actions,
      leading: leading,
      titleSpacing: 4,
      centerTitle: false,
      titleTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
      foregroundColor: Colors.white,
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      primary: false,
    );
  }
  return AppBar(
    title: title,
    actions: actions,
    leading: leading,
    scrolledUnderElevation: 0,
  );
}
