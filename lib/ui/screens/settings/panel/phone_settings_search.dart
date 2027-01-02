part of '../settings_side_panel.dart';

/// One row of a phone's Settings, for the search to find.
class _PhoneSetting {
  const _PhoneSetting(
    this.title, {
    required this.section,
    this.pages = const [],
    this.page,
    this.keywords = '',
  });

  /// The row as its page names it.
  final String title;
  final String section;

  /// The pages between [section] and the row, by name.
  final List<String> pages;

  /// Opens the last of [pages]. Null for a row on the section's own page.
  final Widget Function()? page;

  /// Other words someone might look for.
  final String keywords;

  String get place => [section, ...pages].join(' › ');
}

/// Every row a phone's Settings draws, in page order. The sections draw the
/// TV's pages, so each line here is a row on one of them, under the same
/// conditions. The phone settings test holds the two together.
List<_PhoneSetting> _phoneSettings(AppLocalizations l10n) {
  final prefs = _embxPrefs;
  final onAndroid = PlatformDetection.isAndroid;
  final system = prefs.get(UserPreferences.subtitlesUseSystemStyle);
  final background = SubtitleAppearanceKeys.standard.background(prefs);
  final boxed = background == SubtitleBackgroundStyle.box;
  final outlined = prefs.get(UserPreferences.subtitlesStrokeWidth) > 0;
  final skipsAsk = parseMediaSegmentActions(
    prefs.get(UserPreferences.mediaSegmentActions),
  );
  final nextUp =
      prefs.get(UserPreferences.nextUpBehavior) != NextUpBehavior.disabled;

  const video = 'Video & Decoding';
  const skip = 'Skip Button & Next Up';

  List<_PhoneSetting> rows(
    String section,
    List<(String, String)> titles, {
    List<String> pages = const [],
    Widget Function()? page,
  }) => [
    for (final (title, keywords) in titles)
      _PhoneSetting(
        title,
        section: section,
        pages: pages,
        page: page,
        keywords: keywords,
      ),
  ];

  return [
    ...rows(l10n.general, [
      if ((_ServerProfiles.count.value ?? 0) > 1)
        ('Profile Selection', "who's watching user"),
      (l10n.confirmExit, 'close leave'),
      if (onAndroid) (l10n.remoteMediaNotificationTitle, 'cast tv controls'),
      ('App language', 'translation'),
      (l10n.settingsTwentyFourHourClock, 'time'),
      (l10n.settingsDateFormat, 'day month'),
    ]),
    ...rows(l10n.appearance, [
      ('Change Avatar', 'picture photo profile'),
      ('Home Sections', 'rows order hide libraries menus'),
      (l10n.bottomNavbarTabs, 'menu navigation favorites genres'),
      ('Poster Size', 'small large cards'),
      ('Theme Colors', 'accent gold look'),
      ('Episodes left on posters', 'badge count unwatched'),
      ('On movie and show pages', 'title art logo'),
      ('Blur unwatched episode images', 'spoiler'),
      ('Hide unwatched episode descriptions', 'spoiler'),
      (l10n.detailFullDescriptions, 'overview more'),
    ]),
    ...rows(
      l10n.appearance,
      [('Accent', 'color'), ('Selected', 'color'), ('Glass', 'shine')],
      pages: const ['Theme Colors'],
      page: () => const _PhoneThemeColorsPage(),
    ),
    ...rows(l10n.playback, [
      ('Resolution', 'quality 4k 1080p'),
      ('Maximum Bitrate', 'quality mbps data'),
      ('Lower quality when buffering', 'stutter'),
      ('Connection speed', 'internet test'),
      ('Audio Language', 'sound track'),
      ('Next episode', 'autoplay'),
      ('Skip Intros', 'intro'),
      ('Auto-skip recaps', 'previously on'),
      ('Skip Credits', 'outro'),
      ('Still Watching Prompt', 'are you'),
      (l10n.nightMode, 'quiet volume'),
      ('Skip Back', 'rewind seconds'),
      ('Skip Forward', 'seconds'),
      (l10n.resumeRewind, 'continue'),
      (l10n.unpauseRewind, 'pause'),
      (l10n.playerSwipeGestures, 'brightness volume touch'),
      if (prefs.get(UserPreferences.playerSwipeGestures))
        (l10n.invertGestureIndicators, 'brightness volume'),
      (l10n.playerSwipeSeek, 'touch'),
      (l10n.osdLockButton, 'touch screen'),
      ('Advanced', 'decoding'),
    ]),
    ...rows(
      l10n.playback,
      [
        (video, ''),
        ('Audio', 'passthrough delay'),
        ('Player', 'zoom controls'),
        (skip, ''),
        ('Subtitles', 'captions'),
      ],
      pages: const ['Advanced'],
      page: () => const _EmbxAdvancedPage(),
    ),
    ...rows(
      l10n.playback,
      [
        (l10n.bufferAhead, 'preload'),
        if (PlatformDetection.offersHevcSoftwareDecode)
          (l10n.hevcSoftwareDirectPlay, 'h265'),
      ],
      pages: const ['Advanced', video],
      page: _advancedVideoPage,
    ),
    ...rows(
      l10n.playback,
      [
        if (!PlatformDetection.systemDecidesPassthrough)
          (l10n.settingsAudioPassthroughMode, 'surround dolby dts'),
        (l10n.downmixToStereo, 'two channels'),
        (l10n.settingsMaxAudioChannels, '5.1 7.1 surround'),
        if (onAndroid) ...[
          (l10n.settingsAudioDelayDecoded, 'sync lips'),
          (l10n.settingsAudioDelayPassthrough, 'sync lips'),
        ],
        (l10n.fallbackAudioLanguage, 'sound'),
        (l10n.preferDefaultAudioTrack, 'sound'),
        (l10n.preferAudioDescription, 'blind narrated'),
        (l10n.settingsAudioFallbackCodec, 'convert'),
        (l10n.transcodeAudioCodecs, 'convert'),
        if (AudioCapabilityProbe.isSupported)
          ('Re-detect & apply recommended', 'audio reset'),
      ],
      pages: const ['Advanced', 'Audio'],
      page: _advancedAudioPage,
    ),
    ...rows(
      l10n.playback,
      [
        (l10n.playerZoomMode, 'fit crop stretch'),
        if (letterboxCropSettingVisible()) ...[
          (l10n.cropBlackBars, 'letterbox'),
          (l10n.cropBlackBarsRecropInterval, 'letterbox'),
        ],
        (l10n.showDescriptionOnPause, 'overview'),
        (l10n.settingsHideControlsAfter, 'seconds'),
        (l10n.settingsHdrControlsDimming, 'dark brightness'),
        (l10n.showChapterMarkers, 'scenes'),
        (l10n.trickPlay, 'previews thumbnails seek'),
        if (prefs.get(UserPreferences.trickPlayMode) != TrickplayMode.disabled)
          (l10n.trickplayPauseWhileScrubbing, 'seek'),
        if (onAndroid) ...[
          (l10n.useExternalPlayer, 'vlc mx'),
          (l10n.externalPlayerApp, 'vlc mx'),
        ],
      ],
      pages: const ['Advanced', 'Player'],
      page: _advancedPlayerPage,
    ),
    ...rows(
      l10n.playback,
      [
        if (skipsAsk.values.contains(MediaSegmentAction.askToSkip))
          (l10n.settingsSkipButtonAutoHide, 'intro credits'),
        (l10n.nextUpDisplay, 'next episode card'),
        if (nextUp) ...[
          (l10n.nextUpTimeout, 'countdown'),
          if (skipsAsk[MediaSegmentType.outro] == MediaSegmentAction.askToSkip)
            (l10n.replaceSkipOutroWithNextUpDisplay, 'credits'),
          (l10n.showNextAirDate, 'when'),
        ],
      ],
      pages: const ['Advanced', skip],
      page: _advancedSkipPage,
    ),
    ...rows(
      l10n.playback,
      [
        (l10n.preferSdhSubtitles, 'deaf hearing captions'),
        (l10n.preferTextSubtitles, 'captions'),
        (l10n.preferExternalSubtitles, 'captions'),
        (l10n.rewindSubtitles, 'captions'),
        (l10n.subtitlesUseEmbeddedStyles, 'captions'),
        (l10n.subtitlesUseEmbeddedFontSizes, 'captions'),
        (l10n.pgsDirectPlay, 'captions'),
        (l10n.assSsaDirectPlay, 'captions'),
      ],
      pages: const ['Advanced', 'Subtitles'],
      page: () => const _EmbxAdvancedSubtitlesPage(),
    ),
    ...rows(l10n.subtitles, [
      ('Language', 'captions subtitles'),
      ('Behavior', 'captions subtitles always off'),
      ('Show Forced Subtitles', 'captions foreign'),
      (l10n.fallbackSubtitleLanguage, 'captions'),
      (l10n.subtitleDownloadLanguages, 'captions'),
      (l10n.quickSubtitleToggle, 'captions'),
      if (prefs.get(UserPreferences.quickSubtitleToggle))
        (l10n.quickSubtitleToggleToast, 'captions'),
      ('Use system captions', 'subtitles'),
      if (!system) ...[
        ('Font Size', 'captions text'),
        ('Font Family', 'captions text'),
        ('Font Color', 'captions text'),
        ('Text Opacity', 'captions'),
        ('Background Style', 'captions box shadow'),
        if (boxed) ...[
          ('Background Opacity', 'captions'),
          ('Background Color', 'captions'),
        ],
        if (boxed || background == SubtitleBackgroundStyle.shadow)
          ('Text Outline', 'captions'),
        if (outlined) ('Outline Color', 'captions'),
        ('Position', 'captions bottom'),
        for (final range in SubtitleDynamicRange.values)
          (range.label, 'captions dim'),
        ('Reset subtitle style', 'captions'),
      ],
    ]),
    ...rows(_SettingsSidePanelState._accountTitle, [
      ('Server', 'name'),
      ('Address', 'url'),
      (l10n.alwaysAuthenticate, 'password sign in'),
      (l10n.pinCode, 'lock'),
      (l10n.kidsMode, 'children family'),
      (l10n.parentalControls, 'children family ratings'),
    ]),
    ...rows(_SettingsSidePanelState._aboutTitle, [
      ('EmbX support', 'help discord contact problem'),
      (l10n.version, 'about'),
      if (AppDistribution.supportsInAppUpdates)
        (l10n.settingsCheckForUpdates, 'new version'),
      (l10n.settingsLicenses, 'legal tmdb gpl'),
      (l10n.imageCacheLimit, 'storage space'),
      ('Send error reports', 'crash'),
      if (isEmbxLab) ('Show Lab readout', 'timings'),
    ]),
    ...rows(
      _SettingsSidePanelState._aboutTitle,
      [(l10n.clearImageCache, 'storage space')],
      pages: [l10n.storage],
      page: () => const DownloadSettingsScreen(),
    ),
  ];
}

