import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:embx_design/embx_design.dart';
import 'package:server_core/server_core.dart';

import '../../auth/repositories/server_repository.dart';
import '../../auth/repositories/session_repository.dart';
import '../../auth/repositories/user_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../util/focus/dpad_keys.dart';
import '../../util/user_image_url.dart';
import '../navigation/destinations.dart';
import '../screens/settings/settings_side_panel.dart';
import 'overlay_sheet.dart';
import 'pc_pointed.dart';
import 'profile_carousel.dart' show profileInitialsColor;
import 'settings/embx_settings_style.dart';
import 'settings/settings_panel.dart';
import 'user_avatar_image.dart';
import 'user_menu_dialog.dart' show showUserMenu;

/// BK's profile menu: a small panel under the avatar with the signed-in
/// user, Settings, Switch Profile, Change Server and Sign Out. BK's dp sizes
/// times 1.2. [anchor] is the avatar, which the panel hangs under.
Future<void> showProfileDropdown(BuildContext context, {BuildContext? anchor}) {
  final overlay =
      Overlay.of(context, rootOverlay: true).context.findRenderObject()
          as RenderBox?;
  final avatar = anchor?.findRenderObject() as RenderBox?;
  double top = 79;
  double right = 53;
  if (overlay != null && avatar != null && avatar.hasSize) {
    final box = avatar.localToGlobal(Offset.zero, ancestor: overlay) &
        avatar.size;
    top = box.bottom + 14;
    right = overlay.size.width - box.right;
  }
  return showFocusRestoringDialog<void>(
    context: context,
    barrierColor: Colors.transparent,
    useSafeArea: false,
    builder: (dialogContext) => Stack(
      children: [
        Positioned(
          top: top,
          right: right,
          child: _ProfileDropdown(opener: context),
        ),
      ],
    ),
  );
}

/// Asks, then signs the active user out and goes to the server list.
/// [beforeLeave] closes whatever the question was asked from.
Future<void> confirmSignOut(
  BuildContext context, {
  VoidCallback? beforeLeave,
}) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showFocusRestoringDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.signOut),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(l10n.cancel),
        ),
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(l10n.signOut),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final router = GoRouter.of(context);
  await GetIt.instance<SessionRepository>().destroyCurrentSession();
  beforeLeave?.call();
  router.go(Destinations.serverSelect);
}

class _ProfileDropdown extends StatelessWidget {
  const _ProfileDropdown({required this.opener});

  /// Where the menu was opened from, which outlives the menu and carries on
  /// what a row starts.
  final BuildContext opener;

  void _close(BuildContext context) => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: 288,
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        color: EmbxSettingsMetrics.elevated.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: const [
          BoxShadow(color: Color(0x99000000), blurRadius: 28, offset: Offset(0, 10)),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: FocusScope(
          autofocus: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _DropdownHeader(),
              const SizedBox(height: 2),
              _DropdownRow(
                autofocus: true,
                icon: Icons.settings,
                label: l10n.settings,
                onTap: () {
                  _close(context);
                  if (!opener.mounted) return;
                  SettingsPanel.open(opener, const SettingsSidePanel());
                },
              ),
              const SizedBox(height: 2),
              _DropdownRow(
                icon: Icons.people,
                label: 'Switch Profile',
                onTap: () {
                  _close(context);
                  if (opener.mounted) showUserMenu(opener);
                },
              ),
              const SizedBox(height: 2),
              _DropdownRow(
                icon: Icons.switch_account,
                label: 'Change Server',
                onTap: () {
                  _close(context);
                  if (opener.mounted) {
                    GoRouter.of(opener).go(Destinations.serverSelect);
                  }
                },
              ),
              const SizedBox(height: 2),
              _DropdownRow(
                icon: Icons.logout,
                label: l10n.signOut,
                destructive: true,
                onTap: () {
                  _close(context);
                  if (opener.mounted) confirmSignOut(opener);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The user's picture and name over "SERVER · ROLE".
class _DropdownHeader extends StatelessWidget {
  const _DropdownHeader();

  @override
  Widget build(BuildContext context) {
    final user = GetIt.instance<UserRepository>().currentUser;
    final name = user?.name ?? '';
    String? imageUrl;
    if (user != null) {
      try {
        imageUrl = taggedUserImageUrl(GetIt.instance<MediaServerClient>(), user);
      } catch (_) {}
    }
    final server = user == null
        ? null
        : GetIt.instance<ServerRepository>().getServer(user.serverId);
    final subtitle = [
      ?server?.name,
      if (user != null) user.isAdministrator ? 'Admin' : 'User',
    ].where((part) => part.isNotEmpty).join('  ·  ');
    final initial = name.trim().characters.firstOrNull;
    const avatarSize = 38.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 7),
      child: Row(
        children: [
          SizedBox.square(
            dimension: avatarSize,
            child: ClipOval(
              child: UserAvatarImage(
                url: imageUrl,
                size: avatarSize * 2,
                fallback: ColoredBox(
                  color: profileInitialsColor(user?.id ?? name),
                  child: Center(
                    child: Text(
                      (initial ?? '?').toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.2,
                      color: Colors.white.withValues(alpha: 0.38),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A menu row: bare at rest, the white platter with the accent outline when
/// focused. A destructive row is red at rest.
class _DropdownRow extends StatefulWidget {
  const _DropdownRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
    this.autofocus = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;
  final bool autofocus;

  @override
  State<_DropdownRow> createState() => _DropdownRowState();
}

class _DropdownRowState extends State<_DropdownRow> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) {
    final color = lit
        ? EmbxSettingsMetrics.focusedText
        : widget.destructive
        ? EmbxSettingsMetrics.destructive
        : Colors.white.withValues(alpha: 0.9);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Focus(
        autofocus: widget.autofocus,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent && event.logicalKey.isSelectKey) {
            widget.onTap();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        onFocusChange: (focused) => setState(() => _focused = focused),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: lit
                  ? EmbxSettingsMetrics.focusedFill
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: AccentRing.all(
                color: lit ? AppColorScheme.accent : Colors.transparent,
                width: 2,
              ),
            ),
            child: Row(
              children: [
                Icon(widget.icon, size: 19, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
