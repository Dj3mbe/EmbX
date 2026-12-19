part of '../settings_side_panel.dart';

/// BK's Settings rail on the EmbX canvas: the title, the profile row, one row
/// per section, Sign Out and the crown. BK's dp sizes times 1.2.
class _EmbxSettingsRail extends StatelessWidget {
  const _EmbxSettingsRail({
    required this.categories,
    required this.selectedIndex,
    required this.categoryFocus,
    required this.profileFocus,
    required this.onCategoryFocused,
    required this.onCategoryEntered,
    required this.onProfile,
    required this.onSignOut,
  });

  final List<_SettingsCategory> categories;
  final int selectedIndex;
  final List<FocusNode> categoryFocus;
  final FocusNode profileFocus;
  final ValueChanged<int> onCategoryFocused;
  final ValueChanged<int> onCategoryEntered;
  final VoidCallback onProfile;
  final VoidCallback onSignOut;

  static const width = 294.0;
  static const _rowHeight = 57.6;
  static const _rowRadius = EmbxSettingsMetrics.rowRadius;
  static const _rowPadding = 14.4;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FocusTraversalGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: _rowPadding, bottom: 7.2),
            child: Text(
              l10n.settings,
              style: const TextStyle(
                fontSize: 27.6,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: EmbxSettingsMetrics.text,
              ),
            ),
          ),
          _EmbxProfileRow(focusNode: profileFocus, onTap: onProfile),
          const SizedBox(height: 10.8),
          for (var i = 0; i < categories.length; i++) ...[
            _EmbxRailRow(
              focusNode: categoryFocus[i],
              icon: categories[i].icon,
              title: categories[i].title,
              description: categories[i].subtitle,
              selected: i == selectedIndex,
              height: _rowHeight,
              onFocused: () => onCategoryFocused(i),
              onTap: () => onCategoryEntered(i),
            ),
            const SizedBox(height: 3.6),
          ],
          const Spacer(),
          _EmbxRailRow(
            icon: Icons.logout,
            title: l10n.signOut,
            selected: false,
            destructive: true,
            height: 45.6,
            onTap: onSignOut,
          ),
          const Padding(
            padding: EdgeInsets.only(left: _rowPadding, top: 7, bottom: 4),
            child: _EmbxRailFooter(),
          ),
        ],
      ),
    );
  }
}

/// One rail row: a soft fill while it's the open section, an accent outline
/// while focused. Right or OK on a section row opens its page.
class _EmbxRailRow extends StatefulWidget {
  const _EmbxRailRow({
    this.focusNode,
    required this.icon,
    required this.title,
    this.description,
    required this.selected,
    required this.height,
    this.destructive = false,
    this.onFocused,
    required this.onTap,
  });

  final FocusNode? focusNode;
  final bool destructive;
  final IconData icon;
  final String title;
  final String? description;
  final bool selected;
  final double height;
  final VoidCallback? onFocused;
  final VoidCallback onTap;

  @override
  State<_EmbxRailRow> createState() => _EmbxRailRowState();
}

class _EmbxRailRowState extends State<_EmbxRailRow> {
  bool _focused = false;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key.isSelectKey || (widget.onFocused != null && key.isRightKey)) {
      widget.onTap();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final foreground = _focused
        ? EmbxSettingsMetrics.focusedText
        : widget.destructive
        ? EmbxSettingsMetrics.destructive
        : EmbxSettingsMetrics.text;
    final description = widget.description;
    return Focus(
      focusNode: widget.focusNode,
      onKeyEvent: _onKey,
      onFocusChange: (focused) {
        setState(() => _focused = focused);
        if (focused) widget.onFocused?.call();
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: widget.height,
          padding: const EdgeInsets.symmetric(
            horizontal: _EmbxSettingsRail._rowPadding,
          ),
          decoration: BoxDecoration(
            color: _focused
                ? EmbxSettingsMetrics.focusedFill
                : widget.selected
                ? EmbxSettingsMetrics.railSelected
                : Colors.transparent,
            borderRadius: BorderRadius.circular(_EmbxSettingsRail._rowRadius),
            border: Border.all(
              color: _focused
                  ? AppColorScheme.accent
                  : widget.selected
                  ? EmbxSettingsMetrics.specular
                  : Colors.transparent,
              width: _focused ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(widget.icon, size: 20.4, color: foreground),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                        color: foreground,
                      ),
                    ),
                    if (description != null)
                      Text(
                        description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.8,
                          height: 1.2,
                          color: foreground.withValues(alpha: 0.62),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The signed-in user at the top of the rail. OK opens the account menu to
/// switch profile.
class _EmbxProfileRow extends ConsumerStatefulWidget {
  const _EmbxProfileRow({required this.focusNode, required this.onTap});

  final FocusNode focusNode;
  final VoidCallback onTap;

  @override
  ConsumerState<_EmbxProfileRow> createState() => _EmbxProfileRowState();
}

class _EmbxProfileRowState extends ConsumerState<_EmbxProfileRow> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    // Watched, so a new picture shows here as soon as it's saved.
    final user =
        ref.watch(currentUserProvider).valueOrNull ??
        GetIt.instance<UserRepository>().currentUser;
    final name = user?.name ?? '';
    String? imageUrl;
    if (user != null) {
      try {
        imageUrl = taggedUserImageUrl(GetIt.instance<MediaServerClient>(), user);
      } catch (_) {}
    }
    final foreground = _focused
        ? EmbxSettingsMetrics.focusedText
        : EmbxSettingsMetrics.text;
    final initial = name.trim().characters.firstOrNull;
    const avatarSize = 38.4;
    return Focus(
      focusNode: widget.focusNode,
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
          padding: const EdgeInsets.symmetric(
            horizontal: _EmbxSettingsRail._rowPadding,
            vertical: 9.6,
          ),
          decoration: BoxDecoration(
            color: _focused
                ? EmbxSettingsMetrics.focusedFill
                : EmbxSettingsMetrics.glass,
            borderRadius: BorderRadius.circular(_EmbxSettingsRail._rowRadius),
            border: Border.all(
              color: _focused
                  ? AppColorScheme.accent
                  : EmbxSettingsMetrics.hairline,
              width: _focused ? 2 : 1,
            ),
          ),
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
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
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
                      style: TextStyle(
                        fontSize: 16.8,
                        fontWeight: FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                    Text(
                      ref.watch(isAdminProvider)
                          ? 'Administrator'
                          : AppLocalizations.of(context).switchUser,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16.8,
                        color: foreground.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 19,
                color: foreground.withValues(alpha: 0.55),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmbxRailFooter extends StatelessWidget {
  const _EmbxRailFooter();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset('assets/icons/embx_crown.png', width: 23, height: 19),
        const SizedBox(width: 7),
        Text(
          'EmbX',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColorScheme.accent,
          ),
        ),
      ],
    );
  }
}
