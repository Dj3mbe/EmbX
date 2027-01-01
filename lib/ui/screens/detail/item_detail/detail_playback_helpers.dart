part of '../item_detail_screen.dart';

/// One picker from [DetailActionButtonsState.trackChoices]: which it is, and
/// the track or version it's set to.
@immutable
class DetailTrackChoice {
  final DetailButton kind;
  final String current;

  const DetailTrackChoice(this.kind, this.current);
}

Map<String, dynamic>? selectedMediaSourceForItem(
  AggregatedItem item,
  String? selectedMediaSourceId,
) {
  if (item.mediaSources.isEmpty) {
    return null;
  }
  if (selectedMediaSourceId == null || selectedMediaSourceId.isEmpty) {
    return item.mediaSources.first;
  }
  for (final source in item.mediaSources) {
    final id = source['Id']?.toString();
    if (id == selectedMediaSourceId) {
      return source;
    }
  }
  return item.mediaSources.first;
}

/// The file the page describes for [item]. On a PC that can be another
/// library's copy, which [item] doesn't list.
Map<String, dynamic>? shownMediaSourceForItem(
  ItemDetailViewModel viewModel,
  AggregatedItem item,
  String? selectedMediaSourceId,
) =>
    (PlatformDetection.isPc
        ? viewModel.crossSource(selectedMediaSourceId)
        : null) ??
    selectedMediaSourceForItem(item, selectedMediaSourceId);

List<Map<String, dynamic>> mediaStreamsForItem(
  AggregatedItem item,
  Map<String, dynamic>? mediaSource,
) {
  final rawStreams = mediaSource?['MediaStreams'];
  if (rawStreams is List) {
    final parsed = rawStreams
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList(growable: false);
    if (parsed.isNotEmpty) {
      return parsed;
    }
  }
  return item.mediaStreams;
}

bool _allowDolbyVisionProfile7ElDirectPlay(UserPreferences prefs) {
  return KnownDefects.shouldAllowDolbyVisionProfile7ElDirectPlay(
    behavior: prefs.get(UserPreferences.dolbyVisionProfile7DirectPlayBehavior),
    hasHardwareDolbyVisionDecoder: PlatformDetection.supportsHevcDolbyVision,
    hasDoviCompat: PlatformDetection.isAndroid,
  );
}

bool _shouldPromptDolbyVisionDirectPlayStartupFailure(
  PlaybackStartupFailureContext failure,
  UserPreferences prefs,
) {
  if (failure.resolution.playMethod == StreamPlayMethod.transcode) {
    return false;
  }
  if (!_allowDolbyVisionProfile7ElDirectPlay(prefs)) {
    return false;
  }
  return failure.resolution.mediaStreams.any(
    HdrStreamCapability.isDolbyVisionVideoStream,
  );
}

Future<PlaybackStartupRecoveryDecision>
_showDolbyVisionDirectPlayStartupFailureDecisionDialog(
  BuildContext context,
) async {
  final l10n = AppLocalizations.of(context);
  final retryWithTranscode = await showFocusRestoringDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog.adaptive(
        title: Text(l10n.dolbyVisionDirectPlayFailedTitle),
        content: Text(l10n.dolbyVisionDirectPlayFailedMessage),
        actions: [
          FocusableButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FocusableButton(
            autofocus: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.retryWithTranscode),
          ),
        ],
      );
    },
  );

  if (retryWithTranscode == true) {
    return PlaybackStartupRecoveryDecision.retryWithTranscode;
  }
  return PlaybackStartupRecoveryDecision.abortPlayback;
}

