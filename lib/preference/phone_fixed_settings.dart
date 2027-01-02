import 'package:custom_tv_text_field/custom_tv_text_field.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:jellyfin_preference/jellyfin_preference.dart';

import '../data/models/media_segment.dart';
import '../data/utils/media_segment_actions.dart';
import 'home_rows.dart';
import 'preference_constants.dart';
import 'user_preferences.dart';

/// The settings a phone has no row for. A phone reads each as EmbX draws it,
/// whatever an older version or another device saved, so no one is left with a
/// look they can't change back. What was saved stays where it is, for the TV.
abstract final class PhoneFixedSettings {
  /// Off only in tests of the older looks, which a desktop can still pick and
  /// which are drawn at a phone's size there.
  @visibleForTesting
  static bool enabled = true;

  /// The value a phone uses for [pref], given what was [saved].
  static T resolve<T>(Preference<T> pref, T saved) {
    if (!enabled) return saved;
    final key = pref.key;
    if (_fixed.containsKey(key)) return _fixed[key] as T;
    if (_perLibrary.any(key.startsWith)) return pref.defaultValue;
    if (key == UserPreferences.hiddenDetailSectionsMobile.key) {
      return _titleArtOnly(saved as String) as T;
    }
    if (key == UserPreferences.mediaSegmentActions.key) {
      return _offeredSegments(saved as String) as T;
    }
    return saved;
  }

  /// Every phone's Home draws the same row, with the title being watched on
  /// top.
  static const homeRows = HomeRowsSettings(
    allType: HomeRowKind.classic,
    allDetails: true,
  );

  /// Title art is the one part of a title page a phone can switch off.
  static String _titleArtOnly(String hidden) =>
      hidden.split(',').map((id) => id.trim()).contains('logo') ? 'logo' : '';

  /// Settings has no row for commercials and previews, so neither is skipped.
  static String _offeredSegments(String saved) {
    var actions = saved;
    final parsed = parseMediaSegmentActions(saved);
    for (final type in const [
      MediaSegmentType.commercial,
      MediaSegmentType.preview,
    ]) {
      if ((parsed[type] ?? MediaSegmentAction.nothing) !=
          MediaSegmentAction.nothing) {
        actions = withMediaSegmentAction(
          actions,
          type,
          MediaSegmentAction.nothing,
        );
      }
    }
    return actions;
  }

  /// Settings each library once had of its own, which end in its id.
  static const _perLibrary = [
    'library_image_type_',
    'library_scroll_dir_',
    'library_folder_view_',
  ];

  static final Map<String, Object?> _fixed = {
    for (final pref in _atDefault) pref.key: pref.defaultValue,

    // Their defaults follow the kind of device, so a phone's are spelled out.
    UserPreferences.visualTheme.key: VisualThemeId.moonfin,
    UserPreferences.navbarPosition.key: NavbarPosition.bottom,
    UserPreferences.detailScreenStyle.key: DetailScreenStyle.modern,
    UserPreferences.topNavbarStyle.key: TopNavbarStyle.classic,
    UserPreferences.homeRowsStyle.key: HomeRowsStyle.v1,
    UserPreferences.homeRowInfoOverlay.key: true,
    UserPreferences.keyboardStyle.key: KeyboardStyle.native,
    UserPreferences.phoneTvColors.key: true,
  };

