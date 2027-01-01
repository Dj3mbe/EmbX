part of '../settings_side_panel.dart';

/// Marks the pages under a phone's Settings header, whose Back button serves
/// them all.
class _PhoneSettingsFrame extends StatelessWidget {
  const _PhoneSettingsFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SettingsPhoneFrame(
      child: EmbxSettingsScope(
        child: Theme(
          data: theme.copyWith(
            scaffoldBackgroundColor: AppColorScheme.background,
            switchTheme: SwitchThemeData(
              thumbColor: const WidgetStatePropertyAll(Colors.white),
              trackColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? EmbxSettingsMetrics.switchOn
                    : EmbxSettingsMetrics.switchOff,
              ),
              trackOutlineColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Back, what is open and [trailing], over a phone's Settings.
class _PhoneSettingsHeader extends StatelessWidget {
  const _PhoneSettingsHeader({
    required this.onBack,
    this.title = '',
    this.trailing,
  });

  final VoidCallback onBack;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 58,
    child: Row(
      children: [
        const SizedBox(width: 14),
        PhoneRoundButton(
          icon: Icons.arrow_back,
          label: AppLocalizations.of(context).back,
          onTap: onBack,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: PhoneDetail.text,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        ?trailing,
        const SizedBox(width: 14),
      ],
    ),
  );
}

class _PhoneSearchHeader extends StatelessWidget {
  const _PhoneSearchHeader({required this.onBack, required this.field});

  final VoidCallback onBack;
  final Widget field;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
    child: Row(
      children: [
        PhoneRoundButton(
          icon: Icons.arrow_back,
          label: AppLocalizations.of(context).back,
          onTap: onBack,
        ),
        const SizedBox(width: 10),
        Expanded(child: field),
      ],
    ),
  );
}

/// The first page of a phone's Settings: who is signed in, the TV's sections
/// and Sign Out.
class _PhoneSettingsHome extends StatelessWidget {
  const _PhoneSettingsHome({
    required this.categories,
    required this.onOpen,
    required this.onClose,
    required this.onSearch,
    required this.onSignOut,
  });

  final List<_SettingsCategory> categories;
  final ValueChanged<int> onOpen;
  final VoidCallback onClose;

  /// Null in Kids Mode, which keeps the search and Sign Out away.
  final VoidCallback? onSearch;
  final VoidCallback? onSignOut;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final short = PhoneDetail.isShort(context);
    final wide = PhoneDetail.isWide(context);
    final cards = [
      for (final (i, category) in categories.indexed)
        _PhoneSettingsCard(category: category, onTap: () => onOpen(i)),
    ];
    return Column(
      children: [
        _PhoneSettingsHeader(
          onBack: onClose,
          title: short ? l10n.settings : '',
          trailing: onSearch == null
              ? null
              : PhoneRoundButton(
                  icon: Icons.search,
                  label: l10n.settingsSearchHint,
                  onTap: onSearch!,
                ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              short ? 4 : 8,
              16,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 1000 : 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!short) ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Text(
                          l10n.settings,
                          style: TextStyle(
                            color: PhoneDetail.text,
                            fontSize: 31,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    const _PhoneSettingsAccount(),
                    const SizedBox(height: _gap * 2),
                    if (wide)
                      for (var i = 0; i < cards.length; i += 2)
                        Padding(
                          padding: const EdgeInsets.only(bottom: _gap),
                          child: Row(
                            children: [
                              Expanded(child: cards[i]),
                              const SizedBox(width: _gap),
                              Expanded(
                                child: i + 1 < cards.length
                                    ? cards[i + 1]
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        )
                    else
                      for (final card in cards)
                        Padding(
                          padding: const EdgeInsets.only(bottom: _gap),
                          child: card,
                        ),
                    if (onSignOut case final onSignOut?)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: onSignOut,
                          style: TextButton.styleFrom(
                            foregroundColor: EmbxSettingsMetrics.destructive,
                            minimumSize: const Size(48, 52),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          icon: const Icon(Icons.logout, size: 22),
                          label: Text(l10n.signOut),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

ShapeBorder get _phoneSettingsShape => RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(16),
  side: const BorderSide(color: EmbxSettingsMetrics.hairline),
);

class _PhoneSettingsAccount extends StatelessWidget {
  const _PhoneSettingsAccount();

  static const _avatarSize = 44.0;

  @override
  Widget build(BuildContext context) => Material(
    color: EmbxSettingsMetrics.glass,
    shape: _phoneSettingsShape,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          ClipOval(
            child: LocalAvatarImage(
              size: _avatarSize,
              fallback: const DefaultAvatarImage(size: _avatarSize),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              GetIt.instance<UserRepository>().currentUser?.name ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: PhoneDetail.text,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _PhoneSettingsCard extends StatelessWidget {
  const _PhoneSettingsCard({required this.category, required this.onTap});

  final _SettingsCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: EmbxSettingsMetrics.glass,
    shape: _phoneSettingsShape,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Icon(category.icon, size: 25, color: AppColorScheme.accent),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: PhoneDetail.text,
                      fontSize: 16,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    category.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: PhoneDetail.faint,
                      fontSize: 13.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, size: 22, color: PhoneDetail.soft),
          ],
        ),
      ),
    ),
  );
}
