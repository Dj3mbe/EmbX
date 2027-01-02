import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart';

import '../../../util/pc_words.dart';
import '../../../auth/repositories/user_repository.dart';
import '../../../data/models/aggregated_item.dart';
import '../../../data/services/log_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../../playback/delay_limits.dart';
import '../../../playback/subtitle_cue_loader.dart';
import '../../../playback/subtitle_style.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/platform_detection.dart';
import '../../../util/remote_subtitle_labels.dart';
import '../../../util/subtitle_appearance_schedule.dart';
import '../../../util/subtitle_track_logic.dart';
import '../overlay_sheet.dart';
import '../settings/embx_settings_style.dart';
import '../track_selector_dialog.dart';
import 'delay_footer.dart';
import 'player_notice.dart';
import 'subtitle_appearance_footer.dart';
import 'subtitle_delay_panel.dart';
import 'track_choices.dart';

/// Runs a change to the player, returning false when it was refused.
typedef PlayerMutation = Future<bool> Function(
  String label,
  FutureOr<void> Function() action,
);

/// Opens audio and subtitle track pickers with delay controls, subtitle appearance
/// controls and subtitle downloads. Shared by the full player and mini player.
abstract final class TrackPicker {
  /// The audio delay applied to this playback. Held here rather than by a screen,
  /// so the full player and the mini player show the same values while the
  /// video moves between them.
  static double audioDelay = 0;

  static void resetDelays() {
    // Backends outlive the player, so the next playback would otherwise keep
    // this delay while the picker shows none.
    if (audioDelay != 0 && GetIt.instance.isRegistered<PlaybackManager>()) {
      unawaited(GetIt.instance<PlaybackManager>().backend?.setAudioDelay(0));
    }
    audioDelay = 0;
  }

  static bool canDownloadRemoteSubtitles(AggregatedItem item) {
    final user = GetIt.instance<UserRepository>().currentUser;
    final mediaType = item.rawData['MediaType'] as String?;
    final isAudio =
        item.type == 'Audio' ||
        item.type == 'MusicAlbum' ||
        item.type == 'AudioBook' ||
        mediaType == 'Audio';

    return (user?.canManageSubtitles ?? false) &&
        item.mediaSources.isNotEmpty &&
        item.type != 'Photo' &&
        item.type != 'Book' &&
        !isAudio;
  }

