part of '../settings_side_panel.dart';

const _bottomBarTabsNote =
    'Pick your own and the bar holds Home, up to 3 of them, and You for '
    'everything else.';

/// Which tabs sit on a phone's bottom bar. Until the viewer pins their own the
/// bar shows the TV's menu, and this screen starts from it.
class _BottomNavTabsScreen extends StatefulWidget {
  const _BottomNavTabsScreen();

  @override
  State<_BottomNavTabsScreen> createState() => _BottomNavTabsScreenState();
}

class _BottomNavTabsScreenState extends State<_BottomNavTabsScreen> {
  final _prefs = GetIt.instance<UserPreferences>();

  final _gates = BottomNavTabGates.forPinning(
    calendarAvailable: GetIt.instance<PluginSyncService>().calendarAvailable,
  );

  String get _raw => _prefs.get(UserPreferences.bottomNavbarTabs);
  bool get _automatic => isAutomaticBottomNavTabs(_raw);

  List<BottomNavTab> get _pinned => _gates.resolvePins(_raw);

  Future<void> _write(List<BottomNavTab> pins) async {
    await _prefs.set(
      UserPreferences.bottomNavbarTabs,
      serializePinnedBottomNavTabs(pins),
    );
    _pushPersonalizationSync();
    if (mounted) setState(() {});
  }

  Future<void> _reset() async {
    await _prefs.removePreference(UserPreferences.bottomNavbarTabs);
    _pushPersonalizationSync();
    if (mounted) setState(() {});
  }

  /// The TV's menu holds more tabs than can be pinned, so its order is fixed
  /// until one is taken out, which starts the viewer's own list.
  bool get _canMove => !_gates.showsTvMenu(_raw);

  void _move(List<BottomNavTab> pins, int from, int to) {
    final next = [...pins];
    next.insert(to, next.removeAt(from));
    _write(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pinned = _pinned;
    final full = pinned.length >= kMaxPinnedBottomNavTabs;
    final note = TextStyle(
      fontSize: EmbxPhoneMetrics.captionSize,
      height: 1.35,
      color: EmbxSettingsMetrics.secondaryText,
    );

    return Scaffold(
      appBar: buildSettingsAppBar(context, Text(l10n.bottomNavbarTabs)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: _embxPageBottomPad),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Text(_bottomBarTabsNote, style: note),
          ),
          const _SectionHeader('On the bar'),
          adaptiveListSection(
            children: [
              for (final (i, tab) in pinned.indexed)
                _BarTabCard(
                  tab: tab,
                  actions: [
                    _BarTabButton(
                      icon: Icons.keyboard_arrow_up,
                      label: l10n.moveUp,
                      onTap: i == 0 || !_canMove
                          ? null
                          : () => _move(pinned, i, i - 1),
                    ),
                    _BarTabButton(
                      icon: Icons.keyboard_arrow_down,
                      label: l10n.moveDown,
                      onTap: i == pinned.length - 1 || !_canMove
                          ? null
                          : () => _move(pinned, i, i + 1),
                    ),
                    // The bar always keeps one tab.
                    _BarTabButton(
                      icon: Icons.remove_circle_outline,
                      label: l10n.remove,
                      onTap: pinned.length <= 1
                          ? null
                          : () => _write([...pinned]..removeAt(i)),
                    ),
                  ],
                ),
            ],
          ),
          const _SectionHeader('More tabs'),
          if (full)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(l10n.bottomNavbarTabsLimit, style: note),
            ),
          adaptiveListSection(
            children: [
              for (final tab in BottomNavTab.values)
                if (!pinned.contains(tab) && _gates.offers(tab))
                  _BarTabCard(
                    tab: tab,
                    actions: [
                      _BarTabButton(
                        icon: Icons.add_circle_outline,
                        label: l10n.add,
                        onTap: full ? null : () => _write([...pinned, tab]),
                      ),
                    ],
                  ),
            ],
          ),
          if (!_automatic)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: adaptiveListSection(
                children: [
                  EmbxSettingsRow(
                    title: Text(l10n.bottomNavbarTabsReset),
                    onTap: () => unawaited(_reset()),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BarTabCard extends StatelessWidget {
  const _BarTabCard({required this.tab, required this.actions});

  final BottomNavTab tab;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: EmbxPhoneMetrics.rowHeight),
    padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
    decoration: BoxDecoration(
      color: EmbxSettingsMetrics.glass,
      borderRadius: BorderRadius.circular(EmbxPhoneMetrics.rowRadius),
      border: Border.all(color: EmbxSettingsMetrics.hairline),
    ),
    child: Row(
      children: [
        bottomNavTabIconWidget(
          tab,
          active: false,
          size: 23,
          color: EmbxSettingsMetrics.text,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            bottomNavTabLabel(AppLocalizations.of(context), tab),
            style: const TextStyle(
              fontSize: EmbxPhoneMetrics.textSize,
              fontWeight: FontWeight.w500,
              color: EmbxSettingsMetrics.text,
            ),
          ),
        ),
        ...actions,
      ],
    ),
  );
}

class _BarTabButton extends StatelessWidget {
  const _BarTabButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    icon: Icon(icon),
    color: EmbxSettingsMetrics.text,
    disabledColor: EmbxSettingsMetrics.text.withValues(alpha: 0.28),
    onPressed: onTap,
  );
}