Future<bool> _runWithDolbyVisionStartupFallbackPrompt(
  BuildContext context,
  PlaybackManager manager,
  Future<void> Function() playAction,
) async {
  final prefs = GetIt.instance<UserPreferences>();

  manager.setStartupRecoveryDecider((failure) async {
    if (!_shouldPromptDolbyVisionDirectPlayStartupFailure(failure, prefs)) {
      return PlaybackStartupRecoveryDecision.retryWithTranscode;
    }
    if (!context.mounted) {
      return PlaybackStartupRecoveryDecision.retryWithTranscode;
    }
    return _showDolbyVisionDirectPlayStartupFailureDecisionDialog(context);
  });

  try {
    await playAction();
    return true;
  } on PlaybackStartupRecoveryAbortedException {
    return false;
  } finally {
    manager.setStartupRecoveryDecider(null);
  }
}

({bool needsFallback, bool hasUnsupportedProfile}) _analyzeDolbyVisionQueue(
  List<AggregatedItem> queue, {
  String? mediaSourceId,
  bool allowDolbyVisionProfile7ElDirectPlay = false,
}) {
  var needsFallback = false;
  var hasUnsupportedProfile = false;

  for (final item in queue) {
    final selectedSource = selectedMediaSourceForItem(item, mediaSourceId);
    final streams = mediaStreamsForItem(item, selectedSource);
    for (final stream in streams) {
      if (!needsFallback &&
          HdrStreamCapability.needsDolbyVisionFallback(stream)) {
        needsFallback = true;
      }
      if (!hasUnsupportedProfile &&
          HdrStreamCapability.streamNeedsDolbyVisionProfileTranscode(
            stream,
            allowDolbyVisionProfile7ElDirectPlay:
                allowDolbyVisionProfile7ElDirectPlay,
          )) {
        hasUnsupportedProfile = true;
      }
      if (needsFallback && hasUnsupportedProfile) {
        return (needsFallback: true, hasUnsupportedProfile: true);
      }
    }
  }

  return (
    needsFallback: needsFallback,
    hasUnsupportedProfile: hasUnsupportedProfile,
  );
}

/// Only a version the viewer picked is pinned, so the server can still fall
/// back from a default this device can't play.
bool _isPickedVersion(ItemDetailViewModel viewModel, String? mediaSourceId) =>
    mediaSourceId != null && mediaSourceId == viewModel.pickedMediaSourceId;

/// Plays [item] from a chapter's [startPosition] with the same Dolby Vision
/// checks and version pinning as Play.
Future<void> playDetailFromChapter(
  BuildContext context,
  ItemDetailViewModel viewModel,
  AggregatedItem item,
  Duration startPosition,
  String? mediaSourceId,
) async {
  final manager = GetIt.instance<PlaybackManager>();
  await launchPlayerWhilePreparing(
    context,
    manager: manager,
    destination: Destinations.videoPlayer,
    startPlayback: (launchSession) async {
      await playFittingVersion(
        viewModel,
        item,
        mediaSourceId: mediaSourceId,
        startPosition: startPosition,
      );
      if (!context.mounted) return false;
      final forceTranscode = await shouldForceTranscodeForDolbyVisionQueue(
        context,
        [item],
        mediaSourceId: mediaSourceId,
        startPosition: startPosition,
      );
      if (!context.mounted) return false;
      return _runWithDolbyVisionStartupFallbackPrompt(
        context,
        manager,
        () => runPlaybackStart(
          launchSession,
          () => manager.playItems(
            [item],
            startPosition: startPosition,
            mediaSourceId: mediaSourceId,
            pinMediaSource: _isPickedVersion(viewModel, mediaSourceId),
            enableDirectPlay: !forceTranscode,
            enableDirectStream: !forceTranscode,
          ),
        ),
      );
    },
  );
}

/// A started video resumes unless [fromStart] is set.
Future<void> playDetailTracks(
  BuildContext context,
  List<AggregatedItem> items,
  int index, {
  bool fromStart = false,
}) async {
  if (items.isEmpty) return;
  final start = index.clamp(0, items.length - 1);
  final manager = GetIt.instance<PlaybackManager>();
  await launchPlayerWhilePreparing(
    context,
    manager: manager,
    destination: Destinations.videoPlayer,
    startPlayback: (launchSession) async {
      await runPlaybackStart(
        launchSession,
        () => manager.playItems(
          items,
          startIndex: start,
          startPosition: fromStart
              ? Duration.zero
              : trackResumeStart(items[start]),
        ),
      );
      return true;
    },
  );
}

