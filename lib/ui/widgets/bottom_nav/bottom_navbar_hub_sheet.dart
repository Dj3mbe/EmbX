import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../../preference/bottom_nav_tabs.dart';
import '../../../preference/preference_constants.dart';
import '../../navigation/destinations.dart';
import '../../screens/settings/settings_side_panel.dart';
import '../adaptive/sf_symbol.dart';
import '../profile_dropdown.dart' show confirmSignOut;
import '../server_messages_dialog.dart';
import '../settings/embx_settings_style.dart' show EmbxSettingsMetrics;
import '../settings/settings_panel.dart';
import 'bottom_nav_controller.dart';
import 'bottom_nav_destinations.dart';
import 'bottom_nav_model.dart';
import 'bottom_nav_sheet.dart';
import 'bottom_nav_tab.dart';
import 'bottom_nav_theme.dart';
import 'libraries_sheet.dart';

/// The avatar menu, the TV's: who is signed in, Settings, Change Server,
/// everything that isn't on the bar, and Sign Out.
Future<void> showBottomNavbarHub({
  required BuildContext context,
  required BottomNavController controller,
  required BottomNavTheme theme,
  required BottomNavbarStyle style,
  required double barHeight,
}) async {
  controller.hubOpen = true;
  try {
    await showBottomNavSheet(
      context: context,
      theme: theme,
      style: style,
      barHeight: barHeight,
      // On its side a phone has no height to leave the bar in view.
      overBar: _isShort(context),
      builder: (sheetContext) {
        // The sheet outlives nothing it opens, so each action closes it first
        // and then runs against the bar's context.
        void then(void Function() action) {
          Navigator.of(sheetContext).pop();
          if (context.mounted) action();
        }

        return ListenableBuilder(
          listenable: controller,
          builder: (_, _) => _BottomNavbarHub(
            controller: controller,
            theme: theme,
            onTile: (tile) => then(() {
              final tab = tile.tab;
              if (tab == BottomNavTab.libraries) {
                showBottomNavLibrariesSheet(
                  context: context,
                  controller: controller,
                  theme: theme,
                  style: style,
                  barHeight: barHeight,
                );
              } else if (tab != null) {
                openBottomNavTab(context, tab);
              } else {
                runBottomNavHubAction(context, tile.action!);
              }
            }),
            onMessages: () => then(() => showServerMessagesDialog(context)),
            onSettings: () => then(
              () => SettingsPanel.open(context, const SettingsSidePanel()),
            ),
            onChangeServer: () => then(
              () => GoRouter.of(context).go(Destinations.serverSelect),
            ),
            onSignOut: () => then(() => confirmSignOut(context)),
          ),
        );
      },
    );
  } finally {
    controller.hubOpen = false;
  }
}

bool _isShort(BuildContext context) => MediaQuery.sizeOf(context).height < 500;

class _BottomNavbarHub extends StatelessWidget {
  final BottomNavController controller;
  final BottomNavTheme theme;
  final ValueChanged<BottomNavHubTile> onTile;
  final VoidCallback onMessages;
  final VoidCallback onSettings;
  final VoidCallback onChangeServer;
  final VoidCallback onSignOut;

  const _BottomNavbarHub({
    required this.controller,
    required this.theme,
    required this.onTile,
    required this.onMessages,
    required this.onSettings,
    required this.onChangeServer,
    required this.onSignOut,
  });

  static const _iconSize = 23.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onBar = theme.onBar;
    final account = [
      if (controller.serverName case final server? when server.isNotEmpty)
        server,
      controller.isAdmin ? l10n.admin : l10n.accountUser,
    ].join(' · ');
    // Settings' own rule: leaving the account waits until Kids Mode is off.
    final kidsMode = controller.kidsMode;
    final short = _isShort(context);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(12, 0, 12, short ? 6 : 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BottomNavSheetGrabber(color: onBar),
          Padding(
            padding: EdgeInsets.fromLTRB(8, 2, 8, short ? 4 : 12),
            child: Row(
              children: [
                BottomNavAvatar(
                  imageUrl: controller.userImageUrl,
                  size: short ? 40 : 52,
                  ring: onBar.withValues(alpha: 0.28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        controller.userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.labelStyle.copyWith(
                          color: onBar,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        account.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.labelStyle.copyWith(
                          color: onBar.withValues(alpha: 0.6),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _HubRow(
            icon: _icon(Icons.settings_rounded),
            label: l10n.settings,
            theme: theme,
            onTap: onSettings,
          ),
          if (!kidsMode)
            _HubRow(
              icon: _icon(Icons.dns_rounded),
              label: l10n.changeServer,
              theme: theme,
              onTap: onChangeServer,
            ),
          for (final tile in controller.hubTiles())
            _HubRow(
              icon: _tileIcon(tile),
              label: switch (tile.tab) {
                final tab? => bottomNavTabLabel(l10n, tab),
                null => bottomNavHubActionLabel(l10n, tile.action!),
              },
              theme: theme,
              onTap: () => onTile(tile),
            ),
          if (controller.messagesVisible)
            _HubRow(
              icon: _icon(Icons.info_outline_rounded),
              label: l10n.serverMessages,
              theme: theme,
              trailing: _countBadge(controller.unreadMessages),
              onTap: onMessages,
            ),
          if (!kidsMode) ...[
            Divider(
              height: 13,
              indent: 8,
              endIndent: 8,
              color: onBar.withValues(alpha: 0.12),
            ),
            _HubRow(
              icon: _icon(
                Icons.logout_rounded,
                color: EmbxSettingsMetrics.destructive,
              ),
              label: l10n.signOut,
              color: EmbxSettingsMetrics.destructive,
              theme: theme,
              onTap: onSignOut,
            ),
          ],
        ],
      ),
    );
  }

  Widget _icon(IconData icon, {Color? color}) =>
      AdaptiveIcon(icon, size: _iconSize, color: color ?? theme.onBar);

  Widget _tileIcon(BottomNavHubTile tile) => switch (tile.tab) {
    final tab? => bottomNavTabIconWidget(
      tab,
      active: true,
      size: _iconSize,
      color: theme.onBar,
    ),
    null => _icon(bottomNavHubActionIcon(tile.action!)),
  };

  Widget? _countBadge(int unread) {
    if (unread <= 0) return null;
    return Container(
      constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFE03B36),
        borderRadius: AppRadius.circular(11),
      ),
      // Sized to the count. An alignment on the Container would stretch it
      // across the whole row, which a ListTile trailing can't lay out.
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          unread > 9 ? '9+' : '$unread',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _HubRow extends StatelessWidget {
  final Widget icon;
  final String label;
  final BottomNavTheme theme;
  final Color? color;
  final Widget? trailing;
  final VoidCallback onTap;

  const _HubRow({
    required this.icon,
    required this.label,
    required this.theme,
    required this.onTap,
    this.color,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      onTap: onTap,
      borderRadius: AppRadius.circular(14),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: _isShort(context) ? 40 : 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              icon,
              const SizedBox(width: 15),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color ?? theme.onBar,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    ),
  );
}