/// The rows [query] finds, those named like it first.
List<_PhoneSetting> _searchPhoneSettings(AppLocalizations l10n, String query) {
  final q = query.trim().toLowerCase();
  final words = q.split(RegExp(r'\s+'));
  final found = [
    for (final row in _phoneSettings(l10n))
      if (words.every(
        '${row.title} ${row.keywords} ${row.place}'.toLowerCase().contains,
      ))
        row,
  ];
  int rank(_PhoneSetting row) {
    final title = row.title.toLowerCase();
    return title.startsWith(q)
        ? 0
        : title.contains(q)
        ? 1
        : 2;
  }

  return [
    for (var r = 0; r <= 2; r++)
      for (final row in found)
        if (rank(row) == r) row,
  ];
}

/// A page of a phone's Settings and the rows the search says it has.
typedef PhoneSettingsPage = ({String place, Widget page, List<String> rows});

/// Every page the search can open, for the test that draws them.
@visibleForTesting
List<PhoneSettingsPage> phoneSettingsPagesForTesting(AppLocalizations l10n) {
  final sections = {
    for (final section in _SettingsSidePanelState._embxCategories(l10n))
      section.title: section.screen,
  };
  final pages = <String, PhoneSettingsPage>{};
  for (final row in _phoneSettings(l10n)) {
    final build = row.page ?? sections[row.section]!;
    pages
        .putIfAbsent(
          row.place,
          () => (
            place: row.place,
            page: _PhoneSettingsFrame(child: build()),
            rows: [],
          ),
        )
        .rows
        .add(row.title);
  }
  return pages.values.toList();
}

/// What the search answers, as "place: row".
@visibleForTesting
List<String> searchPhoneSettingsForTesting(
  AppLocalizations l10n,
  String query,
) => [
  for (final row in _searchPhoneSettings(l10n, query))
    '${row.place}: ${row.title}',
];