Future<bool> _anyItemHasCompletedDownload(
  Iterable<AggregatedItem> items,
) async {
  if (!PlatformDetection.supportsOfflineDownloads) return false;
  final repo = GetIt.instance<OfflineRepository>();
  for (final item in items) {
    final row = await repo.getItem(item.id);
    if (row != null && row.downloadStatus == 2 && row.localFilePath != null) {
      return true;
    }
  }
  return false;
}

/// Only a playlist with no backdrop of its own borrows its first track's art,
/// so one set through Change Artwork wins.
@visibleForTesting
bool usesFirstTrackBackdrop(AggregatedItem item, List<AggregatedItem> tracks) =>
    item.type == 'Playlist' &&
    tracks.isNotEmpty &&
    item.backdropImageTags.isEmpty;

/// A reload after Change Artwork keeps the item's id but brings new image tags,
/// so the page picks its backdrop again when either changes.
@visibleForTesting
String detailBackdropKey(BackgroundService backgrounds, AggregatedItem item) =>
    '${item.id}|${backgrounds.backdropUrlsFor(item).join('|')}';

/// [queue] with [parts] playing right after [target], or unchanged when the
/// target isn't the item at [startIndex]. Public for its tests. Every
/// production caller lives in this library.
@visibleForTesting
List<AggregatedItem> queueWithAdditionalParts(
  List<AggregatedItem> queue, {
  required int startIndex,
  required AggregatedItem target,
  required List<AggregatedItem> parts,
}) {
  if (parts.isEmpty || queue.elementAtOrNull(startIndex)?.id != target.id) {
    return queue;
  }
  return [
    ...queue.take(startIndex + 1),
    ...parts,
    ...queue.skip(startIndex + 1),
  ];
}

/// Where [startPosition] lands once [parts] follow the started item. A server
/// that keeps one resume point for a whole split movie can hand back a time
/// past the first file, and that time belongs to a later part.
(int, Duration) startInParts({
  required int startIndex,
  required Duration startPosition,
  required Duration? firstFile,
  required List<AggregatedItem> parts,
}) {
  var index = startIndex;
  var position = startPosition;
  var length = firstFile;
  for (final part in parts) {
    if (length == null || position < length) break;
    position -= length;
    index++;
    length = part.runtime;
  }
  return (index, position);
}

typedef TrackPicks = ({int? audio, int? subtitle});