  /// [runMutation] wraps each track change (the full player uses it to keep
  /// one change in flight and hold back navigation meanwhile), and
  /// [onSubtitlesChanged] runs after a subtitle change lands.
  /// [onDialogOpenChanged] reports each dialog opening and closing, for an
  /// opener outside the navigator that the dialog's barrier doesn't cover.
  /// [onDelayOpenChanged] reports a delay bar opening and closing, so the
  /// player can clear its controls off the picture meanwhile.
  static Future<void> show(
    BuildContext context, {
    required PlaybackManager manager,
    required bool audio,
    required MediaServerClient Function(AggregatedItem item) clientFor,
    bool secondary = false,
    bool chooseSubtitleSlot = true,
    bool useRootNavigator = true,
    PlayerMutation? runMutation,
    VoidCallback? onSubtitlesChanged,
    ValueChanged<bool>? onDialogOpenChanged,
    ValueChanged<bool>? onDelayOpenChanged,
    Set<LogicalKeyboardKey> closeKeys = const {},
  }) async {
    final l10n = AppLocalizations.of(context);
    final prefs = GetIt.instance<UserPreferences>();
    final item = manager.queueService.currentItem;
    final canDownloadRemote =
        !audio &&
        !secondary &&
        item is AggregatedItem &&
        canDownloadRemoteSubtitles(item);
    final mutate = runMutation ?? _runDirectly;

    final choices = await TrackChoices.load(
      manager,
      l10n,
      audio: audio,
      secondary: secondary,
      preferredSecondaryLanguage: secondary
          ? prefs.get(UserPreferences.preferredSecondarySubtitleLanguage)
          : '',
    );
    final streams = choices.streams;
    final showSlots =
        !audio &&
        !secondary &&
        chooseSubtitleSlot &&
        manager.backend is SecondarySubtitleBackend &&
        // A secondary track that's already showing keeps the step so it can
        // still be turned off.
        (manager.secondarySubtitleStreamIndex != null ||
            (prefs.get(UserPreferences.secondarySubtitlesEnabled) &&
                streams.any((stream) {
                  final index = stream['Index'];
                  return index is int &&
                      index != manager.subtitleStreamIndex &&
                      manager.canUseAsSecondarySubtitle(index);
                })));
    final showControls = audio || secondary || chooseSubtitleSlot;
    String trackLabel(int? index) {
      if (index == null || index < 0) return l10n.off;
      final trackNumber = streams.indexWhere((entry) => entry['Index'] == index);
      if (trackNumber < 0) return l10n.streamTypeFallback('Subtitle', index + 1);
      final stream = streams[trackNumber];
      for (final key in ['DisplayTitle', 'Title', 'Language']) {
        final title = (stream[key] as String?)?.trim();
        if (title != null && title.isNotEmpty) return title;
      }
      return l10n.streamTypeFallback('Subtitle', trackNumber + 1);
    }

    final options = <TrackOption>[
      if (showSlots) ...[
        TrackOption(
          label: l10n.primarySubtitleSlot,
          subtitle: trackLabel(manager.subtitleStreamIndex),
        ),
        TrackOption(
          label: l10n.secondarySubtitleSlot,
          subtitle: trackLabel(manager.secondarySubtitleStreamIndex),
        ),
      ] else ...[
        ...choices.options,
        if (canDownloadRemote)
          TrackOption(
            label: l10n.downloadSubtitlesLabel,
            subtitle: l10n.searchOpenSubtitlesPlugin,
          ),
      ],
    ];
    if (!context.mounted) return;

    final backend = manager.backend;
    final SecondarySubtitleBackend? secondaryControls =
        backend is SecondarySubtitleBackend
        ? backend as SecondarySubtitleBackend
        : null;
    final SecondarySubtitleAppearanceBackend? secondaryAppearance =
        backend is SecondarySubtitleAppearanceBackend
        ? backend as SecondarySubtitleAppearanceBackend
        : null;
    final supportsSecondarySize =
        secondaryAppearance?.supportsSecondarySubtitleSize ??
        secondaryControls?.supportsSecondarySubtitleStyle ==
            true;
    final supportsSecondaryColor =
        secondaryAppearance?.supportsSecondarySubtitleColor ??
        secondaryControls?.supportsSecondarySubtitleStyle ==
            true;
    final delayLimits = !showControls
        ? null
        : secondary
        ? secondaryControls?.supportsSecondarySubtitleDelay == true
              ? (
                  -PlaybackManager.secondarySubtitleMaxDelaySeconds,
                  PlaybackManager.secondarySubtitleMaxDelaySeconds,
                )
              : null
        : delayLimitsFor(backend, audio: audio);
    // The audio delay is shown as a total: the saved default for the current
    // output plus what was dialed in for this playback. Rounded to whole
    // milliseconds so the sum doesn't pick up floating point noise.
    final audioBase = audio && backend is SavedAudioDelay
        ? (backend as SavedAudioDelay).audioDelayBaseSeconds
        : 0.0;
    final delay = secondary
        ? manager.secondarySubtitleDelaySeconds
        : audio
        ? _ms(audioDelay + audioBase)
        : backend?.subtitleDelaySeconds ?? 0;
    final delayLabel = audio ? l10n.audioDelay : l10n.subtitleDelay;
    String delayText(double seconds) => formatDelay(l10n, seconds);
    if (delayLimits != null) {
      options.add(
        TrackOption(
          label: delayLabel,
          subtitle: delayText(delay),
          icon: Icons.av_timer,
        ),
      );
    }
    Widget? footer;
    if (!audio &&
        showControls &&
        (secondary || streams.any(isTextSubtitleStream)) &&
        (!secondary ||
            supportsSecondarySize ||
            supportsSecondaryColor ||
            secondaryControls?.supportsSecondarySubtitlePosition == true)) {
      final style = SubtitleStyle.forResolution(
        prefs,
        manager.currentResolution,
      );
      Future<void> saveSecondaryAppearance<T>(Preference<T> key, T value) async {
        await prefs.set(key, value);
        await syncSecondarySubtitleStyle(manager, prefs);
      }

      footer = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (delayLimits == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                height: 1,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          SubtitleAppearanceFooter(
            showStyle: !secondary || supportsSecondarySize,
            showPosition:
                !secondary ||
                secondaryControls!.supportsSecondarySubtitlePosition,
            showColor: secondary && supportsSecondaryColor,
            secondary: secondary,
            minOffset: secondary ? secondarySubtitleMinOffset : 0.0,
            maxOffset: secondary
                ? secondarySubtitleMaxOffset
                : primarySubtitleMaxOffset,
            offsetStep: 0.02,
            initialFontSize: secondary
                ? prefs.get(UserPreferences.secondarySubtitleSizeAdjustment)
                : style.fontSize,
            initialOffset: secondary
                ? prefs.get(UserPreferences.secondarySubtitleOffsetPosition)
                : storedPrimarySubtitleOffset(prefs, manager.currentResolution),
            initialTextColor: switch (prefs.get(
              UserPreferences.secondarySubtitleTextColor,
            )) {
              -1 => null,
              final color => color,
            },
            defaultTextColor: style.textColor,
            onFontSizeChanged: (fontSize) => unawaited(
              secondary
                  ? saveSecondaryAppearance(
                      UserPreferences.secondarySubtitleSizeAdjustment,
                      fontSize,
                    )
                  : setPrimarySubtitleSize(manager, prefs, fontSize),
            ),
            onOffsetChanged: (offset) => unawaited(
              secondary
                  ? saveSecondaryAppearance(
                      UserPreferences.secondarySubtitleOffsetPosition,
                      offset,
                    )
                  : setPrimarySubtitleAppearance(
                      manager,
                      prefs,
                      verticalOffset: offset,
                    ),
            ),
            onTextColorChanged: (textColor) => unawaited(
              saveSecondaryAppearance(
                UserPreferences.secondarySubtitleTextColor,
                textColor ?? -1,
              ),
            ),
          ),
        ],
      );
    }
    final result = await _whileOpen(
      onDialogOpenChanged,
      () => TrackSelectorDialog.show(
        context,
        title: showSlots
            ? l10n.subtitles
            : audio
            ? l10n.audioTrack
            : secondary
            ? l10n.secondarySubtitleTrack
            : l10n.subtitleTrack,
        options: options,
        selectedIndex: showSlots ? null : choices.selectedIndex,
        dividerBefore: delayLimits == null ? null : options.length - 1,
        useRootNavigator: useRootNavigator,
        footer: footer,
        closeKeys: closeKeys,
      ),
    );
    if (result == null || !context.mounted) return;
    if (delayLimits != null && result == options.length - 1) {
      final showDelay = await _prepareDelayBar(
        context,
        manager: manager,
        audio: audio,
        secondary: secondary,
        delay: delay,
        audioBase: audioBase,
        limits: delayLimits,
        label: secondary ? l10n.secondaryDelayAdjustment : delayLabel,
        formatDelay: delayText,
        clientFor: clientFor,
        useRootNavigator: useRootNavigator,
        onDialogOpenChanged: onDialogOpenChanged,
        onDelayOpenChanged: onDelayOpenChanged,
      );
      if (showDelay != null && context.mounted) await showDelay();
      return;
    }
    if (showSlots) {
      await show(
        context,
        manager: manager,
        audio: false,
        secondary: result == 1,
        chooseSubtitleSlot: false,
        clientFor: clientFor,
        useRootNavigator: useRootNavigator,
        runMutation: runMutation,
        onSubtitlesChanged: onSubtitlesChanged,
        onDialogOpenChanged: onDialogOpenChanged,
        onDelayOpenChanged: onDelayOpenChanged,
      );
      return;
    }
    final streamIndex = choices.streamIndexFor(result);
    if (secondary) {
      if (streamIndex == null) return;
      final target = streamIndex == -1 ? null : streamIndex;
      try {
        await mutate(
          target == null
              ? 'secondary_subtitles_off'
              : 'secondary_subtitle_$target',
          () => manager.changeSecondarySubtitleTrack(target),
        );
      } catch (error) {
        GetIt.instance<LogService>().playback(
          'Could not change the secondary subtitle track',
          level: LogLevel.warning,
          error: error,
        );
      }
      return;
    }
    if (!audio) {
      if (streamIndex == -1) {
        await mutate('subtitles_off', manager.disableSubtitles);
        onSubtitlesChanged?.call();
        return;
      }
      if (canDownloadRemote && result - 1 == streams.length) {
        await _downloadRemoteSubtitles(
          context,
          manager: manager,
          item: item,
          client: clientFor(item),
          subtitleStreams: streams,
          audioStreams: choices.allStreams
              .where((s) => s['Type'] == 'Audio')
              .toList(),
          mutate: mutate,
          onSubtitlesChanged: onSubtitlesChanged,
          onDialogOpenChanged: onDialogOpenChanged,
        );
        return;
      }
      if (streamIndex != null) {
        await mutate(
          'subtitle_$streamIndex',
          () => manager.changeSubtitleTrack(streamIndex),
        );
        onSubtitlesChanged?.call();
      }
    } else if (streamIndex != null) {
      await mutate(
        'audio_$streamIndex',
        () => manager.changeAudioTrack(streamIndex),
      );
    }
  }

  static double _ms(double seconds) => (seconds * 1000).roundToDouble() / 1000;

  static double _audioDelayBase(PlayerBackend? backend) =>
      backend is SavedAudioDelay
      ? (backend as SavedAudioDelay).audioDelayBaseSeconds
      : 0.0;

  /// The audio or subtitle delay as the picker shows it, or null where this
  /// player can't offset that track.
  static double? currentDelay(PlaybackManager manager, {required bool audio}) {
    final backend = manager.backend;
    if (delayLimitsFor(backend, audio: audio) == null) return null;
    return audio
        ? _ms(audioDelay + _audioDelayBase(backend))
        : backend?.subtitleDelaySeconds ?? 0;
  }

  static String formatDelay(AppLocalizations l10n, double seconds) =>
      seconds == 0
      ? l10n.none
      : '${seconds >= 0 ? '+' : ''}${(seconds * 1000).round()} ms';

  /// Gets the audio or subtitle delay panel ready, the subtitle lines
  /// included, without showing it. A menu can stay up until this returns and
  /// then hand straight over to the panel, so nothing flashes in between.
  /// Null when the player has no delay to set. The returned function's
  /// restoreFocusTo is where focus goes when the panel closes, for a caller
  /// whose own focus is about to go away.
  static Future<DelayPanelShow?> prepareDelay(
    BuildContext context, {
    required PlaybackManager manager,
    required bool audio,
    required MediaServerClient Function(AggregatedItem item) clientFor,
    bool useRootNavigator = true,
    ValueChanged<bool>? onDialogOpenChanged,
    ValueChanged<bool>? onDelayOpenChanged,
  }) async {
    final limits = delayLimitsFor(manager.backend, audio: audio);
    final delay = currentDelay(manager, audio: audio);
    if (limits == null || delay == null) return null;
    final l10n = AppLocalizations.of(context);
    return _prepareDelayBar(
      context,
      manager: manager,
      audio: audio,
      secondary: false,
      delay: delay,
      audioBase: audio ? _audioDelayBase(manager.backend) : 0.0,
      limits: limits,
      label: audio ? l10n.audioDelay : l10n.subtitleDelay,
      formatDelay: (seconds) => formatDelay(l10n, seconds),
      clientFor: clientFor,
      useRootNavigator: useRootNavigator,
      onDialogOpenChanged: onDialogOpenChanged,
      onDelayOpenChanged: onDelayOpenChanged,
    );
  }

  /// Searches the server's subtitle providers for the playing item and loads
  /// the one picked, as the picker's download row does.
  static Future<void> openRemoteSubtitleSearch(
    BuildContext context, {
    required PlaybackManager manager,
    required MediaServerClient Function(AggregatedItem item) clientFor,
    PlayerMutation? runMutation,
    VoidCallback? onSubtitlesChanged,
    ValueChanged<bool>? onDialogOpenChanged,
  }) async {
    final item = manager.queueService.currentItem;
    if (item is! AggregatedItem || !canDownloadRemoteSubtitles(item)) return;
    final streams =
        manager.currentResolution?.mediaStreams ??
        const <Map<String, dynamic>>[];
    await _downloadRemoteSubtitles(
      context,
      manager: manager,
      item: item,
      client: clientFor(item),
      subtitleStreams: streams.where((s) => s['Type'] == 'Subtitle').toList(),
      audioStreams: streams.where((s) => s['Type'] == 'Audio').toList(),
      mutate: runMutation ?? _runDirectly,
      onSubtitlesChanged: onSubtitlesChanged,
      onDialogOpenChanged: onDialogOpenChanged,
    );
  }

  /// How long the subtitle delay waits for the track's lines before opening.
  /// The panel is sized once, with or without the timeline, so lines that
  /// come later are kept for the next open instead of growing it.
  static const _cueWait = Duration(milliseconds: 400);

  static Future<DelayPanelShow?> _prepareDelayBar(
    BuildContext context, {
    required PlaybackManager manager,
    required bool audio,
    required bool secondary,
    required double delay,
    required double audioBase,
    required (double?, double?) limits,
    required String label,
    required String Function(double seconds) formatDelay,
    required MediaServerClient Function(AggregatedItem item) clientFor,
    required bool useRootNavigator,
    ValueChanged<bool>? onDialogOpenChanged,
    ValueChanged<bool>? onDelayOpenChanged,
  }) async {
    double? shifted(double? limit) =>
        limit == null ? null : _ms(limit + audioBase);
    void onDelayChanged(double d) => secondary
        ? unawaited(manager.setSecondarySubtitleDelay(d))
        : _applyDelay(manager, audio: audio, delay: _ms(d - audioBase));
    final item = manager.queueService.currentItem;
    final cues = audio
        ? null
        : SubtitleCueLoader.load(
            manager,
            secondary
                ? manager.secondarySubtitleStreamIndex
                : manager.subtitleStreamIndex,
            client: item is AggregatedItem ? clientFor(item) : null,
            itemId: item is AggregatedItem ? item.id : null,
          );
    final lines = cues == null
        ? null
        : await cues.timeout(_cueWait, onTimeout: () => null);
    if (!context.mounted) return null;
    return ({FocusNode? restoreFocusTo}) => _whileOpen(
      (open) {
        onDialogOpenChanged?.call(open);
        onDelayOpenChanged?.call(open);
      },
      () => _showDelayBar(
        context,
        useRootNavigator: useRootNavigator,
        restoreFocusTo: restoreFocusTo,
        bar: audio
            ? DelayFooter(
                initialDelay: delay,
                label: label,
                minDelay: shifted(limits.$1),
                maxDelay: shifted(limits.$2),
                onDelayChanged: onDelayChanged,
                formatDelay: formatDelay,
                resetDelay: audioBase,
              )
            : SubtitleDelayPanel(
                initialDelay: delay,
                label: label,
                minDelay: limits.$1,
                maxDelay: limits.$2,
                onDelayChanged: onDelayChanged,
                formatDelay: formatDelay,
                state: manager.state,
                lines: lines,
              ),
      ),
    );
  }

  static Future<bool> _runDirectly(
    String label,
    FutureOr<void> Function() action,
  ) async {
    await action();
    return true;
  }

  static Future<T?> _whileOpen<T>(
    ValueChanged<bool>? onOpenChanged,
    Future<T?> Function() open,
  ) async {
    onOpenChanged?.call(true);
    try {
      return await open();
    } finally {
      onOpenChanged?.call(false);
    }
  }

  /// The delay on its own, in a slim bar at the top with nothing dimming the
  /// picture, so the effect of each step can be seen while it's made and the
  /// subtitles it moves stay clear.
  static Future<void> _showDelayBar(
    BuildContext context, {
    required Widget bar,
    required bool useRootNavigator,
    FocusNode? restoreFocusTo,
  }) => showFocusRestoringDialog<void>(
    context: context,
    useRootNavigator: useRootNavigator,
    restoreFocusTo: restoreFocusTo,
    barrierColor: Colors.transparent,
    builder: (_) => Dialog(
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      backgroundColor: Colors.transparent,
      child: playerTopPanel(child: bar),
    ),
  );

  /// The top panel of the delays: on TV the frame the Dolby Vision
  /// card shares, elsewhere the theme's player panel at the same width.
  static Widget playerTopPanel({required Widget child}) {
    if (PlatformDetection.isTV) return EmbxPanel.playerFrame(child: child);
    return playerDialogPanel(
      constraints: const BoxConstraints.tightFor(width: EmbxPanel.playerWidth),
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: child,
      ),
    );
  }

  static void _applyDelay(
    PlaybackManager manager, {
    required bool audio,
    required double delay,
  }) {
    if (audio) {
      audioDelay = delay;
      manager.backend?.setAudioDelay(delay);
    } else {
      manager.backend?.setSubtitleDelay(delay);
    }
  }

  static Future<void> _downloadRemoteSubtitles(
    BuildContext context, {
    required PlaybackManager manager,
    required AggregatedItem item,
    required MediaServerClient client,
    required List<Map<String, dynamic>> subtitleStreams,
    required List<Map<String, dynamic>> audioStreams,
    required PlayerMutation mutate,
    VoidCallback? onSubtitlesChanged,
    ValueChanged<bool>? onDialogOpenChanged,
  }) async {
    final l10n = AppLocalizations.of(context);
    final languages = remoteSubtitleLanguages(subtitleStreams, audioStreams);

    // Every step shows in the player's one notice pill, each replacing the
    // last: searching, downloading, then the track that was selected.
    List<Map<String, dynamic>> results;
    try {
      PlayerNotice.busy(l10n.searchingSubtitles);
      results = await searchRemoteSubtitlesIn(
        client.itemsApi,
        item.id,
        languages,
        mediaSourceId: manager.currentResolution?.mediaSourceId,
      );
    } catch (error) {
      PlayerNotice.done(
        remoteSubtitleErrorMessage(error, l10n, action: l10n.search),
      );
      return;
    }

    if (!context.mounted) {
      PlayerNotice.clear();
      return;
    }
    if (results.isEmpty) {
      PlayerNotice.done(l10n.noRemoteSubtitlesFound(languages.join(', ')));
      return;
    }
    PlayerNotice.clear();

    final result = await _whileOpen(
      onDialogOpenChanged,
      () => TrackSelectorDialog.show(
        context,
        title: l10n.downloadSubtitles,
        options: results.map((subtitle) {
          final label =
              subtitle['Name'] as String? ??
              subtitle['Author'] as String? ??
              l10n.subtitles;
          final subtitleText = remoteSubtitleDetails(subtitle, l10n);
          return TrackOption(
            label: label,
            subtitle: subtitleText.isNotEmpty ? subtitleText : null,
            subtitleMaxLines: 2,
            badges: remoteSubtitleFlags(subtitle, l10n),
          );
        }).toList(),
      ),
    );

    if (!context.mounted || result == null || result >= results.length) {
      return;
    }

    final subtitleId = results[result]['Id']?.toString();
    if (subtitleId == null || subtitleId.isEmpty) {
      PlayerNotice.done(l10n.selectedSubtitleInvalid);
      return;
    }

    final existingIndexes = subtitleStreams
        .map((stream) => stream['Index'] as int?)
        .whereType<int>()
        .toSet();

    try {
      PlayerNotice.busy(l10n.downloadingSubtitle);
      final newIndex = await client.itemsApi.downloadRemoteSubtitle(
        item.id,
        subtitleId,
        mediaSourceId: manager.currentResolution?.mediaSourceId,
      );
      final newStream = await awaitNewSubtitleStream(
        client: client,
        item: item,
        existingIndexes: existingIndexes,
        newIndex: newIndex,
        mediaSourceId: manager.currentResolution?.mediaSourceId,
        keepGoing: () => context.mounted,
      );
      if (!context.mounted) {
        PlayerNotice.clear();
        return;
      }
      final streamIndex = newStream?['Index'] as int?;
      if (newStream == null || streamIndex == null) {
        PlayerNotice.done(phoneWords(l10n.subtitleDownloadedPending));
        return;
      }
      // The pill keeps saying Downloading while the player switches to the
      // new track, and names it once it's on.
      await mutate(
        'downloaded_subtitle_$streamIndex',
        () => manager.changeSubtitleTrack(streamIndex, refreshStreams: true),
      );
      if (context.mounted) onSubtitlesChanged?.call();
      final name =
          newStream['DisplayTitle'] as String? ??
          newStream['Title'] as String? ??
          newStream['Language'] as String? ??
          l10n.unknown;
      PlayerNotice.done('$name selected');
    } catch (error) {
      PlayerNotice.done(
        remoteSubtitleErrorMessage(error, l10n, action: l10n.download),
      );
    }
  }
}

/// Shows a delay panel [TrackPicker.prepareDelay] got ready.
typedef DelayPanelShow = Future<void> Function({FocusNode? restoreFocusTo});
