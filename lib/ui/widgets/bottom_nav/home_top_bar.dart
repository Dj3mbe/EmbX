import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../unread_badge.dart';
import 'bottom_nav_controller.dart';
import 'bottom_nav_tab.dart';
import 'bottom_nav_theme.dart';
import 'bottom_navbar.dart';
import 'bottom_navbar_hub_sheet.dart';

/// The crown and the avatar over Home and a library, where the TV has them. The
/// avatar opens You, which has no tab while the bar shows the TV's menu.
class HomeTopBar extends StatelessWidget {
  static const double height = 52;
  static const double _avatarSize = 38;

  final BottomNavController controller;

  const HomeTopBar({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final theme = BottomNavTheme.resolve(context);
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.only(left: 16, right: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Image.asset(
                'assets/icons/embx_crown.png',
                height: 32,
                filterQuality: FilterQuality.medium,
              ),
              ListenableBuilder(
                listenable: controller,
                builder: (context, _) => IconButton(
                  tooltip: AppLocalizations.of(context).navYou,
                  onPressed: () => showBottomNavbarHub(
                    context: context,
                    controller: controller,
                    theme: theme,
                    style: controller.style,
                    barHeight: BottomNavbar.heightFor(
                      context,
                      style: controller.style,
                    ),
                  ),
                  icon: UnreadBadge(
                    count: controller.hubBadge,
                    child: BottomNavAvatar(
                      imageUrl: controller.userImageUrl,
                      name: controller.userName,
                      size: _avatarSize,
                      ring: Colors.white.withValues(alpha: 0.28),
                      fallbackColor: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