/// On a PC, throws [PlayOtherVersionException] when [item] should play from
/// another library's copy: the version the page is on, or, when Auto would
/// play 4K on a smaller monitor, the copy that fits it.
Future<void> playFittingVersion(
  ItemDetailViewModel viewModel,
  AggregatedItem item, {
  required String? mediaSourceId,
  required Duration startPosition,
  List<AggregatedItem>? playQueue,
  int startIndex = 0,
  TrackPicks Function(PlayVersion version)? tracksOf,
}) async {
  if (!PlatformDetection.isPc ||
      !const {'Movie', 'Episode', 'Video'}.contains(item.type)) {
    return;
  }
  final isPageItem = item.id == viewModel.item?.id;
  var sourceId = mediaSourceId;
  bool owned() => item.mediaSources.any((s) => s['Id'] == sourceId);
  if (isPageItem && PcAutoVersion.avoids4k) {
    await viewModel.otherCopiesLookup.timeout(
      _versionLookupPatience,
      onTimeout: () {},
    );
    sourceId = viewModel.pcSourceId(sourceId);
  }

  PlayVersion? version;
  final copy = isPageItem ? viewModel.crossCopyForSource(sourceId) : null;
  if (copy != null) {
    version = PlayVersion(
      item: copy.episode,
      source: viewModel.crossSource(sourceId)!,
      season: copy.episodes,
    );
  } else if (sourceId != mediaSourceId && owned()) {
    version = PlayVersion(
      item: item,
      source: selectedMediaSourceForItem(item, sourceId)!,
    );
  } else if (_isPickedVersion(viewModel, sourceId) && owned()) {
    return;
  } else {
    final source = selectedMediaSourceForItem(item, sourceId);
    if ((source != null && !PcAutoVersion.is4k(source)) ||
        !PcAutoVersion.avoids4k) {
      return;
    }
    final lookup = await PlayVersionFinder(_clientOf(item))
        .find(item)
        .timeout(
          _versionLookupPatience,
          onTimeout: () => (versions: const <PlayVersion>[], summary: ''),
        );
    version = lookup.versions.where((v) => v.isHd).firstOrNull;
  }
  if (version == null) return;
  // The lookup asks for little, so the copy's chapters come with the full item.
  var target = version.item;
  try {
    target = AggregatedItem(
      id: target.id,
      serverId: target.serverId,
      rawData: await _clientOf(
        item,
      ).itemsApi.getItem(target.id).timeout(_versionLookupPatience),
    );
  } catch (_) {}
  final tracks = tracksOf?.call(version);
  throw PlayOtherVersionException(
    queue: version.followedBy(playQueue ?? [item], startIndex, target),
    startIndex: startIndex,
    startPosition: startPosition,
    mediaSourceId: version.sourceId,
    audioStreamIndex: tracks?.audio,
    subtitleStreamIndex: tracks?.subtitle,
  );
}

/// How long a start waits to hear of a title's other copies.
const _versionLookupPatience = Duration(seconds: 4);

MediaServerClient _clientOf(AggregatedItem item) =>
    GetIt.instance<MediaServerClientFactory>().getClientIfExists(
      item.serverId,
    ) ??
    GetIt.instance<MediaServerClient>();

/// Whether Android TV playback of [queue] must stream a Dolby Vision
/// transcode instead of direct playing the original. A 4K title this device
/// can't decode is refused first, and its HD copy offered: it starts at
/// [startPosition], in [playQueue] at [startIndex]. Public and annotated for
/// the gate regression tests. Every production caller lives in this library.
@visibleForTesting
Future<bool> shouldForceTranscodeForDolbyVisionQueue(
  BuildContext context,
  List<AggregatedItem> queue, {
  String? mediaSourceId,
  Duration startPosition = Duration.zero,
  List<AggregatedItem>? playQueue,
  int startIndex = 0,
}) async {
  if (!(PlatformDetection.isAndroid && PlatformDetection.isTV)) {
    return false;
  }

  if (await _anyItemHasCompletedDownload(queue)) {
    return false;
  }

  if (queue.isNotEmpty && context.mounted) {
    await _refuseUndecodable4k(
      context,
      queue.first,
      mediaSourceId: mediaSourceId,
      startPosition: startPosition,
      playQueue: playQueue ?? queue,
      startIndex: startIndex,
    );
  }

  final prefs = GetIt.instance<UserPreferences>();
  final allowDolbyVisionProfile7ElDirectPlay =
      _allowDolbyVisionProfile7ElDirectPlay(prefs);

  final dvAnalysis = _analyzeDolbyVisionQueue(
    queue,
    mediaSourceId: mediaSourceId,
    allowDolbyVisionProfile7ElDirectPlay: allowDolbyVisionProfile7ElDirectPlay,
  );
  if (!dvAnalysis.needsFallback) {
    _noteDolbyVisionAsHdr10(queue, mediaSourceId, prefs);
    return false;
  }

  // Every answer but direct play leaves the title to the server's converter.
  Future<bool> viaServer() async {
    if (context.mounted) {
      await _confirmConverted4k(context, queue.first, mediaSourceId);
    }
    return true;
  }

  if (dvAnalysis.hasUnsupportedProfile) {
    return viaServer();
  }

  if (PlatformDetection.supportsDolbyVision) {
    return false;
  }

  if (!PlatformDetection.supportsHdr10) return viaServer();
  // Profile 5 has no HDR10 picture under it (it plays purple and green), so
  // only the server can show it right.
  if (_queueHasDolbyVisionProfile(
    queue,
    mediaSourceId,
    DolbyVisionRequiredProfile.profile5,
  )) {
    return viaServer();
  }
  // The rest (7 with its enhancement layer) play their HDR10 base straight
  // away, with no question and no server transcode. A saved "transcode"
  // from older builds reads as HDR10 too.
  _noteDolbyVisionAsHdr10(queue, mediaSourceId, prefs);
  return false;
}

