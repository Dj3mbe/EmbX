part of '../settings_side_panel.dart';

/// The pages EmbX's Settings rail opens, laid out like BK's: one page per
/// section, settings in titled groups, deeper editors one step in.

/// The bottom padding every EmbX page leaves so its last row can scroll clear
/// of the screen edge.
const _embxPageBottomPad = 96.0;

class _EmbxPage extends StatelessWidget {
  const _EmbxPage({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: buildSettingsAppBar(context, Text(title)),
      body: ListenableBuilder(
        listenable: GetIt.instance<UserPreferences>(),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.only(bottom: _embxPageBottomPad),
          children: children,
        ),
      ),
    );
  }
}

/// A row that opens a deeper page.
Widget _embxEntry(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String subtitle,
  required Widget Function() page,
  bool autofocus = false,
}) => _TvSettingsListTile(
  autofocus: autofocus,
  leading: Icon(icon),
  title: Text(title),
  subtitle: Text(subtitle),
  trailing: const Icon(Icons.chevron_right),
  onTap: () => context.pushSettingsScreen(page()),
);

class _EmbxGeneralPage extends StatelessWidget {
  const _EmbxGeneralPage();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final langOptions = <String, String>{'system': l10n.systemLanguageDefault};
    final locales = List<Locale>.from(AppLocalizations.supportedLocales)
      ..sort((a, b) {
        final nameA =
            kLocaleDisplayNames[a.toLanguageTag()] ?? a.toLanguageTag();
        final nameB =
            kLocaleDisplayNames[b.toLanguageTag()] ?? b.toLanguageTag();
        return nameA.toLowerCase().compareTo(nameB.toLowerCase());
      });
    for (final locale in locales) {
      final tag = locale.toLanguageTag();
      langOptions[tag] = kLocaleDisplayNames[tag] ?? locale.toString();
    }

    return _EmbxPage(
      title: l10n.general,
      children: [
        _SectionHeader(l10n.settingsLanguageSection),
        adaptiveListSection(
          children: [
            StringPickerPreferenceTile(
              preference: UserPreferences.languageOverride,
              title: l10n.interfaceLanguage,
              icon: Icons.language,
              options: langOptions,
            ),
          ],
        ),
        _SectionHeader(l10n.clock),
        adaptiveListSection(
          children: [
            EnumPreferenceTile<ClockBehavior>(
              preference: UserPreferences.clockBehavior,
              title: l10n.clockDisplay,
              icon: Icons.access_time,
              labelOf: (v) => switch (v) {
                ClockBehavior.always => l10n.always,
                ClockBehavior.inMenus => l10n.inMenus,
                ClockBehavior.never => l10n.never,
              },
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.use24HourClock,
              title: l10n.settingsTwentyFourHourClock,
              subtitle: l10n.settingsTwentyFourHourClockSubtitle,
              icon: Icons.schedule,
            ),
            EnumPreferenceTile<DateFormatSetting>(
              preference: UserPreferences.dateFormat,
              title: l10n.settingsDateFormat,
              description: l10n.settingsDateFormatDescription,
              icon: Icons.calendar_today_outlined,
              labelOf: (v) => switch (v) {
                DateFormatSetting.system => l10n.dateFormatSystem,
                DateFormatSetting.monthDay => l10n.dateFormatMonthDay,
                DateFormatSetting.dayMonth => l10n.dateFormatDayMonth,
              },
            ),
          ],
        ),
        _SectionHeader(l10n.behavior),
        adaptiveListSection(
          children: [
            SwitchPreferenceTile(
              preference: UserPreferences.confirmExit,
              title: l10n.confirmExit,
              subtitle: l10n.showConfirmationBeforeExiting,
              icon: Icons.exit_to_app,
            ),
          ],
        ),
      ],
    );
  }
}

