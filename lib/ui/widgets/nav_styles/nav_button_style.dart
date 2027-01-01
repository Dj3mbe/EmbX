import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart';

import '../../../preference/preference_constants.dart';

/// The Atlas panel's fill, which an open tab shares to read as joined to it.
const kAtlasPanelColor = Color(0xFF1B1F26);

/// Atlas is a solid bar. The navbar color still tints it, at the strength
/// its opacity setting gives the classic pill.
Color atlasBarColor(Color navbarColor, double opacity) => Color.alphaBlend(
  navbarColor.withValues(alpha: opacity * 0.35),
  const Color(0xFF0C0E12),
).withValues(alpha: 0.92);

/// A nav bar on the glass pane a theme's glass navSurface asks for, at the
/// user's Glass Quality. [fallback] shows where the device draws no glass.
Widget navGlassPane({
  required double radius,
  required Color fallback,
  Widget? child,
  bool reinforced = false,
}) => glassPane(
  tier: GlassSettings.tier,
  fallbackColor: fallback,
  cornerRadius: radius,
  reinforced: reinforced,
  shadow: true,
  child: child,
);

/// [child] on a [navGlassPane] when the theme's navSurface is glass.
Widget onNavGlass({
  required double radius,
  required Color fallback,
  required Widget child,
  bool reinforced = false,
}) => AppColorScheme.navSurface == ThemeNavSurface.glass
    ? navGlassPane(
        radius: radius,
        fallback: fallback,
        reinforced: reinforced,
        child: child,
      )
    : child;

/// The theme's nav border, left off a pixel theme, where it belongs to the
/// pixel chrome the app's own bars don't draw.
BorderSide? navBorderUnlessPixel() =>
    AppColorScheme.isPixel ? null : AppColorScheme.navBorder;

/// The soft scrim Tabline's tabs sit on.
const kTablineScrim = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xBF000000), Color(0x59000000), Color(0x00000000)],
  stops: [0, 0.55, 1],
);

/// The same shade behind the tabs on a TV, gone by the bottom of the bar: the
/// top of Home's title artwork comes right under it.
const kTvTablineScrim = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [
    Color(0xBF000000),
    Color(0x8A000000),
    Color(0x40000000),
    Color(0x00000000),
  ],
  stops: [0, 0.55, 0.8, 1],
);

/// Tells the toolbar buttons under it which top bar style draws them.
class NavButtonStyle extends InheritedWidget {
  const NavButtonStyle({super.key, required this.style, required super.child});

  final TopNavbarStyle style;

  static TopNavbarStyle of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NavButtonStyle>()?.style ??
      TopNavbarStyle.classic;

  @override
  bool updateShouldNotify(NavButtonStyle oldWidget) => oldWidget.style != style;
}

/// A Tabline tab: a bare label with an underline. The page on screen gets an
/// accent underline, focus a white one and a brighter, larger label.
class TablineTabLabel extends StatelessWidget {
  const TablineTabLabel({
    super.key,
    required this.label,
    required this.focused,
    this.selected = false,
    this.hovered = false,
    this.badgeCount = 0,
    required this.fontSize,
  });

  final String label;
  final bool focused;
  final bool selected;
  final bool hovered;
  final int badgeCount;
  final double fontSize;

  static const _duration = Duration(milliseconds: 150);

  @override
  Widget build(BuildContext context) {
    final rainbow = AppColorScheme.accentIsRainbow;
    final Color fill;
    final Color border;
    if (selected) {
      fill = AppColorScheme.selectedFill;
      border = focused || rainbow
          ? AppColorScheme.accent
          : AppColorScheme.selectedStroke;
    } else if (focused) {
      fill = Colors.white.withValues(alpha: 0.08);
      border = AppColorScheme.accent;
    } else if (hovered) {
      fill = Colors.white.withValues(alpha: 0.1);
      border = Colors.transparent;
    } else {
      fill = Colors.transparent;
      border = Colors.transparent;
    }
    return Center(
      child: AnimatedContainer(
        duration: _duration,
        curve: Curves.easeOut,
        height: kTablinePillHeight,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: fill,
          gradient: selected ? AppColorScheme.selectedShine : null,
          borderRadius: BorderRadius.circular(kTablinePillHeight / 2),
        ),
        // Drawn over the tab: in the decoration its width would add to the
        // tab's, moving the whole bar as focus comes and goes.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kTablinePillHeight / 2),
          // The open tab has the rainbow too, so focus shows as a thicker one.
          border: AccentRing.all(
            color: border,
            width: !focused ? 1.5 : rainbow ? 4 : 2.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                // Holds the bold label's room, so the tab keeps its width.
                Visibility(
                  visible: false,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: selected
                        ? AppColorScheme.selectedContent
                        : (focused
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.62)),
                    fontSize: fontSize,
                    fontWeight: selected || focused
                        ? FontWeight.w600
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 6),
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFFE53935),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The height every Tabline pill shares: tabs and the start and end pills.
const double kTablinePillHeight = 42;

/// The Tabline label size, which follows the classic labels' platform split.
double tablineFontSize({required bool isMobile, required bool isTV}) =>
    isMobile ? 15.0 : (isTV ? 17.0 : 18.0);
