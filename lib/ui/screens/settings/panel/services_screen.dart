part of '../settings_side_panel.dart';

class _ServicesScreen extends StatefulWidget {
  const _ServicesScreen();

  @override
  State<_ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<_ServicesScreen> {
  final _servicesScope = FocusScopeNode(
    debugLabel: 'ServicesSettingsScope',
    traversalEdgeBehavior: TraversalEdgeBehavior.stop,
  );

  @override
  void dispose() {
    _servicesScope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return withCleanSettingsTypography(
      context,
      Scaffold(
        appBar: buildSettingsAppBar(context, Text(l10n.integrations)),
        body: FocusScope(
          node: _servicesScope,
          autofocus: true,
          // The plugin probe lands after sign in, so the list waits on it
          // rather than reading the flag once and never hearing the answer.
          child: ListenableBuilder(
            listenable: GetIt.instance<PluginSyncService>(),
            builder: (context, _) => _buildList(l10n),
          ),
        ),
      ),
    );
  }

  Widget _buildList(AppLocalizations l10n) {
    final calendarShown = GetIt.instance<PluginSyncService>().calendarAvailable;
    final notificationsShown = GetIt.instance<PluginSyncService>()
        .notificationsOffered;
    return ListView(
      children: [
        adaptiveListSection(
          children: [
            if (calendarShown)
              _TvSettingsListTile(
                autofocus: true,
                leading: const Icon(Icons.calendar_month),
                title: Text(l10n.calendar),
                subtitle: Text(l10n.calendarSettingsSubtitle),
                onTap: () => context.pushSettingsScreen(
                  const _CalendarSettingsScreen(),
                ),
              ),
            if (notificationsShown)
              _TvSettingsListTile(
                autofocus: !calendarShown,
                leading: const Icon(Icons.notifications),
                title: Text(l10n.notificationsTitle),
                subtitle: Text(l10n.notificationsSettingsSubtitle),
                onTap: () => context.pushSettingsScreen(
                  const NotificationSettingsScreen(),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