/// Stops a 4K title on a device that can't decode 4K, since the server doesn't
/// convert 4K either. Offers the HD copy when there is one, and throws
/// [PlayOtherVersionException] for it or [PlaybackRefusedException].
Future<void> _refuseUndecodable4k(
  BuildContext context,
  AggregatedItem item, {
  required String? mediaSourceId,
  required Duration startPosition,
  required List<AggregatedItem> playQueue,
  required int startIndex,
}) async {
  final video = mediaStreamsForItem(
    item,
    selectedMediaSourceForItem(item, mediaSourceId),
  ).where(HdrStreamCapability.isVideoStream).firstOrNull;
  if (video == null ||
      !isUltraHd(
        width: (video['Width'] as num?)?.toInt(),
        height: (video['Height'] as num?)?.toInt(),
      ) ||
      !PlatformDetection.cannotDecodeUhd(video['Codec']?.toString())) {
    return;
  }

  final client =
      GetIt.instance<MediaServerClientFactory>().getClientIfExists(
        item.serverId,
      ) ??
      GetIt.instance<MediaServerClient>();
  final lookup = await PlayVersionFinder(client)
      .find(item)
      .timeout(
        const Duration(seconds: 8),
        onTimeout: () => (versions: const <PlayVersion>[], summary: ''),
      );
  final hd = lookup.versions.where((v) => v.isHd).firstOrNull;
  if (!context.mounted) {
    throw const PlaybackRefusedException('4K title not playable here');
  }

  final playHd = await showFocusRestoringDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text("Can't play this here"),
      content: Text(
        hd == null
            ? "This device can't play 4K, and no HD version was found."
            : "This device can't play 4K.",
      ),
      actions: [
        FilledButton(
          autofocus: true,
          onPressed: () => Navigator.pop(dialogContext, hd != null),
          child: Text(hd == null ? 'OK' : 'Play HD version'),
        ),
      ],
    ),
  );
  if (hd == null || playHd != true) {
    throw const PlaybackRefusedException('4K title not playable here');
  }

  // The lookup asks for little, so the copy's own tracks and chapters come
  // with the full item.
  var target = hd.item;
  try {
    target = AggregatedItem(
      id: target.id,
      serverId: target.serverId,
      rawData: await client.itemsApi.getItem(target.id),
    );
  } catch (_) {}
  throw PlayOtherVersionException(
    queue: hd.followedBy(playQueue, startIndex, target),
    startIndex: startIndex,
    startPosition: startPosition,
    mediaSourceId: hd.sourceId,
  );
}