/// BK's Appearance: Home, cards and title pages. EmbX's look is BK's, so
/// only what BK offers is here; layout knobs stay at their EmbX values.
class _EmbxAppearancePage extends StatelessWidget {
  const _EmbxAppearancePage();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final themeMusicOn = GetIt.instance<UserPreferences>().get(
      UserPreferences.themeMusicEnabled,
    );
    return _EmbxPage(
      title: l10n.appearance,
      children: [
        _SectionHeader(l10n.home),
        adaptiveListSection(
          children: [
            _TvSettingsListTile(
              autofocus: true,
              leading: const Icon(Icons.view_agenda_outlined),
              title: const Text('Home Sections'),
              subtitle: const Text('Show, hide and order Home rows and libraries'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => unawaited(openHomeSections(context)),
            ),
          ],
        ),
        const _SectionHeader('Cards'),
        adaptiveListSection(
          children: [
            EnumPreferenceTile<PosterSize>(
              preference: UserPreferences.posterSize,
              title: 'Poster Size',
              icon: Icons.photo_size_select_large,
              values: const [
                PosterSize.small,
                PosterSize.medium,
                PosterSize.large,
                PosterSize.extraLarge,
              ],
              labelOf: (v) => switch (v) {
                PosterSize.small => l10n.small,
                PosterSize.medium => l10n.medium,
                PosterSize.large => l10n.large,
                PosterSize.extraLarge => l10n.extraLarge,
                PosterSize.grandparents => l10n.uiScaleGrandparents,
              },
            ),
            _embxEntry(
              context,
              icon: Icons.palette_outlined,
              title: 'Theme Colors',
              subtitle: 'Look, accent and selected colors',
              page: () => const _ThemeColorsScreen(),
            ),
          ],
        ),
        const _SectionHeader('Title Pages'),
        adaptiveListSection(
          children: [
            SwitchPreferenceTile(
              preference: UserPreferences.themeMusicEnabled,
              title: l10n.themeMusic,
              subtitle: l10n.playThemeMusicOnDetailPages,
              icon: Icons.music_note_outlined,
            ),
            if (themeMusicOn) ...[
              SliderPreferenceTile(
                preference: UserPreferences.themeMusicVolume,
                title: l10n.themeMusicVolume,
                icon: Icons.volume_up_outlined,
                min: 0,
                max: 100,
                divisions: 20,
                labelOf: (v) => '$v%',
              ),
              SwitchPreferenceTile(
                preference: UserPreferences.themeMusicLoop,
                title: l10n.loopThemeMusic,
                subtitle: l10n.loopThemeMusicSubtitle,
                icon: Icons.repeat,
              ),
            ],
            SwitchPreferenceTile(
              preference: UserPreferences.mediaBarTrailerCaptions,
              title: l10n.trailerCaptions,
              subtitle: l10n.trailerCaptionsDescription,
              icon: Icons.closed_caption_outlined,
              onChanged: _pushPersonalizationSync,
            ),
          ],
        ),
        _SectionHeader(l10n.libraries),
        adaptiveListSection(
          children: [
            SwitchPreferenceTile(
              preference: UserPreferences.groupItemsIntoCollections,
              title: l10n.groupItemsIntoCollections,
              subtitle: l10n.hideCollectionAssociatedItems,
              icon: Icons.collections_bookmark,
              onChanged: () => unawaited(_explainServerGrouping(context)),
            ),
          ],
        ),
      ],
    );
  }

  /// Grouping only hides items the server already joined into collections,
  /// so turning it on says so when the server's own grouping is off.
  Future<void> _explainServerGrouping(BuildContext context) async {
    _pushPersonalizationSync();
    if (!GetIt.instance<UserPreferences>().get(
      UserPreferences.groupItemsIntoCollections,
    )) {
      return;
    }
    try {
      final config = await GetIt.instance<MediaServerClient>().adminSystemApi
          .getServerConfiguration();
      bool flag(String key) =>
          (config[key] as bool?) ??
          (config['EnableGroupingIntoCollections'] as bool?) ??
          false;
      if (flag('EnableGroupingMoviesIntoCollections') &&
          flag('EnableGroupingShowsIntoCollections')) {
        return;
      }
    } catch (_) {}
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context);
    await showFocusRestoringDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.groupItemsIntoCollectionsDialogTitle),
        content: Text(l10n.groupItemsIntoCollectionsDialogMessage),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
  }
}

class _EmbxPlaybackPage extends StatelessWidget {
  const _EmbxPlaybackPage();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _EmbxPage(
      title: l10n.playback,
      children: [
        _SectionHeader(l10n.video),
        adaptiveListSection(
          children: [
            _embxEntry(
              context,
              autofocus: true,
              icon: Icons.high_quality_outlined,
              title: l10n.qualityAndDecoding,
              subtitle: l10n.qualityAndDecodingSubtitle,
              page: () => const _QualityDecodingScreen(),
            ),
            _embxEntry(
              context,
              icon: Icons.smart_display_outlined,
              title: l10n.player,
              subtitle: l10n.playerSettingsSubtitle,
              page: () => const _VideoPlaybackScreen(),
            ),
          ],
        ),
        _SectionHeader(l10n.audio),
        adaptiveListSection(
          children: [
            _embxEntry(
              context,
              icon: Icons.surround_sound_outlined,
              title: l10n.audio,
              subtitle: 'Passthrough, languages and output',
              page: () => const _AudioPreferencesScreen(),
            ),
          ],
        ),
        _SectionHeader(l10n.settingsSkippingAndQueueSection),
        adaptiveListSection(
          children: [
            _embxEntry(
              context,
              icon: Icons.skip_next_outlined,
              title: l10n.skippingAndAutoplay,
              subtitle: l10n.settingsAutomationAndQueueSubtitle,
              page: () => const _AutomationQueueScreen(),
            ),
          ],
        ),
        _SectionHeader(l10n.settingsAdvancedSection),
        adaptiveListSection(
          children: [
            _embxEntry(
              context,
              icon: Icons.settings_suggest_outlined,
              title: l10n.advancedPlayback,
              subtitle: l10n.advancedPlaybackSubtitle,
              page: () => const _AdvancedOptionsScreen(),
            ),
          ],
        ),
      ],
    );
  }
}
