part of '../settings_side_panel.dart';

/// Off: it opened the same Discord as Need help?.
const _reportIssueRow = false;

class _AboutCategoryScreen extends StatelessWidget {
  const _AboutCategoryScreen();

  @override
  Widget build(BuildContext context) {
    final appVersion = PcUpdates.versionLabel(
      AppBeta.label(GetIt.instance<DeviceInfo>().appVersion),
    );
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: buildSettingsAppBar(context, const Text('Support & About')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: _embxPageBottomPad),
        children: [
          const _SupportGroup(),
          _SectionHeader(l10n.aboutTitle),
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
                leading: const Icon(Icons.description),
                title: Text(l10n.settingsLicenses),
                subtitle: const Text('EmbX and TMDB'),
                onTap: () => _showLicenses(context, l10n.settingsLicenses),
              ),
              if (_reportIssueRow)
                _TvSettingsListTile(
                  leading: const Icon(Icons.bug_report),
                  title: Text(l10n.settingsReportAnIssue),
                  subtitle: const Text('Tell us on Discord what went wrong'),
                  // The same support Discord as Need help?, not GitHub.
                  onTap: () => showQrOrLaunch(
                    context,
                    url: _SupportGroup._supportUrl,
                    title: l10n.settingsReportAnIssue,
                  ),
                ),
              if (!PlatformDetection.isWeb)
                _TvSettingsListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: Text(l10n.imageCacheLimit),
                  subtitle: const Text('The size of the artwork cache'),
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
          const _SectionHeader('Error reports'),
          adaptiveListSection(
            children: [
              SwitchPreferenceTile(
                preference: UserPreferences.crashReportsEnabled,
                title: 'Send error reports',
                subtitle:
                    'Tells the EmbX team when the app crashes. Never includes '
                    'your password or server address',
                icon: Icons.bug_report_outlined,
              ),
            ],
          ),
          if (isEmbxLab) ...[
            const _SectionHeader('Lab'),
            adaptiveListSection(
              children: [
                SwitchPreferenceTile(
                  preference: UserPreferences.labReadout,
                  title: 'Show Lab readout',
                  subtitle: 'Timings and the audio line in the corner',
                  icon: Icons.timer_outlined,
                ),
                if (!PlatformDetection.useMobileUi)
                  SwitchPreferenceTile(
                    preference: UserPreferences.labNewPlayerControls,
                    title: 'New player controls',
                    subtitle: 'Off brings back the old ones on the TV',
                    icon: Icons.smart_display_outlined,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _showLicenses(BuildContext context, String title) =>
    showFocusRestoringDialog<void>(
      context: context,
      builder: (dialogContext) => withBackClose(
        dialogContext,
        EmbxPickerCard(
          title: title,
          subtitle: 'EmbX is free software (GPL v3), with no warranty.',
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                'Source and license: github.com/Dj3mbe/EmbX\n\n'
                'This product uses the TMDB API but is not endorsed or '
                'certified by TMDB.',
                style: TextStyle(
                  fontSize: 17,
                  height: 1.35,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ),
            EmbxPickerOption(
              label: 'Done',
              selected: false,
              autofocus: true,
              onTap: () => Navigator.of(dialogContext).pop(),
            ),
          ],
        ),
      ),
    );

/// BK's "Need help?" group: the support link as a QR code for a phone, at
/// the top of the page, outlined while focused.
class _SupportGroup extends StatefulWidget {
  const _SupportGroup();

  static const _supportUrl = 'https://discord.gg/SEZkGxyRDR';

  @override
  State<_SupportGroup> createState() => _SupportGroupState();
}

class _SupportGroupState extends State<_SupportGroup> {
  bool _focused = false;

  void _open() => unawaited(
    launchUrl(
      Uri.parse(_SupportGroup._supportUrl),
      mode: LaunchMode.externalApplication,
    ),
  );

  Widget _code(bool lit) => Container(
    padding: const EdgeInsets.all(7),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: AccentRing.all(
        color: lit ? AppColorScheme.accent : Colors.white,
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
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SettingsSectionHeader('Need help?'),
        // A phone can't scan its own screen.
        if (PlatformDetection.useMobileUi)
          adaptiveListSection(
            children: [
              EmbxSettingsRow(
                title: const Text('EmbX support'),
                caption: 'Opens our Discord.',
                chevron: true,
                onTap: _open,
              ),
            ],
          )
        else
        Padding(
          padding: const EdgeInsets.only(left: 14, top: 5),
          child: Row(
            children: [
              Focus(
                onFocusChange: (focused) {
                  // Scrolls back to the top, heading included.
                  if (focused) {
                    Scrollable.ensureVisible(context, alignment: 1);
                  }
                  setState(() => _focused = focused);
                },
                child: PlatformDetection.isPc
                    ? PcPointed.wrap(
                        _focused,
                        (lit) => GestureDetector(onTap: _open, child: _code(lit)),
                      )
                    : _code(_focused),
              ),
              const SizedBox(width: 29),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      PlatformDetection.isPc
                          ? 'Click the code for EmbX support'
                          : 'Scan for EmbX support',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      pcWords('Opens our Discord on your phone.'),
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

  /// The last answer, which a window on Windows shows in the row.
  DesktopUpdateCheckStatus? _answer;

  Future<void> _checkPc() async {
    setState(() => _checking = true);
    final result = await GetIt.instance<AppUpdateService>()
        .checkForUpdateNowDetailed();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _answer = result.status;
    });
    if (result.update case final update?) await showPcUpdate(context, update);
  }

  Widget _pcRow(AppLocalizations l10n) => EmbxSettingsRow(
    title: Text(l10n.settingsCheckForUpdates),
    caption: l10n.settingsCheckForUpdatesSubtitle,
    value: _checking
        ? 'Checking…'
        : switch (_answer) {
            DesktopUpdateCheckStatus.upToDate => 'Up to date',
            DesktopUpdateCheckStatus.updateAvailable => 'Update available',
            null => null,
            _ => "Couldn't check. Try again.",
          },
    chevron: true,
    onTap: _checking ? null : _checkPc,
  );

  Future<void> _check() async {
    setState(() => _checking = true);
    await checkAndShowUpdateResult(context);
    if (!mounted) return;
    setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (PlatformDetection.isPc) return _pcRow(l10n);
    return _TvSettingsListTile(
      leading: _checking
          ? const SizedBox(
              width: 24,
              height: 24,
              child: EmbxSpinner(strokeWidth: 2),
            )
          : const Icon(Icons.system_update_alt),
      title: Text(l10n.settingsCheckForUpdates),
      subtitle: Text(l10n.settingsCheckForUpdatesSubtitle),
      onTap: _checking ? null : _check,
    );
  }
}