  static final List<Preference<Object?>> _atDefault = [
    // The look of the whole app.
    UserPreferences.customThemeId,
    UserPreferences.themeScreenLayouts,
    UserPreferences.focusColor,
    UserPreferences.oledMode,
    UserPreferences.interfaceStyle,
    UserPreferences.glassQuality,
    UserPreferences.desktopUiScale,
    UserPreferences.pageTransitionSpeed,
    UserPreferences.navigationAnimationSpeed,
    UserPreferences.modernCardTransitionSpeed,
    UserPreferences.cardFocusExpansion,
    UserPreferences.gamepadNavigationEnabled,
    UserPreferences.clockBehavior,
    UserPreferences.diagnosticLoggingEnabled,

    // The menus.
    UserPreferences.navbarOpacity,
    UserPreferences.navbarColor,
    UserPreferences.navbarAlwaysExpanded,
    UserPreferences.bottomNavbarStyle,
    UserPreferences.sidebarStyle,
    UserPreferences.showShuffleButton,
    UserPreferences.shuffleContentType,
    UserPreferences.showGenresButton,
    UserPreferences.showFavoritesButton,
    UserPreferences.showLiveTvButton,
    UserPreferences.showDownloadsButton,
    UserPreferences.showLibrariesInToolbar,
    UserPreferences.showLibrariesIndividually,
    UserPreferences.showServerMessagesButton,
    UserPreferences.showCalendarButton,

    // Home.
    UserPreferences.homeRows,
    UserPreferences.fullScreenRows,
    UserPreferences.modernHomeRowsPadding,
    UserPreferences.classicHomeRowsPadding,
    UserPreferences.modernCardsOnMyMediaRow,
    UserPreferences.homeRowsUniversalOverride,
    UserPreferences.homeRowsUniversalImageType,
    UserPreferences.homeBackdropEnabled,
    UserPreferences.homeBackdropStyle,
    UserPreferences.hideHomeMediaDescription,
    UserPreferences.hideHomeWatchProgress,
    UserPreferences.seriesThumbnailsEnabled,
    UserPreferences.continueWatchingDefaultAction,
    UserPreferences.nextUpMaxDays,
    UserPreferences.calendarRowSeeAll,
    UserPreferences.recentlyReleasedSeriesType,
    UserPreferences.sinceYouWatchedSource,
    UserPreferences.sinceYouWatchedSourceType,
    UserPreferences.sinceYouWatchedSourceItem,
    UserPreferences.sinceYouWatchedNumRows,
    UserPreferences.sinceYouWatchedIncludeWatched,
    UserPreferences.rewatchSortBy,
    UserPreferences.rewatchIncludeMovies,
    UserPreferences.rewatchIncludeShows,
    UserPreferences.rewatchIncludeCollections,
    UserPreferences.favoritesRowSortBy,
    UserPreferences.favoritesRowSortOrder,
    UserPreferences.collectionsRowSortBy,
    UserPreferences.collectionsRowSortOrder,
    UserPreferences.collectionsRowShowEpisodes,
    UserPreferences.genresRowSortBy,
    UserPreferences.genresRowSortOrder,
    UserPreferences.genresRowItemFilter,
    UserPreferences.playlistsRowSortBy,
    UserPreferences.playlistsRowSortOrder,
    UserPreferences.playlistsRowShowEpisodes,
    UserPreferences.studiosRowSortBy,
    UserPreferences.studiosRowSortOrder,
    UserPreferences.studiosRowSelectedIds,
    UserPreferences.imdbRowsSortBy,
    UserPreferences.imdbRowsSortOrder,
    UserPreferences.tmdbRowsSortBy,
    UserPreferences.tmdbRowsSortOrder,

    // The old bar of titles over Home, its trailers and its seasons.
    UserPreferences.mediaBarMode,
    UserPreferences.mediaBarTrailerPreview,
    UserPreferences.mediaBarTrailerAudio,
    UserPreferences.mediaBarTrailerCaptions,
    UserPreferences.mediaBarRowPeek,
    UserPreferences.episodePreviewEnabled,
    UserPreferences.mediaPreviewMode,
    UserPreferences.previewAudioEnabled,
    UserPreferences.previewVolume,
    UserPreferences.trailerVolume,
    UserPreferences.themeMusicEnabled,
    UserPreferences.themeMusicOnHomeRows,
    UserPreferences.themeMusicVolume,
    UserPreferences.seasonalSurprise,
    UserPreferences.seasonalDensity,
    UserPreferences.seasonalFollower,
    UserPreferences.seasonalRowEnabled,
    UserPreferences.seasonalRowCountry,
    UserPreferences.seasonalRowHiddenHolidays,
    UserPreferences.seasonalRowAllYear,

    // Posters.
    UserPreferences.watchedIndicatorBehavior,
    UserPreferences.showPosterLabels,
    UserPreferences.mediaTypeBadgeBehavior,
    UserPreferences.enableAdditionalRatings,
    UserPreferences.enableEpisodeRatings,
    UserPreferences.enabledRatings,
    UserPreferences.showRatingLabels,
    UserPreferences.showRatingBadges,
    UserPreferences.personalRatingStyle,
    UserPreferences.personalRatingIntervals,
    UserPreferences.homeRowsEnableAdditionalRatings,
    UserPreferences.homeRowsEnableEpisodeRatings,
    UserPreferences.homeRowsEnabledRatings,
    UserPreferences.homeRowsShowRatingLabels,
    UserPreferences.homeRowsShowRatingBadges,
    UserPreferences.mediaBarEnableAdditionalRatings,

    // Libraries.
    UserPreferences.libraryStyle,
    UserPreferences.playlistsGroupByType,
    UserPreferences.showMediaDetailsOnLibraryPage,
    UserPreferences.libraryCardTitles,
    UserPreferences.useDetailedSubHeadings,
    UserPreferences.hideBackdropsInLibraries,
    UserPreferences.hideLibraryWatchProgress,
    UserPreferences.showAlphabeticalFilters,
    UserPreferences.libraryOriginalTitleMode,
    UserPreferences.browsingBackgroundBlurAmount,
    UserPreferences.groupItemsIntoCollections,
    UserPreferences.enableMultiServerLibraries,
    UserPreferences.mergeLibrariesByType,
    UserPreferences.mergeRecentRowsByType,
    UserPreferences.hideWatchedInRecentRows,

    // Title pages.
    UserPreferences.detailOriginalTitleMode,
    UserPreferences.detailExpandedTabs,
    UserPreferences.detailShowTechnicalDetails,
    UserPreferences.detailShowFullDate,
    UserPreferences.detailTrailersExternal,
    UserPreferences.detailUseSeriesThumbnails,
    UserPreferences.minimalistEpisodeDetails,
    UserPreferences.hideDetailsMediaDescription,
    UserPreferences.hideDetailsMediaDescriptionMovie,
    UserPreferences.hideDetailsMediaDescriptionShow,
    UserPreferences.hideDetailsMediaDescriptionSeason,
    UserPreferences.hideDetailsMediaDescriptionEpisode,
    UserPreferences.hideDetailsMediaDescriptionBoxSet,
    UserPreferences.detailsBackdropEnabled,
    UserPreferences.detailsBackdropSize,
    UserPreferences.detailsBackdropShuffle,
    UserPreferences.detailsBackdropIntervalMs,
    UserPreferences.detailsBackgroundBlurAmount,
    UserPreferences.detailButtonOrderMobile,
    UserPreferences.hiddenDetailButtonsMobile,
    UserPreferences.detailButtonsMaxVisible,
    UserPreferences.detailMetadataOrderMobile,
    UserPreferences.hiddenDetailMetadataMobile,
    UserPreferences.recommendationSystemSource,

    // The calendar.
    UserPreferences.calendarStyle,
    UserPreferences.calendarWeekStart,
    UserPreferences.calendarScope,
    UserPreferences.calendarShowEpisodes,
    UserPreferences.calendarShowMovies,
    UserPreferences.calendarLibraryIds,
    UserPreferences.calendarIncludeUnmonitored,
    UserPreferences.calendarShowSpecials,
    UserPreferences.calendarShowBadges,
    UserPreferences.calendarColorBy,
    UserPreferences.calendarImageType,
    UserPreferences.calendarSpoilerSafe,
    UserPreferences.calendarSelectAction,
    UserPreferences.calendarReminders,

    // The player.
    UserPreferences.osdButtonOrderMobile,
    UserPreferences.hiddenOsdButtonsMobile,
    UserPreferences.playbackTimeAboveLeft,
    UserPreferences.playbackTimeAboveCenter,
    UserPreferences.playbackTimeAboveRight,
    UserPreferences.playbackTimeBelowLeft,
    UserPreferences.playbackTimeBelowCenter,
    UserPreferences.playbackTimeBelowRight,
    UserPreferences.loadingAnimationImage,
    UserPreferences.loadingAnimationSize,
    UserPreferences.loadingAnimationPosition,
    UserPreferences.loadingAnimationSpeed,
    UserPreferences.showLoadingAnimationText,
    UserPreferences.trickPlayPreviewScalePercent,
    UserPreferences.trickPlayVerticalPositionPercent,
    UserPreferences.trickPlayFollowScrubPosition,
    UserPreferences.mediaSegmentCountdown,
    UserPreferences.cinemaModeEnabled,
    UserPreferences.cinemaModeEpisodesEnabled,
    UserPreferences.cinemaModeSkipEnabled,
    UserPreferences.hardwareDecoding,
    UserPreferences.videoStartDelay,
    UserPreferences.media3SkipSilence,
    UserPreferences.media3AllowExternalAudioEffects,
    UserPreferences.playbackEnginePreference,
    UserPreferences.customMpvConfEnabled,
    UserPreferences.externalPlayerLiveTvOnly,
    UserPreferences.preferExoPlayerFfmpeg,
    UserPreferences.av1SoftwareUhdDirectPlay,
    UserPreferences.upscaleLowResolutionVideo,
    UserPreferences.upscaleFullHdVideo,
    UserPreferences.upscaleAnimationLineArt,
    UserPreferences.binauralHeadphones,
    UserPreferences.loudnessTargetLufs,
    UserPreferences.playerTransportPosition,
    UserPreferences.secondarySubtitlesEnabled,
    UserPreferences.subtitlesShadowIntensity,
    UserPreferences.subtitlesShadowOffset,
    UserPreferences.subtitlesShadowBlur,
    UserPreferences.subtitlesHdrSeparate,
  ];
}
