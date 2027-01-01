part of '../settings_side_panel.dart';

/// BK's Settings rail on the EmbX canvas: the title, who is signed in, one
/// row per section, Sign Out and the crown. BK's dp sizes times 1.2.
class _EmbxSettingsRail extends StatelessWidget {
  const _EmbxSettingsRail({
    required this.categories,
    required this.selectedIndex,
    required this.categoryFocus,
    required this.onCategoryFocused,
    required this.onCategoryEntered,
    required this.onSignOut,
    required this.onClose,
  });

  final List<_SettingsCategory> categories;
  final int selectedIndex;
  final List<FocusNode> categoryFocus;
  final ValueChanged<int> onCategoryFocused;
  final ValueChanged<int> onCategoryEntered;
  final VoidCallback onSignOut;
  final VoidCallback onClose;

  static const width = 294.0;
  static const _rowHeight = 57.6;
  static const _rowRadius = EmbxSettingsMetrics.rowRadius;
  static const _rowPadding = 14.4;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = Text(
      l10n.settings,
      style: const TextStyle(
        fontSize: 27.6,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: EmbxSettingsMetrics.text,
      ),
    );
    return FocusTraversalGroup(
      child: _fitted(
        context,
        Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: PlatformDetection.isPc
                ? const EdgeInsets.only(bottom: 10)
                : const EdgeInsets.only(left: _rowPadding, bottom: 7.2),
            child: PlatformDetection.isPc
                ? Row(
                    children: [
                      EmbxPcBack(onPressed: onClose),
                      const SizedBox(width: 12),
                      title,
                    ],
                  )
                : title,
          ),
          const _EmbxProfileIndicator(),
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
      ),
    );
  }

  /// A window can be lower than the rail, which then scrolls.
  static Widget _fitted(BuildContext context, Widget rail) =>
      PlatformDetection.isPc
      ? ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: CustomScrollView(
            slivers: [SliverFillRemaining(hasScrollBody: false, child: rail)],
          ),
        )
      : rail;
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
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) {
    final foreground = lit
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
            color: lit
                ? EmbxSettingsMetrics.focusedFill
                : widget.selected
                ? EmbxSettingsMetrics.railSelected
                : Colors.transparent,
            borderRadius: BorderRadius.circular(_EmbxSettingsRail._rowRadius),
            border: AccentRing.all(
              color: lit
                  ? AppColorScheme.accent
                  : widget.selected
                  ? EmbxSettingsMetrics.specular
                  : Colors.transparent,
              width: lit ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 20.4,
                color: widget.destructive
                    ? foreground
                    : AppColorScheme.accent,
              ),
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

/// Who is signed in, at the top of the rail: their avatar and name. Not a
/// button; the avatar is changed under Appearance.
class _EmbxProfileIndicator extends StatelessWidget {
  const _EmbxProfileIndicator();

  static const _avatarSize = 38.4;

  @override
  Widget build(BuildContext context) {
    final user = GetIt.instance<UserRepository>().currentUser;
    final name = user?.name ?? '';
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: _EmbxSettingsRail._rowPadding,
        vertical: 9.6,
      ),
      decoration: BoxDecoration(
        color: EmbxSettingsMetrics.glass,
        borderRadius: BorderRadius.circular(_EmbxSettingsRail._rowRadius),
        border: Border.all(color: EmbxSettingsMetrics.hairline),
      ),
      child: Row(
        children: [
          SizedBox.square(
            dimension: _avatarSize,
            child: ClipOval(
              child: LocalAvatarImage(
                size: _avatarSize,
                fallback: const DefaultAvatarImage(size: _avatarSize),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16.8,
                fontWeight: FontWeight.w600,
                color: EmbxSettingsMetrics.text,
              ),
            ),
          ),
        ],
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