/// Says a 4K Dolby Vision title can't play here before the server is asked to
/// convert it, which few servers do for 4K. "Try anyway" carries on; anything
/// else ends the start by throwing [PlaybackRefusedException].
Future<void> _confirmConverted4k(
  BuildContext context,
  AggregatedItem item,
  String? mediaSourceId,
) async {
  final video = mediaStreamsForItem(
    item,
    selectedMediaSourceForItem(item, mediaSourceId),
  ).where(HdrStreamCapability.isVideoStream).firstOrNull;
  if (video == null ||
      !HdrStreamCapability.isDolbyVisionVideoStream(video) ||
      !isUltraHd(
        width: (video['Width'] as num?)?.toInt(),
        height: (video['Height'] as num?)?.toInt(),
      )) {
    return;
  }
  final cause = !PlatformDetection.supportsAnyHdr
      ? "Your TV isn't showing as HDR."
      : DolbyVisionNotice.cause == DolbyVisionNoticeCause.device
      ? "This device can't play this Dolby Vision file."
      : "Your TV can't show Dolby Vision.";
  final tryAnyway = await showFocusRestoringDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text("Can't play this here"),
      content: Text(
        '$cause Try the HD version.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Try anyway'),
        ),
        FilledButton(
          autofocus: true,
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('OK'),
        ),
      ],
    ),
  );
  if (tryAnyway != true) {
    throw const PlaybackRefusedException(
      'Dolby Vision title not playable on this device',
    );
  }
}

/// Tells the player to show its small Dolby Vision card, when a Dolby Vision
/// title plays as HDR10 here and the viewer hasn't switched Remember on.
void _noteDolbyVisionAsHdr10(
  List<AggregatedItem> queue,
  String? mediaSourceId,
  UserPreferences prefs,
) {
  if (PlatformDetection.supportsDolbyVision ||
      !PlatformDetection.supportsHdr10 ||
      prefs.get(UserPreferences.dolbyVisionFallbackBehavior) !=
          DolbyVisionFallbackBehavior.ask) {
    return;
  }
  final first = queue.isEmpty ? null : queue.first;
  if (first == null) return;
  final streams = mediaStreamsForItem(
    first,
    selectedMediaSourceForItem(first, mediaSourceId),
  );
  if (streams.any(HdrStreamCapability.isDolbyVisionVideoStream)) {
    DolbyVisionNotice.pending.value = DolbyVisionNotice.cause;
  }
}

bool _queueHasDolbyVisionProfile(
  List<AggregatedItem> queue,
  String? mediaSourceId,
  DolbyVisionRequiredProfile profile,
) {
  for (final item in queue) {
    final streams = mediaStreamsForItem(
      item,
      selectedMediaSourceForItem(item, mediaSourceId),
    );
    for (final stream in streams) {
      if (HdrStreamCapability.requiredDolbyVisionProfile(stream) == profile) {
        return true;
      }
    }
  }
  return false;
}

Duration? detailRuntimeForItem(
  AggregatedItem item,
  Map<String, dynamic>? mediaSource, {
  List<AggregatedItem> episodes = const [],
}) {
  final ticks = mediaSource?['RunTimeTicks'];
  if (ticks is num && ticks > 0) {
    return Duration(microseconds: (ticks ~/ 10));
  }
  if (item.type == 'Season') {
    final total = episodes.fold(
      Duration.zero,
      (sum, ep) => sum + (ep.runtime ?? Duration.zero),
    );
    if (total > Duration.zero) return total;
  }
  final runtime = item.runtime;
  return runtime != null && runtime > Duration.zero ? runtime : null;
}

String detailEndsAt(
  AggregatedItem item,
  Duration runtime, {
  required bool use24Hour,
  List<AggregatedItem> episodes = const [],
  DateTime? now,
}) {
  final Duration left;
  if (item.type == 'Season') {
    // A season's played percentage counts episodes, not time.
    final unwatched = episodes.fold(Duration.zero, (sum, ep) {
      if (ep.isPlayed) return sum;
      final rest =
          (ep.runtime ?? Duration.zero) -
          (ep.playbackPosition ?? Duration.zero);
      return rest > Duration.zero ? sum + rest : sum;
    });
    left = unwatched > Duration.zero ? unwatched : runtime;
  } else {
    final percentage = item.playedPercentage ?? 0;
    left = percentage > 0 && percentage < 100
        ? runtime * (1 - percentage / 100)
        : runtime;
  }
  return formatClockTime(
    (now ?? DateTime.now()).add(left),
    use24Hour: use24Hour,
  );
}

