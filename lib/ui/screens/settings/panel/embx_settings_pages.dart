part of '../settings_side_panel.dart';

/// The pages EmbX's Settings rail opens, laid out like BK's: one page per
/// section, settings in titled groups, deeper editors one step in.

/// The bottom padding every EmbX page leaves so its last row can scroll clear
/// of the screen edge.
const _embxPageBottomPad = 96.0;

/// One of the rail's pages. The page widget that builds it rebuilds on any
/// settings change (see [_EmbxRebuilding]), so its rows show what is saved.
class _EmbxPage extends StatelessWidget {
  const _EmbxPage({required this.title, required this.children, this.aside});

  final String title;
  final List<Widget> children;

  /// Docked to the right of the rows, as BK's subtitle preview.
  final Widget? aside;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      padding: const EdgeInsets.only(bottom: _embxPageBottomPad),
      children: children,
    );
    final aside = this.aside;
    return Scaffold(
      appBar: buildSettingsAppBar(context, Text(title)),
      body: aside == null
          ? list
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: list),
                const SizedBox(width: 22),
                aside,
              ],
            ),
    );
  }
}

/// A rail page that builds again whenever a setting changes, since its rows
/// read their values when built.
abstract class _EmbxRebuilding extends StatelessWidget {
  const _EmbxRebuilding();

  Widget buildPage(BuildContext context);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: GetIt.instance<UserPreferences>(),
    builder: (context, _) => buildPage(context),
  );
}

/// A settings screen's rows, as its own page or, [embedded], as a part of a
/// longer page.
Widget _settingsBody(
  BuildContext context, {
  required bool embedded,
  required String title,
  required List<Widget> children,
}) => embedded
    ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)
    : Scaffold(
        appBar: buildSettingsAppBar(context, Text(title)),
        body: ListView(children: children),
      );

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

UserPreferences get _embxPrefs => GetIt.instance<UserPreferences>();

/// A row showing a value that opens BK's picker.
class _EmbxPickerRow<T> extends StatelessWidget {
  const _EmbxPickerRow({
    required this.title,
    required this.values,
    required this.current,
    required this.labelOf,
    required this.onPick,
    this.subtitleOf,
    this.caption,
    this.autofocus = false,
  });

