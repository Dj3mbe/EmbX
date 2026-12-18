part of '../settings_side_panel.dart';

class _AboutCategoryScreen extends StatelessWidget {
  const _AboutCategoryScreen();

  @override
  Widget build(BuildContext context) {
    final appVersion = AppBeta.label(GetIt.instance<DeviceInfo>().appVersion);
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: buildSettingsAppBar(context, const Text('Support & About')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: _embxPageBottomPad),
        children: [
          const _SupportGroup(),
          _SectionHeader(l10n.settingsAppInfo),
          adaptiveListSection(
            children: [
              _TvSettingsListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(l10n.version),
                subtitle: Text(appVersion),
                trailing: const SizedBox.shrink(),
              ),
              if (AppDistribution.supportsInAppUpdates)
                const _CheckForUpdatesTile(),
              _TvSettingsListTile(
                leading: const Icon(Icons.code),
                title: Text(l10n.sourceCode),
                subtitle: Text(l10n.sourceCodeUrl),
                onTap: () => showQrOrLaunch(
                  context,
                  url: 'https://github.com/Dj3mbe/EmbX',
                  title: l10n.sourceCode,
                ),
              ),
              _TvSettingsListTile(
                leading: const Icon(Icons.bug_report),
                title: Text(l10n.settingsReportAnIssue),
                subtitle: Text(l10n.settingsReportAnIssueSubtitle),
                onTap: () => showQrOrLaunch(
                  context,
                  url: 'https://github.com/Dj3mbe/EmbX/issues',
                  title: l10n.settingsReportAnIssue,
                ),
              ),
              if (isEmbxLab)
                _TvSettingsListTile(
                  leading: const Icon(Icons.troubleshoot),
                  title: const Text('Diagnostics & Logging'),
                  subtitle: const Text(
                    'Capture media, login and network logs and send them to '
                    'the server as a report',
                  ),
                  onTap: () => context.pushSettingsScreen(
                    const DiagnosticsSettingsScreen(),
                  ),
                ),
              if (!PlatformDetection.isWeb)
                _TvSettingsListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: Text(l10n.imageCacheLimit),
                  subtitle: Text(l10n.settingsStorageSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.pushSettingsScreen(
                    const DownloadSettingsScreen(),
                  ),
                ),
              if (PlatformDetection.useDesktopUi)
                _TvSettingsListTile(
                  leading: const Icon(Icons.keyboard_outlined),
                  title: Text(l10n.keyboardShortcutsTitle),
                  subtitle: Text(l10n.keyboardShortcutsSubtitle),
                  onTap: () => context.pushSettingsScreen(
                    const _KeyboardShortcutsScreen(),
                  ),
                ),
            ],
          ),
          _SectionHeader(l10n.settingsLegal),
          adaptiveListSection(
            children: [
              _TvSettingsListTile(
                leading: const Icon(Icons.description),
                title: Text(l10n.settingsLicenses),
                subtitle: Text(l10n.settingsOpenSourceLicenseNotices),
                onTap: () => showQrOrLaunch(
                  context,
                  url:
                      'https://github.com/Dj3mbe/EmbX/blob/main/LICENSE',
                  title: l10n.settingsLicenses,
                ),
              ),
              _TvSettingsListTile(
                leading: const Icon(Icons.image_outlined),
                title: const Text('Images and ratings from TMDB'),
                subtitle: const Text(
                  'This product uses the TMDB API but is not endorsed or '
                  'certified by TMDB.',
                ),
                onTap: () => showQrOrLaunch(
                  context,
                  url: 'https://www.themoviedb.org',
                  title: 'TMDB',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// BK's "Need help?" group: the support link as a QR code for a phone, the
/// page's first focus stop, outlined while focused.
class _SupportGroup extends StatefulWidget {
  const _SupportGroup();

  static const _supportUrl = 'https://discord.gg/pDKYwffvX3';

  @override
  State<_SupportGroup> createState() => _SupportGroupState();
}

class _SupportGroupState extends State<_SupportGroup> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SettingsSectionHeader('Need help?'),
        Padding(
          padding: const EdgeInsets.only(left: 14, top: 5),
          child: Row(
            children: [
              Focus(
                autofocus: true,
                onFocusChange: (focused) => setState(() => _focused = focused),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _focused ? AppColorScheme.accent : Colors.white,
                      width: 3.6,
                    ),
                  ),
                  child: Semantics(
                    label: 'Scan for EmbX support',
                    child: QrImageView(
                      data: _SupportGroup._supportUrl,
                      version: QrVersions.auto,
                      size: 168,
                      padding: EdgeInsets.zero,
                      backgroundColor: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 29),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Scan for EmbX support',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'Opens our Discord on your phone.',
                      style: TextStyle(
                        fontSize: 17,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CheckForUpdatesTile extends StatefulWidget {
  const _CheckForUpdatesTile();

  @override
  State<_CheckForUpdatesTile> createState() => _CheckForUpdatesTileState();
}

class _CheckForUpdatesTileState extends State<_CheckForUpdatesTile> {
  bool _checking = false;

  Future<void> _check() async {
    setState(() => _checking = true);
    await checkAndShowUpdateResult(context);
    if (!mounted) return;
    setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _TvSettingsListTile(
      leading: _checking
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.system_update_alt),
      title: Text(l10n.settingsCheckForUpdates),
      subtitle: Text(l10n.settingsCheckForUpdatesSubtitle),
      onTap: _checking ? null : _check,
    );
  }
}