/// The range badges for the video stream (`DV P8`, `HDR10+`, `SDR`), or none
/// when there's no video stream or it carries no range at all.
List<String> hdrBadgesFromStreams(List<Map<String, dynamic>> streams) {
  final video = streams.where((s) => s['Type'] == 'Video').firstOrNull;
  return video == null ? const [] : videoRangeBadges(video);
}

String? audioLabelFromStreams(List<Map<String, dynamic>> streams) {
  final audio = streams.where((s) => s['Type'] == 'Audio').firstOrNull;
  if (audio == null) return null;
  return audioLabelFromProfileCodec(
    audio['Profile'] as String?,
    audio['Codec'] as String?,
  );
}

String? codecFromStreams(
  List<Map<String, dynamic>> streams,
  String streamType,
) {
  final stream = streams.where((s) => s['Type'] == streamType).firstOrNull;
  final codec = stream?['Codec'] as String?;
  if (codec == null || codec.isEmpty) {
    return null;
  }
  return codec.toUpperCase();
}

/// Formatted file size and technical stream badges (resolution, HDR, video and
/// audio codec, channel layout) for an item, shared by the classic and modern
/// detail layouts.
({String? formattedSize, List<String> badges}) technicalDetailsFor(
  AggregatedItem item,
  Map<String, dynamic>? selectedMediaSource,
) {
  final streams = mediaStreamsForItem(item, selectedMediaSource);
  final badges = <String>[];
  final res = resolutionFromStreams(streams) ?? item.videoResolution;
  if (res != null) badges.add(res);
  var hdr = hdrBadgesFromStreams(streams);
  // The item's own streams are its first version's, so they only stand in for
  // that one.
  if (hdr.isEmpty &&
      selectedMediaSource?['Id'] == item.mediaSources.firstOrNull?['Id']) {
    hdr = hdrBadgesFromStreams(item.mediaStreams);
  }
  badges.addAll(hdr);
  final vcodec =
      codecFromStreams(streams, 'Video') ?? item.videoCodec?.toUpperCase();
  if (vcodec != null) badges.add(vcodec);
  final acodec =
      audioLabelFromStreams(streams) ??
      audioLabelFromProfileCodec(item.audioProfile, item.audioCodec);
  if (acodec != null) badges.add(acodec);
  final layout = channelLayoutFromStreams(streams) ?? item.channelLayout;
  if (layout != null) badges.add(layout);

  final sizeBytes =
      selectedMediaSource?['Size'] as int? ??
      (item.mediaSources.isNotEmpty
          ? item.mediaSources.first['Size'] as int?
          : null);
  String? formattedSize;
  if (sizeBytes != null &&
      sizeBytes > 0 &&
      item.type != 'Series' &&
      item.type != 'Season') {
    final double mb = sizeBytes / (1024 * 1024);
    formattedSize = mb > 999
        ? '${(mb / 1024).toStringAsFixed(2)} GB'
        : '${mb.toStringAsFixed(0)} MB';
  }

  return (formattedSize: formattedSize, badges: badges);
}

String? channelLayoutFromStreams(List<Map<String, dynamic>> streams) {
  final audio = streams.where((s) => s['Type'] == 'Audio').firstOrNull;
  if (audio == null) {
    return null;
  }
  final layout = audio['ChannelLayout'] as String?;
  if (layout != null && layout.isNotEmpty) {
    return layout;
  }
  final channels = audio['Channels'];
  if (channels is int) {
    return switch (channels) {
      1 => 'Mono',
      2 => 'Stereo',
      6 => '5.1',
      8 => '7.1',
      _ => '${channels}ch',
    };
  }
  return null;
}

String? _episodeOverview(AggregatedItem episode, UserPreferences prefs) =>
    detailOverview(episode, prefs);

bool _isDownloadable(String? type) {
  return type == 'Movie' ||
      type == 'Episode' ||
      type == 'Season' ||
      type == 'Series' ||
      type == 'BoxSet' ||
      type == 'MusicVideo' ||
      type == 'Video';
}
