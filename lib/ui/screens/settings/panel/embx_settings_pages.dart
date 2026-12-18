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

class _EmbxGeneralPage extends StatefulWidget {
  const _EmbxGeneralPage();

  @override
  State<_EmbxGeneralPage> createState() => _EmbxGeneralPageState();
}

class _EmbxGeneralPageState extends State<_EmbxGeneralPage> {
  @override
  void initState() {
    super.initState();
    if (GetIt.instance.isRegistered<PosterBadgeRepository>()) {
      unawaited(GetIt.instance<PosterBadgeRepository>().checkAvailable());
    }
  }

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
        _SectionHeader(l10n.theme),
        adaptiveListSection(
          children: [
            _embxEntry(
              context,
              icon: Icons.palette_outlined,
              title: 'Theme Colors',
              subtitle: 'Look, accent and selected colors',
              page: () => const _ThemeColorsScreen(),
            ),
            EnumPreferenceTile<OledMode>(
              preference: UserPreferences.oledMode,
              title: l10n.oledMode,
              description: l10n.oledModeSubtitle,
              icon: Icons.contrast,
              labelOf: (v) => switch (v) {
                OledMode.off => l10n.off,
                OledMode.subtle => l10n.oledModeSubtle,
                OledMode.vivid => l10n.oledModeVivid,
              },
            ),
          ],
        ),
        _SectionHeader(l10n.display),
        adaptiveListSection(
          children: [
            EnumPreferenceTile<PosterSize>(
              preference: UserPreferences.posterSize,
              title: l10n.cardSize,
              icon: Icons.photo_size_select_large,
              labelOf: (v) => switch (v) {
                PosterSize.small => l10n.small,
                PosterSize.medium => l10n.medium,
                PosterSize.large => l10n.large,
                PosterSize.extraLarge => l10n.extraLarge,
                PosterSize.grandparents => l10n.uiScaleGrandparents,
              },
            ),
            EnumPreferenceTile<DesktopUiScale>(
              preference: UserPreferences.desktopUiScale,
              title: l10n.desktopUiScale,
              icon: Icons.zoom_out_map,
              labelOf: (v) => switch (v) {
                DesktopUiScale.small => l10n.small,
                DesktopUiScale.medium => l10n.medium,
                DesktopUiScale.large => l10n.large,
                DesktopUiScale.extraLarge => l10n.extraLarge,
                DesktopUiScale.grandparents => l10n.uiScaleGrandparents,
                DesktopUiScale.greatGrandparents =>
                  l10n.uiScaleGreatGrandparents,
              },
            ),
            EnumPreferenceTile<WatchedIndicatorBehavior>(
              preference: UserPreferences.watchedIndicatorBehavior,
              title: l10n.watchedIndicators,
              icon: Icons.check_circle,
              labelOf: (v) => switch (v) {
                WatchedIndicatorBehavior.always => l10n.always,
                WatchedIndicatorBehavior.hideUnwatched => l10n.hideUnwatched,
                WatchedIndicatorBehavior.episodesOnly => l10n.episodesOnly,
                WatchedIndicatorBehavior.never => l10n.never,
              },
            ),
            if (_posterLabelsAvailable)
              SwitchPreferenceTile(
                preference: UserPreferences.showPosterLabels,
                title: l10n.showPosterLabels,
                subtitle: l10n.showPosterLabelsSubtitle,
                icon: Icons.label_outline,
              ),
            SwitchPreferenceTile(
              preference: UserPreferences.cardFocusExpansion,
              title: l10n.focusExpansionAnimation,
              subtitle: l10n.scaleFocusedCards,
              icon: Icons.zoom_in,
            ),
          ],
        ),
        _SectionHeader(l10n.behavior),
        adaptiveListSection(
          children: [
            EnumPreferenceTile<KeyboardStyle>(
              preference: UserPreferences.keyboardStyle,
              title: l10n.keyboardStyle,
              description: l10n.keyboardStyleDescription,
              icon: Icons.keyboard_alt_outlined,
              labelOf: (v) => switch (v) {
                KeyboardStyle.native => l10n.keyboardStyleNative,
                KeyboardStyle.classic => l10n.keyboardStyleClassic,
                KeyboardStyle.glass => l10n.keyboardStyleGlass,
                KeyboardStyle.docked => l10n.keyboardStyleDocked,
              },
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.confirmExit,
              title: l10n.confirmExit,
              subtitle: l10n.showConfirmationBeforeExiting,
              icon: Icons.exit_to_app,
            ),
          ],
        ),
        _SectionHeader(l10n.performanceMode),
        adaptiveListSection(
          children: [
            EnumPreferenceTile<DevicePerformanceMode>(
              preference: UserPreferences.performanceMode,
              title: l10n.performanceMode,
              description: l10n.performanceModeSubtitle,
              icon: Icons.speed_outlined,
              labelOf: (v) => switch (v) {
                DevicePerformanceMode.auto => l10n.performanceModeAuto,
                DevicePerformanceMode.standard => l10n.performanceModeStandard,
                DevicePerformanceMode.reduced => l10n.performanceModeReduced,
              },
            ),
            EnumPreferenceTile<RendererMode>(
              preference: UserPreferences.rendererMode,
              title: l10n.rendererMode,
              description: l10n.rendererModeSubtitle,
              icon: Icons.brush_outlined,
              labelOf: (v) => switch (v) {
                RendererMode.auto => l10n.rendererModeAuto,
                RendererMode.skia => l10n.rendererModeSkia,
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _EmbxHomeLibrariesPage extends StatelessWidget {
  const _EmbxHomeLibrariesPage();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = GetIt.instance<UserPreferences>();

    // Home and the libraries share one answer for these, so the switch
    // writes the library twin of the Home preference it shows.
    Widget sharedSwitch({
      required Preference<bool> home,
      required Preference<bool> library,
      required String title,
      required String subtitle,
      required IconData icon,
    }) => SwitchPreferenceTile(
      preference: home,
      title: title,
      subtitle: subtitle,
      icon: icon,
      onChanged: () {
        unawaited(prefs.set(library, prefs.get(home)));
        _pushPersonalizationSync();
      },
    );

    return _EmbxPage(
      title: 'Home & Libraries',
      children: [
        _SectionHeader(l10n.homeScreen),
        adaptiveListSection(
          children: [
            _embxEntry(
              context,
              autofocus: true,
              icon: Icons.view_agenda_outlined,
              title: 'Home layout',
              subtitle: 'Show, hide and reorder libraries and Home rows',
              page: () => const HomeLayoutScreen(),
            ),
            _embxEntry(
              context,
              icon: Icons.list,
              title: l10n.homeRows,
              subtitle: l10n.homeRowsSubtitle,
              page: () => const HomeSectionsScreen(),
            ),
            _embxEntry(
              context,
              icon: Icons.tune,
              title: l10n.rowOptions,
              subtitle: l10n.rowOptionsSubtitle,
              page: () => const HomeRowTogglesScreen(),
            ),
            _embxEntry(
              context,
              icon: Icons.featured_play_list,
              title: l10n.mediaBar,
              subtitle: l10n.featuredContentAppearance,
              page: () => const MediaBarSettingsScreen(),
            ),
          ],
        ),
        _SectionHeader(l10n.display),
        adaptiveListSection(
          children: [
            SwitchPreferenceTile(
              preference: UserPreferences.hideHomeMediaDescription,
              title: l10n.hideHomeMediaDescription,
              subtitle: l10n.hideHomeMediaDescriptionSubtitle,
              icon: Icons.description_outlined,
              onChanged: _pushPersonalizationSync,
            ),
            sharedSwitch(
              home: UserPreferences.hideHomeWatchProgress,
              library: UserPreferences.hideLibraryWatchProgress,
              title: l10n.hideHomeWatchProgress,
              subtitle: l10n.hideHomeWatchProgressSubtitle,
              icon: Icons.linear_scale,
            ),
            sharedSwitch(
              home: UserPreferences.hideHomeUnwatchedCount,
              library: UserPreferences.hideLibraryUnwatchedCount,
              title: l10n.hideHomeUnwatchedCount,
              subtitle: l10n.hideHomeUnwatchedCountSubtitle,
              icon: Icons.filter_9_plus_outlined,
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.homeRowsRatings.additionalRatings,
              title: l10n.additionalRatings,
              subtitle: l10n.showMdbListAndTmdbRatings,
              icon: Icons.star,
              onChanged: _pushPersonalizationSync,
            ),
          ],
        ),
        _SectionHeader(l10n.libraries),
        adaptiveListSection(
          children: [
            EnumPreferenceTile<LibraryStyle>(
              preference: UserPreferences.libraryStyle,
              title: l10n.libraryStyle,
              description: l10n.libraryStyleDescription,
              icon: Icons.view_sidebar_outlined,
              labelOf: (v) => switch (v) {
                LibraryStyle.classic => l10n.libraryStyleClassic,
                LibraryStyle.modern => l10n.libraryStyleModern,
                LibraryStyle.docked => l10n.libraryStyleDocked,
              },
              onChanged: _pushPersonalizationSync,
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.groupItemsIntoCollections,
              title: l10n.groupItemsIntoCollections,
              subtitle: l10n.hideCollectionAssociatedItems,
              icon: Icons.collections_bookmark,
              onChanged: () => unawaited(_explainServerGrouping(context)),
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.libraryCardTitles,
              title: l10n.libraryCardTitles,
              subtitle: l10n.libraryCardTitlesDescription,
              icon: Icons.title,
              onChanged: _pushPersonalizationSync,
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

class _EmbxShowPagesPage extends StatelessWidget {
  const _EmbxShowPagesPage();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = GetIt.instance<UserPreferences>();
    final themeMusicOn = prefs.get(UserPreferences.themeMusicEnabled);
    return _EmbxPage(
      title: 'Show Pages',
      children: [
        _SectionHeader(l10n.display),
        adaptiveListSection(
          children: [
            SwitchPreferenceTile(
              preference: UserPreferences.detailsBackdropEnabled,
              title: l10n.detailsScreenBackdrop,
              icon: Icons.photo,
              onChanged: _pushPersonalizationSync,
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.minimalistEpisodeDetails,
              title: l10n.minimalistEpisodeDetails,
              subtitle: l10n.minimalistEpisodeDetailsSubtitle,
              icon: Icons.subject,
              onChanged: _pushPersonalizationSync,
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.detailShowFullDate,
              title: l10n.detailShowFullDate,
              subtitle: l10n.detailShowFullDateSubtitle,
              icon: Icons.calendar_today_outlined,
              onChanged: _pushPersonalizationSync,
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.mediaBarTrailerCaptions,
              title: l10n.trailerCaptions,
              subtitle: l10n.trailerCaptionsDescription,
              icon: Icons.closed_caption_outlined,
              onChanged: _pushPersonalizationSync,
            ),
          ],
        ),
        _SectionHeader(l10n.themeMusic),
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
              SwitchPreferenceTile(
                preference: UserPreferences.themeMusicOnHomeRows,
                title: l10n.themeMusicOnHomeRows,
                subtitle: l10n.playWhenBrowsingHomeScreen,
                icon: Icons.home_outlined,
              ),
            ],
          ],
        ),
      ],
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