  final String title;
  final String? caption;
  final List<T> values;
  final T current;
  final String Function(T value) labelOf;
  final String? Function(T value)? subtitleOf;
  final ValueChanged<T> onPick;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return EmbxSettingsRow(
      autofocus: autofocus,
      title: Text(title),
      caption: caption,
      value: labelOf(current),
      chevron: true,
      onTap: () async {
        final picked = await showSettingsPicker<T>(
          context,
          title: title,
          values: values,
          current: current,
          labelOf: labelOf,
          subtitleOf: subtitleOf,
        );
        if (picked != null && picked != current) onPick(picked);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// General
// ---------------------------------------------------------------------------

/// How many profiles this server offers: the ones signed in on this TV and
/// the ones it lists publicly. Profile Selection only shows with more than
/// one, since a single shared login has nothing to pick. Asked once a session,
/// after the page is up.
abstract final class _ServerProfiles {
  static final count = ValueNotifier<int?>(null);
  static bool _asked = false;

  static void load() {
    if (_asked) return;
    _asked = true;
    final serverId = GetIt.instance<SessionRepository>().activeServerId;
    final server = serverId == null
        ? null
        : GetIt.instance<ServerRepository>().getServer(serverId);
    if (server == null) return;
    final users = GetIt.instance<ServerUserRepository>();
    final ids = {for (final u in users.getStoredServerUsers(server.id)) u.id};
    count.value = ids.length;
    if (ids.length > 1) return;
    unawaited(
      users.getPublicServerUsers(server).then((public) {
        ids.addAll(public.map((u) => u.id));
        count.value = ids.length;
      }, onError: (_) {}),
    );
  }
}

class _EmbxGeneralPage extends _EmbxRebuilding {
  const _EmbxGeneralPage();

  static String _profileLabel(ProfileLaunchBehavior behavior) =>
      switch (behavior) {
        ProfileLaunchBehavior.automatic => 'Automatic',
        ProfileLaunchBehavior.everyTime => 'Every Time',
        ProfileLaunchBehavior.afterOneHour => 'After 1 Hour',
        ProfileLaunchBehavior.afterTwelveHours => 'After 12 Hours',
      };

  static String _profileDetail(ProfileLaunchBehavior behavior) =>
      switch (behavior) {
        ProfileLaunchBehavior.automatic =>
          'Use the last profile selected on this TV. A protected profile can '
              'reopen without asking for its PIN.',
        ProfileLaunchBehavior.everyTime =>
          "Show Who's Watching whenever you return to EmbX.",
        ProfileLaunchBehavior.afterOneHour =>
          "Show Who's Watching when you've been away from EmbX for 1 hour.",
        ProfileLaunchBehavior.afterTwelveHours =>
          "Show Who's Watching when you've been away from EmbX for 12 hours.",
      };

  /// Profile Selection decides when the picker shows, so sign-in always
  /// reopens the last profile and a fixed auto-login target is cleared.
  static Future<void> _setProfileLaunch(ProfileLaunchBehavior behavior) async {
    final prefs = _embxPrefs;
    await prefs.set(UserPreferences.profileLaunchBehavior, behavior);
    await prefs.set(
      UserPreferences.autoLoginUserBehavior,
      UserSelectBehavior.lastUser,
    );
    await GetIt.instance<SessionRepository>().applyAutoLoginForBehavior(
      UserSelectBehavior.lastUser,
    );
  }

  @override
  Widget buildPage(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = _embxPrefs;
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

    _ServerProfiles.load();
    final profileLaunch = prefs.get(UserPreferences.profileLaunchBehavior);
    return _EmbxPage(
      title: l10n.general,
      children: [
        ValueListenableBuilder<int?>(
          valueListenable: _ServerProfiles.count,
          builder: (context, count, _) => (count ?? 0) < 2
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _SectionHeader('Startup'),
                    adaptiveListSection(
                      children: [
                        _EmbxPickerRow<ProfileLaunchBehavior>(
                          title: 'Profile Selection',
                          caption: _profileDetail(profileLaunch),
                          values: ProfileLaunchBehavior.values,
                          current: profileLaunch,
                          labelOf: _profileLabel,
                          subtitleOf: _profileDetail,
                          onPick: (value) => unawaited(_setProfileLaunch(value)),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
        const _SectionHeader('Languages'),
        adaptiveListSection(
          children: [
            StringPickerPreferenceTile(
              preference: UserPreferences.languageOverride,
              title: 'App Language',
              icon: Icons.language,
              options: langOptions,
            ),
          ],
        ),
        const _SectionHeader('Clock & Exit'),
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

// ---------------------------------------------------------------------------
// Appearance
// ---------------------------------------------------------------------------

enum _ThemeMusicMode { off, once, loop }

/// BK's Appearance: Home, cards and title pages. EmbX's look is BK's, so
/// only what BK offers is here; layout knobs stay at their EmbX values.
class _EmbxAppearancePage extends _EmbxRebuilding {
  const _EmbxAppearancePage();

  /// Rows the owner took off the page; their settings and code stay.
  static const _showRemovedRows = false;

  static _ThemeMusicMode _themeMusic(UserPreferences prefs) =>
      !prefs.get(UserPreferences.themeMusicEnabled)
      ? _ThemeMusicMode.off
      : prefs.get(UserPreferences.themeMusicLoop)
      ? _ThemeMusicMode.loop
      : _ThemeMusicMode.once;

  static Future<void> _setThemeMusic(_ThemeMusicMode mode) async {
    final prefs = _embxPrefs;
    await prefs.set(
      UserPreferences.themeMusicEnabled,
      mode != _ThemeMusicMode.off,
    );
    if (mode != _ThemeMusicMode.off) {
      await prefs.set(
        UserPreferences.themeMusicLoop,
        mode == _ThemeMusicMode.loop,
      );
    }
  }

  /// BK offers three sizes; the larger EmbX sizes read as Large.
  static PosterSize _posterSize(UserPreferences prefs) =>
      switch (prefs.get(UserPreferences.posterSize)) {
        PosterSize.small => PosterSize.small,
        PosterSize.medium => PosterSize.medium,
        _ => PosterSize.large,
      };

  static bool _showsTitleArt(UserPreferences prefs) =>
      DetailSectionVisibility.of(prefs).shows(DetailSection.logo);

  static Future<void> _setTitleArt(bool show) {
    final prefs = _embxPrefs;
    final key = detailSectionLayout.hiddenPreference;
    final hidden = detailSectionLayout.hidden(prefs);
    show ? hidden.remove(DetailSection.logo.id) : hidden.add(DetailSection.logo.id);
    return prefs.set(key, hidden.join(','));
  }

  @override
  Widget buildPage(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = _embxPrefs;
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
              subtitle: const Text(
                'Choose which Home rows are visible and the order they appear in.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => unawaited(openHomeSections(context)),
            ),
          ],
        ),
        const _SectionHeader('Cards'),
        adaptiveListSection(
          children: [
            EmbxSegmentedRow<PosterSize>(
              title: 'Poster Size',
              options: const [
                (PosterSize.small, 'Compact'),
                (PosterSize.medium, 'Standard'),
                (PosterSize.large, 'Large'),
              ],
              selected: _posterSize(prefs),
              onSelect: (size) =>
                  unawaited(prefs.set(UserPreferences.posterSize, size)),
            ),
            EmbxSettingsRow(
              title: const Text('Theme Colors'),
              // Not const: the samples read the live colours.
              trailing: (_) => _ThemeColorsRowSamples(),
              onTap: () => unawaited(showThemeColorsPanel(context)),
            ),
          ],
        ),
        const _SectionHeader('Title Pages'),
        adaptiveListSection(
          children: [
            EmbxSwitchRow(
              title: 'Show title art',
              caption: 'Show logo artwork instead of plain text.',
              value: _showsTitleArt(prefs),
              onChanged: (show) => unawaited(_setTitleArt(show)),
            ),
            EmbxSegmentedRow<_ThemeMusicMode>(
              title: l10n.themeMusic,
              caption: "Play a show's theme while viewing its page.",
              options: const [
                (_ThemeMusicMode.off, 'Off'),
                (_ThemeMusicMode.once, 'Once'),
                (_ThemeMusicMode.loop, 'Loop'),
              ],
              selected: _themeMusic(prefs),
              onSelect: (mode) => unawaited(_setThemeMusic(mode)),
            ),
            if (_showRemovedRows)
              SwitchPreferenceTile(
                preference: UserPreferences.showAdvisoryAge,
                title: 'Show Advisory Age',
                subtitle: 'Suggested viewer ages. Doesn’t restrict playback.',
              ),
            SwitchPreferenceTile(
              preference: UserPreferences.hideUnwatchedEpisodeImages,
              title: 'Blur unwatched episode images',
              subtitle: 'Hides spoilers until you start an episode.',
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.hideUnwatchedEpisodeOverviews,
              title: 'Hide unwatched episode descriptions',
              subtitle: 'Hides spoilers until you start an episode.',
            ),
          ],
        ),
        if (_showRemovedRows) ...[
          const _SectionHeader('More'),
          adaptiveListSection(
            children: [
              SwitchPreferenceTile(
                preference: UserPreferences.mediaBarTrailerCaptions,
                title: l10n.trailerCaptions,
                subtitle: l10n.trailerCaptionsDescription,
                icon: Icons.closed_caption_outlined,
                onChanged: _pushPersonalizationSync,
              ),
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

// ---------------------------------------------------------------------------
// Playback
// ---------------------------------------------------------------------------

enum _NextEpisodeMode { autoPlay, ask, off }

/// BK's Playback: one page, with EmbX's decoding, HDR, passthrough and
/// player options one step in under Advanced.
class _EmbxPlaybackPage extends _EmbxRebuilding {
  const _EmbxPlaybackPage();

  static _NextEpisodeMode _nextEpisode(UserPreferences prefs) {
    if (prefs.get(UserPreferences.autoplayNextEpisode)) {
      return _NextEpisodeMode.autoPlay;
    }
    return prefs.get(UserPreferences.nextUpBehavior) == NextUpBehavior.disabled
        ? _NextEpisodeMode.off
        : _NextEpisodeMode.ask;
  }

  static Future<void> _setNextEpisode(_NextEpisodeMode mode) async {
    final prefs = _embxPrefs;
    await prefs.set(
      UserPreferences.autoplayNextEpisode,
      mode == _NextEpisodeMode.autoPlay,
    );
    final behavior = prefs.get(UserPreferences.nextUpBehavior);
    if (mode == _NextEpisodeMode.off) {
      await prefs.set(UserPreferences.nextUpBehavior, NextUpBehavior.disabled);
    } else if (behavior == NextUpBehavior.disabled) {
      await prefs.set(UserPreferences.nextUpBehavior, NextUpBehavior.extended);
    }
  }

  static MediaSegmentAction _segment(UserPreferences prefs, MediaSegmentType type) =>
      parseMediaSegmentActions(
        prefs.get(UserPreferences.mediaSegmentActions),
      )[type] ??
      MediaSegmentAction.nothing;

  static Future<void> _setSegment(MediaSegmentType type, MediaSegmentAction action) {
    final prefs = _embxPrefs;
    return prefs.set(
      UserPreferences.mediaSegmentActions,
      withMediaSegmentAction(
        prefs.get(UserPreferences.mediaSegmentActions),
        type,
        action,
      ),
    );
  }

  @override
  Widget buildPage(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = _embxPrefs;
    final seekOptions = <int, String>{
      5000: l10n.fiveSeconds,
      10000: l10n.tenSeconds,
      15000: l10n.fifteenSeconds,
      30000: l10n.thirtySeconds,
      45000: l10n.settingsFortyFiveSeconds,
      60000: l10n.settingsSixtySeconds,
    };
    return _EmbxPage(
      title: l10n.playback,
      children: [
        const _SectionHeader('Video Quality'),
        adaptiveListSection(
          children: [
            EnumPreferenceTile<MaxVideoResolution>(
              autofocus: true,
              preference: UserPreferences.maxVideoResolution,
              title: 'Resolution',
              values: const [
                MaxVideoResolution.auto,
                MaxVideoResolution.res2160p,
                MaxVideoResolution.res1080p,
                MaxVideoResolution.res720p,
                MaxVideoResolution.res480p,
              ],
              labelOf: (v) => switch (v) {
                MaxVideoResolution.auto => l10n.auto,
                MaxVideoResolution.res480p => '480p',
                MaxVideoResolution.res720p => '720p',
                MaxVideoResolution.res1080p => '1080p',
                MaxVideoResolution.res2160p => '4K',
              },
            ),
            StringPickerPreferenceTile(
              preference: UserPreferences.maxBitrate,
              title: 'Max Bitrate',
              options: {
                'auto': l10n.auto,
                for (final mbps in const [200, 120, 80, 40, 20, 10, 5, 2, 1])
                  '$mbps': '$mbps Mbps',
              },
            ),
            EmbxSegmentedRow<BufferingQualityMode>(
              title: 'Lower quality when buffering',
              caption: 'What EmbX does on Auto when playback keeps buffering.',
              options: const [
                (BufferingQualityMode.never, 'Never'),
                (BufferingQualityMode.ask, 'Ask first'),
                (BufferingQualityMode.always, 'Automatically'),
              ],
              selected: prefs.get(UserPreferences.bufferingQualityMode),
              onSelect: (mode) => unawaited(
                prefs.set(UserPreferences.bufferingQualityMode, mode),
              ),
            ),
            const _ConnectionSpeedRow(),
          ],
        ),
        const _SectionHeader('Audio & Episodes'),
        adaptiveListSection(
          children: [
            StringPickerPreferenceTile(
              preference: UserPreferences.defaultAudioLanguage,
              title: 'Audio Language',
              options: {
                'auto': l10n.autoServerDefault,
                'originallanguage': l10n.originalLanguageLabel,
                ...supportedLanguageOptions,
              },
            ),
            EmbxSegmentedRow<_NextEpisodeMode>(
              title: 'Next episode',
              caption: 'What happens when an episode ends.',
              options: const [
                (_NextEpisodeMode.autoPlay, 'Auto-play'),
                (_NextEpisodeMode.ask, 'Ask'),
                (_NextEpisodeMode.off, 'Off'),
              ],
              selected: _nextEpisode(prefs),
              onSelect: (mode) => unawaited(_setNextEpisode(mode)),
            ),
            EmbxSegmentedRow<MediaSegmentAction>(
              title: 'Skip Intros',
              options: const [
                (MediaSegmentAction.nothing, 'Never'),
                (MediaSegmentAction.askToSkip, 'Ask to skip'),
                (MediaSegmentAction.skip, 'Skip automatically'),
              ],
              selected: _segment(prefs, MediaSegmentType.intro),
              onSelect: (action) =>
                  unawaited(_setSegment(MediaSegmentType.intro, action)),
            ),
            EmbxSwitchRow(
              title: 'Auto-skip recaps',
              caption:
                  'Skip "previously on" recaps automatically when EmbX can '
                  'detect them.',
              value: _segment(prefs, MediaSegmentType.recap) == MediaSegmentAction.skip,
              onChanged: (on) => unawaited(
                _setSegment(
                  MediaSegmentType.recap,
                  on ? MediaSegmentAction.skip : MediaSegmentAction.askToSkip,
                ),
              ),
            ),
            EmbxSwitchRow(
              title: 'Skip Credits',
              value: _segment(prefs, MediaSegmentType.outro) == MediaSegmentAction.skip,
              onChanged: (on) => unawaited(
                _setSegment(
                  MediaSegmentType.outro,
                  on ? MediaSegmentAction.skip : MediaSegmentAction.askToSkip,
                ),
              ),
            ),
            EnumPreferenceTile<StillWatchingBehavior>(
              preference: UserPreferences.stillWatchingBehavior,
              title: 'Still Watching Prompt',
              labelOf: (v) => v == StillWatchingBehavior.disabled
                  ? 'Off'
                  : '${v.episodes} episodes',
            ),
          ],
        ),
        const _SectionHeader('Video'),
        adaptiveListSection(
          children: [
            IntPickerPreferenceTile(
              preference: UserPreferences.skipBackLength,
              title: 'Skip back',
              options: seekOptions,
            ),
            IntPickerPreferenceTile(
              preference: UserPreferences.skipForwardLength,
              title: 'Skip forward',
              options: seekOptions,
            ),
          ],
        ),
        const _SectionHeader('Advanced'),
        adaptiveListSection(
          children: [
            _embxEntry(
              context,
              icon: Icons.settings_suggest_outlined,
              title: 'Advanced',
              subtitle: 'HDR, decoding, passthrough and player',
              page: () => const _EmbxPlaybackAdvancedPage(),
            ),
          ],
        ),
      ],
    );
  }
}

/// Playback → Advanced: everything EmbX adds to BK's Playback page, on one
/// page.
class _EmbxPlaybackAdvancedPage extends StatelessWidget {
  const _EmbxPlaybackAdvancedPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: buildSettingsAppBar(context, const Text('Advanced')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: _embxPageBottomPad),
        children: const [
          _QualityDecodingScreen(embedded: true),
          _AudioPreferencesScreen(embedded: true),
          _VideoPlaybackScreen(embedded: true),
          _AutomationQueueScreen(embedded: true),
          _AdvancedOptionsScreen(embedded: true),
        ],
      ),
    );
  }
}

/// BK's Connection speed row: the last measured speed of the link to the
/// server, and OK to test it again. The Auto bitrate uses the same reading.
class _ConnectionSpeedRow extends StatefulWidget {
  const _ConnectionSpeedRow();

  @override
  State<_ConnectionSpeedRow> createState() => _ConnectionSpeedRowState();
}

class _ConnectionSpeedRowState extends State<_ConnectionSpeedRow> {
  final _service = GetIt.instance<AutoBitrateService>();
  ({int bps, DateTime measuredAt})? _last;
  bool _testing = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      _service.lastMeasurement().then((last) {
        if (mounted) setState(() => _last = last);
      }),
    );
  }

  Future<void> _test() async {
    if (_testing) return;
    setState(() {
      _testing = true;
      _failed = false;
    });
    final result = await _service.testNow();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _failed = result == null;
      _last = result ?? _last;
    });
  }

  String _value(BuildContext context) {
    if (_testing) return 'Testing…';
    if (_failed) return "Couldn't measure. Try again.";
    final last = _last;
    if (last == null) return 'Not measured yet';
    final mbps = last.bps / 1000000;
    final speed = mbps >= 10 ? '${mbps.round()} Mbps' : '${mbps.toStringAsFixed(1)} Mbps';
    final localizations = MaterialLocalizations.of(context);
    final at = last.measuredAt;
    final now = DateTime.now();
    final when = at.year == now.year && at.month == now.month && at.day == now.day
        ? localizations.formatTimeOfDay(TimeOfDay.fromDateTime(at))
        : localizations.formatShortMonthDay(at);
    return '$speed · measured $when';
  }

  @override
  Widget build(BuildContext context) {
    final method = _service.lastTestMethod;
    return EmbxSettingsRow(
      title: const Text('Connection speed'),
      value: _value(context),
      caption: isEmbxLab && method != null
          ? 'Lab: the last test used $method.'
          : 'OK tests the connection to the server again.',
      chevron: true,
      onTap: _test,
    );
  }
}

/// BK's HEVC Level Override, like Plex's "ignore level": files tagged above
/// the level this TV's decoder reports direct play instead of transcoding.
/// Applies from the next play.
class _HevcLevelTile extends StatelessWidget {
  const _HevcLevelTile();

  static const _levels = [0, 150, 153, 156, 180, 183, 186];

  static String _label(int level) =>
      level == 0 ? 'Auto' : '${level ~/ 30}.${level % 30 ~/ 3}';

  @override
  Widget build(BuildContext context) {
    final prefs = _embxPrefs;
    return _EmbxPickerRow<int>(
      title: 'HEVC Level Override',
      values: _levels,
      current: prefs.get(UserPreferences.hevcLevelOverride),
      labelOf: _label,
      subtitleOf: (level) => level == 0
          ? 'The level this TV reports. A higher level lets the server direct '
                'play HEVC files tagged above it; a file that is truly too much '
                'for this TV may stutter.'
          : null,
      onPick: (level) {
        PlatformDetection.hevcLevelOverride = level;
        unawaited(prefs.set(UserPreferences.hevcLevelOverride, level));
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Subtitles
// ---------------------------------------------------------------------------

enum _SubtitleBehavior { off, auto, always }

enum _SubtitleBackground { box, shadow, outline, none }

int _alphaPercent(int argb) => ((argb >> 24) & 0xFF) * 100 ~/ 255;

int _withAlphaPercent(int argb, int percent) =>
    ((percent * 255 ~/ 100) << 24) | (argb & 0xFFFFFF);

/// The option in [options] nearest [value].
T _nearest<T extends num>(List<T> options, num value) => options.reduce(
  (best, option) =>
      (option - value).abs() < (best - value).abs() ? option : best,
);

/// BK's Subtitles: Tracks and Appearance with a live preview docked right,
/// then EmbX's own subtitle options.
class _EmbxSubtitlesPage extends _EmbxRebuilding {
  const _EmbxSubtitlesPage();

  static const _fontSizes = [16.0, 20.0, 24.0, 28.0, 34.0];
  static const _positions = [0.04, 0.14, 0.30];
  static const _opacities = [25, 50, 75, 100];

  static const _fontColors = [
    Color(0xFFFFFFFF),
    Color(0xFFFACC15),
    Color(0xFF22C55E),
    Color(0xFF06B6D4),
    Color(0xFFD946EF),
    Color(0xFFEF4444),
    Color(0xFF3B82F6),
    Color(0xFF9CA3AF),
    Color(0xFF000000),
  ];
  static const _backgroundColors = [
    Color(0xFF000000),
    Color(0xFF374151),
    Color(0xFF1E3A5F),
    Color(0xFF7F1D1D),
    Color(0xFF14532D),
  ];
  static const _outlineColors = [
    Color(0xFF000000),
    Color(0xFF374151),
    Color(0xFFFFFFFF),
    Color(0xFF1E3A5F),
  ];

  static _SubtitleBehavior _behavior(UserPreferences prefs) =>
      switch (prefs.get(UserPreferences.subtitleMode)) {
        SubtitleMode.none || SubtitleMode.forced => _SubtitleBehavior.off,
        SubtitleMode.always => _SubtitleBehavior.always,
        _ => _SubtitleBehavior.auto,
      };

  /// Auto keeps a foreign-audio or flagged choice already made.
  static Future<void> _setBehavior(_SubtitleBehavior behavior) {
    final prefs = _embxPrefs;
    final mode = prefs.get(UserPreferences.subtitleMode);
    return prefs.set(UserPreferences.subtitleMode, switch (behavior) {
      _SubtitleBehavior.off => SubtitleMode.none,
      _SubtitleBehavior.always => SubtitleMode.always,
      _SubtitleBehavior.auto =>
        mode == SubtitleMode.foreign ? mode : SubtitleMode.flagged,
    });
  }

  static _SubtitleBackground _background(UserPreferences prefs) {
    if (_alphaPercent(prefs.get(UserPreferences.subtitlesBackgroundColor)) > 0) {
      return _SubtitleBackground.box;
    }
    if (prefs.get(UserPreferences.subtitlesShadow)) {
      return _SubtitleBackground.shadow;
    }
    return prefs.get(UserPreferences.subtitlesStrokeWidth) > 0
        ? _SubtitleBackground.outline
        : _SubtitleBackground.none;
  }

  /// The box keeps its colour while hidden, so it comes back the same.
  static Future<void> _setBackground(_SubtitleBackground style) async {
    final prefs = _embxPrefs;
    final box = prefs.get(UserPreferences.subtitlesBackgroundColor);
    await prefs.set(
      UserPreferences.subtitlesBackgroundColor,
      style == _SubtitleBackground.box
          ? _withAlphaPercent(box, _alphaPercent(box) > 0 ? _alphaPercent(box) : 75)
          : box & 0xFFFFFF,
    );
    await prefs.set(
      UserPreferences.subtitlesShadow,
      style == _SubtitleBackground.shadow,
    );
    final stroke = prefs.get(UserPreferences.subtitlesStrokeWidth);
    if (style == _SubtitleBackground.outline && stroke == 0) {
      await prefs.set(UserPreferences.subtitlesStrokeWidth, 100);
    } else if (style == _SubtitleBackground.none) {
      await prefs.set(UserPreferences.subtitlesStrokeWidth, 0);
    }
  }

  static Future<void> _setColor(Preference<int> preference, Color color) {
    final prefs = _embxPrefs;
    final alpha = prefs.get(preference) & 0xFF000000;
    return prefs.set(preference, alpha | (color.toARGB32() & 0xFFFFFF));
  }

  static Future<void> _resetStyle(BuildContext context) async {
    final confirmed = await showFocusRestoringDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset subtitle style?'),
        content: const Text(
          'Restores font, color, background and position to defaults.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppLocalizations.of(dialogContext).cancel),
          ),
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final prefs = _embxPrefs;
    Future<void> reset<T>(Preference<T> preference) =>
        prefs.set(preference, preference.defaultValue);
    await reset(UserPreferences.subtitlesTextColor);
    await reset(UserPreferences.subtitlesBackgroundColor);
    await reset(UserPreferences.subtitleTextStrokeColor);
    await reset(UserPreferences.subtitlesTextSize);
    await reset(UserPreferences.subtitlesTextWeight);
    await reset(UserPreferences.subtitlesOffsetPosition);
    await reset(UserPreferences.subtitlesStrokeWidth);
    await reset(UserPreferences.subtitlesShadow);
    await reset(UserPreferences.subtitlesFont);
  }

  @override
  Widget buildPage(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = _embxPrefs;
    final system = prefs.get(UserPreferences.subtitlesUseSystemStyle);
    final background = _background(prefs);
    final stroke = prefs.get(UserPreferences.subtitlesStrokeWidth);
    final textColor = prefs.get(UserPreferences.subtitlesTextColor);
    final boxColor = prefs.get(UserPreferences.subtitlesBackgroundColor);
    final langOptions = {'': l10n.none, ...supportedLanguageOptions};

    return _EmbxPage(
      title: l10n.subtitles,
      aside: const _SubtitlePreviewCard(),
      children: [
        const _SectionHeader('Tracks'),
        adaptiveListSection(
          children: [
            StringPickerPreferenceTile(
              preference: UserPreferences.defaultSubtitleLanguage,
              title: 'Language',
              options: langOptions,
            ),
            EmbxSegmentedRow<_SubtitleBehavior>(
              title: 'Behavior',
              options: const [
                (_SubtitleBehavior.off, 'Off'),
                (_SubtitleBehavior.auto, 'Auto'),
                (_SubtitleBehavior.always, 'Always'),
              ],
              selected: _behavior(prefs),
              onSelect: (behavior) => unawaited(_setBehavior(behavior)),
            ),
            // Auto and Always already pick forced tracks; with Off this
            // still shows them.
            EmbxSwitchRow(
              title: 'Show Forced',
              value: prefs.get(UserPreferences.subtitleMode) != SubtitleMode.none,
              onChanged: _behavior(prefs) != _SubtitleBehavior.off
                  ? null
                  : (on) => unawaited(
                      prefs.set(
                        UserPreferences.subtitleMode,
                        on ? SubtitleMode.forced : SubtitleMode.none,
                      ),
                    ),
            ),
          ],
        ),
        const _SectionHeader('Appearance'),
        adaptiveListSection(
          children: [
            SwitchPreferenceTile(
              preference: UserPreferences.subtitlesUseSystemStyle,
              title: 'Use system captions',
              onChanged: () => unawaited(SystemCaptionStyle.refresh()),
            ),
            if (!system) ...[
              EmbxSegmentedRow<double>(
                title: 'Font Size',
                options: const [
                  (16.0, 'S'),
                  (20.0, 'M'),
                  (24.0, 'L'),
                  (28.0, 'XL'),
                  (34.0, '2XL'),
                ],
                selected: _nearest(
                  _fontSizes,
                  prefs.get(UserPreferences.subtitlesTextSize),
                ),
                onSelect: (size) => unawaited(
                  prefs.set(UserPreferences.subtitlesTextSize, size),
                ),
              ),
              const SubtitleFontTile(),
              EmbxSwatchRow(
                title: 'Font Color',
                colors: _fontColors,
                selected: Color(textColor),
                onSelect: (color) =>
                    unawaited(_setColor(UserPreferences.subtitlesTextColor, color)),
              ),
              EmbxSegmentedRow<int>(
                title: 'Text Opacity',
                options: [for (final p in _opacities) (p, '$p%')],
                selected: _nearest(_opacities, _alphaPercent(textColor)),
                onSelect: (percent) => unawaited(
                  prefs.set(
                    UserPreferences.subtitlesTextColor,
                    _withAlphaPercent(textColor, percent),
                  ),
                ),
              ),
              EmbxSegmentedRow<_SubtitleBackground>(
                title: 'Background Style',
                options: const [
                  (_SubtitleBackground.box, 'Box'),
                  (_SubtitleBackground.shadow, 'Drop Shadow'),
                  (_SubtitleBackground.outline, 'Outline'),
                  (_SubtitleBackground.none, 'None'),
                ],
                selected: background,
                onSelect: (style) => unawaited(_setBackground(style)),
              ),
              if (background == _SubtitleBackground.box) ...[
                EmbxSegmentedRow<int>(
                  title: 'Background Opacity',
                  options: [for (final p in _opacities) (p, '$p%')],
                  selected: _nearest(_opacities, _alphaPercent(boxColor)),
                  onSelect: (percent) => unawaited(
                    prefs.set(
                      UserPreferences.subtitlesBackgroundColor,
                      _withAlphaPercent(boxColor, percent),
                    ),
                  ),
                ),
                EmbxSwatchRow(
                  title: 'Background Color',
                  colors: _backgroundColors,
                  selected: Color(boxColor),
                  onSelect: (color) => unawaited(
                    _setColor(UserPreferences.subtitlesBackgroundColor, color),
                  ),
                ),
              ],
              if (background == _SubtitleBackground.box ||
                  background == _SubtitleBackground.shadow)
                EmbxSwitchRow(
                  title: 'Text Outline',
                  value: stroke > 0,
                  onChanged: (on) => unawaited(
                    prefs.set(UserPreferences.subtitlesStrokeWidth, on ? 100 : 0),
                  ),
                ),
              if (stroke > 0)
                EmbxSwatchRow(
                  title: 'Outline Color',
                  colors: _outlineColors,
                  selected: Color(prefs.get(UserPreferences.subtitleTextStrokeColor)),
                  onSelect: (color) => unawaited(
                    _setColor(UserPreferences.subtitleTextStrokeColor, color),
                  ),
                ),
              EmbxSegmentedRow<double>(
                title: 'Position',
                options: const [
                  (0.04, 'Bottom'),
                  (0.14, 'Lower Third'),
                  (0.30, 'Higher'),
                ],
                selected: _nearest(
                  _positions,
                  prefs.get(UserPreferences.subtitlesOffsetPosition),
                ),
                onSelect: (offset) => unawaited(
                  prefs.set(UserPreferences.subtitlesOffsetPosition, offset),
                ),
              ),
              EmbxSettingsRow(
                destructive: true,
                title: const Text('Reset Style'),
                onTap: () => unawaited(_resetStyle(context)),
              ),
            ],
          ],
        ),
        const _SectionHeader('More'),
        adaptiveListSection(
          children: [
            SwitchPreferenceTile(
              preference: UserPreferences.rewindSubtitles,
              title: l10n.rewindSubtitles,
              subtitle: l10n.rewindSubtitlesDescription,
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.quickSubtitleToggle,
              title: l10n.quickSubtitleToggle,
              subtitle: l10n.quickSubtitleToggleDescriptionTv,
            ),
            if (prefs.get(UserPreferences.quickSubtitleToggle))
              SwitchPreferenceTile(
                preference: UserPreferences.quickSubtitleToggleToast,
                title: l10n.quickSubtitleToggleToast,
                subtitle: l10n.quickSubtitleToggleToastDescription,
              ),
            StringPickerPreferenceTile(
              preference: UserPreferences.fallbackSubtitleLanguage,
              title: l10n.fallbackSubtitleLanguage,
              options: langOptions,
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.preferSdhSubtitles,
              title: l10n.preferSdhSubtitles,
              subtitle: l10n.preferSdhSubtitlesSubtitle,
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.preferTextSubtitles,
              title: l10n.preferTextSubtitles,
              subtitle: l10n.preferTextSubtitlesSubtitle,
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.preferExternalSubtitles,
              title: l10n.preferExternalSubtitles,
              subtitle: l10n.preferExternalSubtitlesSubtitle,
            ),
            MultiSelectPreferenceTile(
              preference: UserPreferences.subtitleDownloadLanguages,
              title: l10n.subtitleDownloadLanguages,
              description: l10n.subtitleDownloadLanguagesDescription,
              // Every language, since the providers cover far more than the
              // app is translated into.
              options: kIso6392Languages,
              emptyLabel: l10n.auto,
              maxSelected: maxSubtitleDownloadLanguages,
            ),
            _embxEntry(
              context,
              icon: Icons.style,
              title: 'More style options',
              subtitle: 'Shadow, bold and a separate HDR style',
              page: () => const SubtitleCustomizationScreen(),
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.subtitlesUseEmbeddedStyles,
              title: l10n.subtitlesUseEmbeddedStyles,
              subtitle: l10n.subtitlesUseEmbeddedStylesSubtitle,
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.subtitlesUseEmbeddedFontSizes,
              title: l10n.subtitlesUseEmbeddedFontSizes,
              subtitle: l10n.subtitlesUseEmbeddedFontSizesSubtitle,
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.pgsDirectPlay,
              title: l10n.pgsDirectPlay,
              subtitle: l10n.directPlayPgsSubtitles,
            ),
            SwitchPreferenceTile(
              preference: UserPreferences.assDirectPlay,
              title: l10n.assSsaDirectPlay,
              subtitle: l10n.directPlayAssSsaSubtitles,
            ),
          ],
        ),
      ],
    );
  }
}

/// BK's docked subtitle preview: a dark frame with a sample line drawn in
/// the style the player will use.
class _SubtitlePreviewCard extends StatelessWidget {
  const _SubtitlePreviewCard();

  @override
  Widget build(BuildContext context) {
    final prefs = _embxPrefs;
    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) {
        final style = SubtitleStyle.resolve(prefs, isHdr: false);
        final fontSize = style.fontSize * 0.85;
        final family = style.fontFamily.isEmpty ? null : style.fontFamily;
        final weight = FontWeight.values[(style.fontWeight ~/ 100 - 1).clamp(0, 8)];
        final shadows = style.shadowColor == 0
            ? null
            : [
                Shadow(
                  color: Color(style.shadowColor),
                  offset: Offset(
                    fontSize * style.shadowOffset,
                    fontSize * style.shadowOffset,
                  ),
                  blurRadius: fontSize * style.shadowBlur,
                ),
              ];
        const sample = 'Subtitles look like this';
        return Container(
          width: 298,
          margin: const EdgeInsets.only(top: 29, right: 4),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Container(
            height: 158,
            padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + 120 * style.verticalOffset),
            alignment: Alignment.bottomCenter,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF3E4452), Color(0xFF14161D), Color(0xFF0A0B0F)],
              ),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Color(style.backgroundColor),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Stack(
                children: [
                  if (style.strokeScale > 0)
                    Text(
                      sample,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: fontSize,
                        fontFamily: family,
                        fontWeight: weight,
                        foreground: Paint()
                          ..style = PaintingStyle.stroke
                          ..strokeWidth = 2.4 * style.strokeScale
                          ..color = Color(style.strokeColor),
                      ),
                    ),
                  Text(
                    sample,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontFamily: family,
                      fontWeight: weight,
                      color: Color(style.textColor),
                      shadows: shadows,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
