part of 'video_player_screen.dart';

/// The new controls on a TV: the title at the top, named buttons at the
/// bottom under the timeline, and rows of episodes, chapters and details that
/// Down brings up one at a time. [_TvPlayerOsd] draws the ones before.
///
/// The player itself keeps the keyboard focus. Where the remote is stands in
/// [_tvControls], so a quick press never waits for a widget to be there.
extension _TvPlayerControls on _VideoPlayerScreenState {
  static const _returnDistance = Duration(seconds: 30);
  static const _returnStands = Duration(seconds: 6);
  static const _peekStands = Duration(seconds: 3);
  static const _titleReturnStep = Duration(milliseconds: 500);
  static const _titleReturnLength = 18;

  bool get _newTvControls =>
      offersNewTvControls &&
      PlatformDetection.isTV &&
      !PlatformDetection.isPc &&
      _prefs.get(UserPreferences.labNewPlayerControls) &&
      !_kidsMode;

  // ---------------------------------------------------------------------------
  // What is there
  // ---------------------------------------------------------------------------

  /// The one button in the corner: a skip prompt goes before Return to.
  bool get _tvHasCorner => _isSkipSegmentButtonVisible || _tvReturnTo != null;

  bool get _tvPlaysEpisode {
    final item = _queue.currentItem;
    return item is AggregatedItem && item.type == 'Episode';
  }

  void _tvSyncControls() {
    _tvUpcoming = _tvNextTitles();
    final episodesFirst = _tvPlaysEpisode;
    _tvControls.update(
      buttons: [
        TvControlsButton.playPause,
        if (_tvTitleReturn != null) TvControlsButton.returnToTitle,
        if (_hasSubtitleChoices) TvControlsButton.subtitles,
        TvControlsButton.audio,
        TvControlsButton.playback,
      ],
      rows: {
        if (episodesFirst) TvControlsRow.episodes: _tvUpcoming.length,
        TvControlsRow.chapters: _chapters.length,
        if (!episodesFirst) TvControlsRow.episodes: _tvUpcoming.length,
        TvControlsRow.onDeck: _tvUpcoming.isEmpty ? _onDeck.length : 0,
        TvControlsRow.info: 1,
      },
      hasCorner: _tvHasCorner,
    );
  }

  int _tvFirstCard(TvControlsRow row) =>
      row == TvControlsRow.chapters ? _tvCurrentChapter : 0;

  int get _tvCurrentChapter {
    final at = _seekBasePosition.inMilliseconds;
    return math.max(
      0,
      _chapters.lastIndexWhere((c) => (c['startMs'] as int) <= at),
    );
  }

  /// The episodes that follow in the season that plays, or only what the queue
  /// plays next where that is something else, as after a film.
  List<AggregatedItem> _tvNextTitles() {
    final item = _queue.currentItem;
    if (item is! AggregatedItem) return const [];
    final next = _nextUpCandidate();
    if (!_tvPlaysEpisode) return [?next];
    final season = _episodeBrowser?.seasonOf(item) ?? const [];
    final at = season.indexWhere((episode) => episode.id == item.id);
    final after = at < 0 ? const <AggregatedItem>[] : season.sublist(at + 1);
    return after.isEmpty || next != null && next.id != after.first.id
        ? [?next]
        : after;
  }

  /// Asks for the episodes of the season, or for On Deck where nothing follows,
  /// once per play and a few seconds after its first picture, so the start
  /// never waits on it.
  Future<void> _loadTvRows() async {
    final item = _queue.currentItem;
    if (!_newTvControls ||
        _manager.isOfflinePlayback ||
        item is! AggregatedItem ||
        _tvRowsItemId == item.id) {
      return;
    }
    _tvRowsItemId = item.id;
    bool left() =>
        !mounted || _itemIdForQueueItem(_queue.currentItem) != item.id;
    do {
      await Future<void>.delayed(const Duration(seconds: 3));
      if (left()) return;
    } while (_waitsForPicture || _episodesOpen);
    if (_canBrowseEpisodes(item)) {
      await _episodeBrowserFor(item).loadSeasonOf(item);
      if (left()) return;
    }
    if (_tvNextTitles().isEmpty) _prepareOnDeck();
    _refresh(() {});
  }

  // ---------------------------------------------------------------------------
  // Layout
  // ---------------------------------------------------------------------------

  Widget _buildTvControls(BuildContext context) {
    final shown = _controlsVisible && !_isOsdLocked && !_isCurrentPreroll;
    Widget? child;
    if (shown &&
        _tvOpenMenu != TvPlayerMenu.info &&
        !_delayOpen &&
        !_episodesOpen) {
      _tvSyncControls();
      child = _dimForHdr(_tvControlsFrame(context));
    } else if (!shown && _tvPeeking) {
      child = _dimForHdr(
        TvTimelinePeek(timeline: _tvControlsTimeline(focused: false)),
      );
    }
    return Positioned.fill(child: TvControlsFade(child: child));
  }

  Widget _tvControlsFrame(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (title, line) = _tvControlsTitle(l10n);
    return TvControlsFrame(
      model: _tvControls,
      menuOpen: _tvControlMenuOpen,
      header: TvControlsHeader(title: title, line: line),
      clock: TvSelect<(String, String)>(
        listenable: _clockTick,
        select: () {
          final use24Hour = _prefs.get(UserPreferences.use24HourClock);
          return (
            formatClockTime(clock.now(), use24Hour: use24Hour),
            formatPlaybackEndsAt(
              this.context,
              position: _seekBasePosition,
              duration: _state.duration,
              use24Hour: use24Hour,
              playbackSpeed: _state.playbackSpeed,
            ),
          );
        },
        builder: (_, times) =>
            TvControlsClock(time: times.$1, ends: times.$2),
      ),
      timeline: TvSelect<bool>(
        listenable: _tvControls,
        select: () => _tvControls.onTimeline && !_tvControlMenuOpen,
        builder: (_, focused) => _tvControlsTimeline(focused: focused),
      ),
      preview: ListenableBuilder(
        listenable: _tvScrubTick,
        builder: (_, _) => _isSeeking
            ? _buildTrickplaySeekPreview()
            : const SizedBox.shrink(),
      ),
      buttons: Row(
        spacing: TvControlsMetrics.buttonGap,
        children: [
          for (final button in _tvControls.buttons)
            if (_tvMenuOf(button) == null) _tvControlsButton(l10n, button),
          const Spacer(),
          for (final button in _tvControls.buttons)
            if (_tvMenuOf(button) != null) _tvControlsButton(l10n, button),
        ],
      ),
      pickHint: l10n.playerPickHint,
      corner: _tvCorner(l10n),
      shelf: TvControlsShelf(
        model: _tvControls,
        titleOf: (row) => switch (row) {
          TvControlsRow.chapters => l10n.chapters,
          TvControlsRow.episodes =>
            _tvPlaysEpisode ? l10n.playerNextEpisodes : l10n.upNext,
          TvControlsRow.onDeck => l10n.upNextOnDeck,
          TvControlsRow.info => l10n.playerInfo,
        },
        countOf: (row) => switch (row) {
          TvControlsRow.chapters => _chapters.length,
          TvControlsRow.episodes => _tvUpcoming.length,
          TvControlsRow.onDeck => _onDeck.length,
          TvControlsRow.info => 1,
        },
        cardWidthOf: (row) => switch (row) {
          TvControlsRow.chapters =>
            _tvChaptersHavePictures ? TvPictureCard.width : TvTextCard.width,
          TvControlsRow.episodes ||
          TvControlsRow.onDeck => TvEpisodeCard.width,
          TvControlsRow.info => null,
        },
        cardBuilder: _tvCard,
      ),
    );
  }

  /// "Severance" over "S2 E4 · Woe's Hollow · 48m", or a film over its year
  /// and runtime.
  (String, String) _tvControlsTitle(AppLocalizations l10n) {
    final item = _queue.currentItem;
    final (eyebrow, name) = _tvTitleLines();
    final runtime = item is AggregatedItem ? item.runtime : null;
    final length = formatRuntimeShort(runtime ?? _state.duration);
    if (item is! AggregatedItem) return (name, eyebrow ?? '');
    final series = item.seriesName?.trim() ?? '';
    final year = item.rawData['ProductionYear'];
    return series.isEmpty
        ? (name, [if (year is int) '$year', length].join(' · '))
        : (
            series,
            [
              ?item.seasonEpisodeLabel(l10n),
              if (name.isNotEmpty) name,
              length,
            ].join(' · '),
          );
  }

  Widget _tvControlsTimeline({required bool focused}) => TvPositionBuilder(
    positions: _state.positionStream,
    ticks: _tvScrubTick,
    position: () => _seekBasePosition,
    duration: () => _state.duration,
    buffer: () => _state.buffer,
    builder: (context) {
      final duration = _state.duration;
      final shown = _isSeeking
          ? Duration(milliseconds: _seekValue.round())
          : _seekBasePosition;
      final whole = math.max(duration.inMilliseconds, 1);
      double part(Duration of) =>
          (of.inMilliseconds / whole).clamp(0.0, 1.0);
      final (chapters, bands) = _tvTimelineMarks(whole);
      final chapter = _chapters
          .where((c) => (c['startMs'] as int) <= shown.inMilliseconds)
          .lastOrNull;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TvTimelineBar(
            played: part(shown),
            buffered: part(_state.buffer),
            chapters: chapters,
            bands: bands,
            focused: focused,
            scrubbing: _isSeeking,
            seekRate: _tvSeekRate,
            rainbow: _prefs.get(UserPreferences.rainbowProgressBar),
          ),
          Row(
            children: [
              Text(formatPlaybackDuration(shown), style: TvControlsType.times),
              if (chapter != null)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      chapter['title'] as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TvControlsType.times.copyWith(
                        fontWeight: FontWeight.w500,
                        color: TvPlayerChrome.paper.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                )
              else
                const Spacer(),
              if (duration > Duration.zero)
                Text(
                  '−${formatPlaybackDuration(duration - shown)}',
                  style: TvControlsType.times,
                ),
            ],
          ),
        ],
      );
    },
  );

  /// Where the timeline splits and its coloured stretches, kept until one of
  /// them changes so the bar isn't drawn again for the same ones.
  (List<double>, List<TvTimelineBand>) _tvTimelineMarks(int durationMs) {
    final of = (durationMs, _chapters, _segmentService.segments);
    if (of != _tvMarksOf) {
      _tvMarksOf = of;
      _tvMarks = (
        [
          for (final ms in chapterMarkerPositions(_chapters, durationMs))
            ms / durationMs,
        ],
        _tvTimelineBands(durationMs),
      );
    }
    return _tvMarks;
  }

  Widget _tvControlsButton(AppLocalizations l10n, TvControlsButton button) {
    final playing = _isPlayingShown;
    final menu = _tvMenuOf(button);
    final (icon, label) = switch (button) {
      TvControlsButton.playPause =>
        playing
            ? (Icons.pause_rounded, l10n.pause)
            : (Icons.play_arrow_rounded, l10n.play),
      TvControlsButton.returnToTitle => (
        Icons.undo_rounded,
        l10n.playerReturnTo(_tvReturnName(l10n)),
      ),
      _ => (_tvMenuIcon(menu!), _tvMenuLabel(menu)),
    };
    return TvSelect<bool>(
      key: ValueKey(button),
      listenable: _tvControls,
      select: () => _tvControls.isOn(button),
      builder: (_, focused) => TvControlsButtonView(
        icon: icon,
        label: label,
        focused: focused,
        onPressed: () => _tvPress(button),
      ),
    );
  }

  static TvPlayerMenu? _tvMenuOf(TvControlsButton button) => switch (button) {
    TvControlsButton.subtitles => TvPlayerMenu.subtitles,
    TvControlsButton.audio => TvPlayerMenu.audio,
    TvControlsButton.playback => TvPlayerMenu.playback,
    _ => null,
  };

  Widget? _tvCorner(AppLocalizations l10n) {
    if (!_tvHasCorner) return null;
    if (_isSkipSegmentButtonVisible) return _tvCornerSkip(l10n);
    final to = _tvReturnTo!;
    final since = _tvReturnAt;
    return TvSelect<bool>(
      listenable: _tvControls,
      select: () => _tvControls.onCorner,
      builder: (_, focused) => TvCornerButton(
        key: ValueKey(since),
        icon: Icons.undo_rounded,
        label: l10n.playerReturnTo(formatPlaybackDuration(to)),
        focused: focused,
        stands: _returnStands,
        elapsed: since == null ? Duration.zero : clock.now().difference(since),
        onPressed: _tvPressCorner,
      ),
    );
  }

  /// The skip pill over the controls: the same one, moved up.
  Widget _tvCornerSkip(AppLocalizations l10n) {
    final undo = _skipIsUndo;
    final fill = _tvPromptStands;
    final elapsed = _tvPromptElapsed;
    final pill = TvSelect<bool>(
      listenable: _tvControls,
      select: () => _tvControls.onCorner,
      builder: (_, focused) => TvSkipCapsule(
        key: ValueKey('${_skipSegment!.id}:$undo:${fill != null}'),
        label: _tvPromptLabel(l10n),
        caption: undo ? l10n.introSkipped : null,
        lit: focused,
        onTap: _tvPressCorner,
        fillDuration: fill,
        fillElapsed: elapsed,
      ),
    );
    return TweenAnimationBuilder<double>(
      // A prompt already on screen rises from where it stood.
      tween: Tween(
        begin: elapsed > TvControlsMetrics.open
            ? TvControlsMetrics.cornerOverDock - TvControlsMetrics.cornerRest
            : 0,
        end: 0,
      ),
      duration: TvControlsMetrics.open,
      curve: Curves.easeInOut,
      builder: (_, drop, child) =>
          Transform.translate(offset: Offset(0, drop), child: child),
      child: pill,
    );
  }

  /// Return to over the bare picture, where OK takes it.
  Widget _tvReturnOverPicture(BuildContext context) => Positioned(
    right: TvControlsMetrics.side,
    bottom: _tvPeeking
        ? TvControlsMetrics.cornerOverPeek
        : TvControlsMetrics.cornerRest,
    child: TvCornerButton(
      key: ValueKey(_tvReturnAt),
      icon: Icons.undo_rounded,
      label: AppLocalizations.of(
        context,
      ).playerReturnTo(formatPlaybackDuration(_tvReturnTo!)),
      focused: true,
      stands: _returnStands,
      elapsed: clock.now().difference(_tvReturnAt!),
      onPressed: _tvReturnToPlace,
    ),
  );

  // ---------------------------------------------------------------------------
  // Rows
  // ---------------------------------------------------------------------------

  Widget _tvCard(TvControlsRow row, int index) {
    final l10n = AppLocalizations.of(context);
    bool focused() =>
        _tvControls.rowsOpen &&
        _tvControls.rowInView == row &&
        _tvControls.cardOf(row) == index;
    switch (row) {
      case TvControlsRow.chapters:
        final chapter = _chapters[index];
        final name = chapter['title'] as String;
        final start = Duration(milliseconds: chapter['startMs'] as int);
        final time = formatPlaybackDuration(start);
        final withPicture = _tvChaptersHavePictures;
        final picture = withPicture ? _tvChapterPicture(index, start) : null;
        void onPressed() => _tvPlayChapter(index);
        return TvSelect<(bool, bool)>(
          listenable: _tvCardTicks,
          select: () => (focused(), index == _tvCurrentChapter),
          builder: (_, state) {
            final nowPlaying = state.$2 ? l10n.nowPlaying : null;
            return withPicture
                ? TvPictureCard(
                    name: name,
                    time: time,
                    focused: state.$1,
                    nowPlaying: nowPlaying,
                    picture: picture,
                    onPressed: onPressed,
                  )
                : TvTextCard(
                    name: name,
                    time: time,
                    focused: state.$1,
                    nowPlaying: nowPlaying,
                    onPressed: onPressed,
                  );
          },
        );
      case TvControlsRow.episodes:
        final episode = _tvUpcoming[index];
        final url = episodeStillUrl(
          _clientForItem(episode).imageApi,
          episode,
          maxWidth: 360,
        );
        return _tvTitleCard(
          episode,
          mark: _tvEpisodeMark(l10n, episode),
          title: episode.name,
          url: url,
          focused: focused,
          onPressed: () => unawaited(_tvPlayEpisode(episode)),
        );
      case TvControlsRow.onDeck:
        final item = _onDeck[index];
        final series = item.seriesName ?? '';
        return _tvTitleCard(
          item,
          mark: item.type == 'Episode' ? item.seasonEpisodeLabel(l10n) : null,
          title: series.isEmpty ? item.name : series,
          url: _onDeckArt(item),
          focused: focused,
          onPressed: () => _tvPlayOnDeck(item),
        );
      case TvControlsRow.info:
        final info = _tvInfo();
        String? stream(String label) =>
            info.streamRows.where((r) => r.$1 == label).firstOrNull?.$2;
        return TvSelect<bool>(
          listenable: _tvControls,
          select: focused,
          builder: (_, lit) => TvInfoCard(
            overview: info.overview,
            facts: [
              if ([...info.badges.reversed, ?stream(l10n.video)] case final video
                  when video.isNotEmpty)
                (l10n.video, video.join(' · ')),
              for (final label in [l10n.audio, l10n.subtitles])
                if (stream(label) case final value?) (label, value),
              if (stream('Route') case final route?) (l10n.playback, route),
            ],
            hint: l10n.playerInfoHint,
            focused: lit,
            onPressed: () => unawaited(_openTvMenu(TvPlayerMenu.info)),
          ),
        );
    }
  }

  Widget _tvTitleCard(
    AggregatedItem item, {
    required String? mark,
    required String title,
    required String? url,
    required bool Function() focused,
    required VoidCallback onPressed,
  }) {
    final runtime = item.runtime;
    return TvSelect<bool>(
      listenable: _tvControls,
      select: focused,
      builder: (_, lit) => TvEpisodeCard(
        mark: mark,
        title: title,
        runtime: runtime == null ? null : formatRuntimeShort(runtime),
        picture: url == null ? null : TvCardImage(url: url),
        focused: lit,
        onPressed: onPressed,
      ),
    );
  }

  bool get _tvChaptersHavePictures {
    if (_chapters.isEmpty) return false;
    final start = Duration(milliseconds: _chapters.first['startMs'] as int);
    return _getTrickplayTile(start) != null ||
        _tvRawChapters.any((c) => _tvChapterTag(c) != null);
  }

  List<Map<String, dynamic>> get _tvRawChapters {
    final item = _queue.currentItem;
    return item is AggregatedItem ? _playingChapters(item) : const [];
  }

  static String? _tvChapterTag(Map<String, dynamic> chapter) {
    final tag = chapter['ImageTag'];
    return tag is String && tag.isNotEmpty ? tag : null;
  }

  /// The frame from the file that plays. The server's picture can belong to
  /// another copy, so it only stands in where there are no frames.
  Widget? _tvChapterPicture(int index, Duration start) {
    if (_chapterFrame(start) case final frame?) return frame;
    final item = _queue.currentItem;
    final raw = _tvRawChapters;
    if (item is! AggregatedItem || index >= raw.length) return null;
    final tag = _tvChapterTag(raw[index]);
    if (tag == null) return null;
    return TvCardImage(
      url: _clientForItem(item).imageApi.getChapterImageUrl(
        item.id,
        index: index,
        maxWidth: 360,
        tag: tag,
      ),
    );
  }

  /// "E3", or "S2 E1" from another season than the one that plays.
  String? _tvEpisodeMark(AppLocalizations l10n, AggregatedItem episode) {
    final item = _queue.currentItem;
    final season = item is AggregatedItem ? item.parentIndexNumber : null;
    return episode.parentIndexNumber == season
        ? episode.shortEpisodeLabel(l10n)
        : episode.seasonEpisodeLabel(l10n) ?? episode.shortEpisodeLabel(l10n);
  }

  void _tvPlayChapter(int index) {
    final to = Duration(milliseconds: _chapters[index]['startMs'] as int);
    final from = _seekBasePosition;
    final paused = _state.isPaused;
    _noteViewerActivity();
    _suppressSeekPrompts();
    _noteSeekForSubtitles(from, to);
    unawaited(_seekDirect(to));
    if (paused) unawaited(_manager.resume());
    _tvHideControls();
    _tvOfferReturn(from, to);
  }

  Future<void> _tvPlayEpisode(AggregatedItem episode) async {
    final item = _queue.currentItem;
    if (item is! AggregatedItem || episode.id == item.id) return;
    _tvTitleReturns.picked(
      TvTitleReturn<dynamic>(
        itemId: item.id,
        position: _seekBasePosition,
        queue: _queue.items,
        index: _queue.currentIndex,
      ),
      episode.id,
    );
    _tvCountTitleReturn();
    _tvHideControls();
    // A place picked in this episode isn't one in the next.
    _dropScrubSession(resume: false);
    final season = _episodeBrowser?.seasonOf(item) ?? const [];
    final at = season.indexWhere((e) => e.id == episode.id);
    if (at < 0) {
      await _manager.nextInQueue();
    } else {
      await _manager.playItems(
        season,
        startIndex: at,
        startPosition: episode.playbackPosition ?? Duration.zero,
        carryTrackSelections: true,
      );
    }
    if (mounted) _noteViewerActivity();
  }

  /// Leaves this title at its place and plays [item].
  void _tvPlayOnDeck(AggregatedItem item) {
    if (_isStopping) return;
    _tvHideControls();
    _playAfterExit(item);
    unawaited(_exitPlayback());
  }

  // ---------------------------------------------------------------------------
  // Ways back
  // ---------------------------------------------------------------------------

  void _tvOfferReturn(Duration from, Duration to) {
    if ((from - to).abs() <= _returnDistance) return;
    _tvReturnTimer?.cancel();
    _tvReturnTimer = Timer(_returnStands, () {
      if (mounted) _refresh(() => _tvReturnTo = null);
    });
    _refresh(() {
      _tvReturnTo = from;
      _tvReturnAt = clock.now();
    });
  }

  void _tvReturnToPlace() {
    final to = _tvReturnTo;
    if (to == null) return;
    _tvDropReturn();
    _noteViewerActivity();
    _suppressSeekPrompts();
    _noteSeekForSubtitles(_seekBasePosition, to);
    unawaited(_seekDirect(to));
    _refresh(() {});
  }

  void _tvDropReturn() {
    _tvReturnTimer?.cancel();
    _tvReturnTo = null;
  }

  TvTitleReturn<dynamic>? get _tvTitleReturn =>
      _tvTitleReturns.whilePlaying(_itemIdForQueueItem(_queue.currentItem));

  /// "E1", "S1 E8" from another season, or a shortened name.
  String _tvReturnName(AppLocalizations l10n) {
    final left = _tvTitleReturn;
    final item = left == null ? null : left.queue[left.index];
    if (item is! AggregatedItem) return l10n.back;
    final mark = _tvEpisodeMark(l10n, item);
    if (mark != null) return mark;
    final name = item.name;
    return name.length > _titleReturnLength
        ? '${name.substring(0, _titleReturnLength - 1).trim()}…'
        : name;
  }

  void _tvCountTitleReturn() {
    _tvTitleReturnTimer?.cancel();
    _tvTitleReturnTimer = Timer.periodic(_titleReturnStep, (timer) {
      final over = _tvTitleReturns.tick(
        _itemIdForQueueItem(_queue.currentItem),
        _titleReturnStep,
        playing: _state.isPlaying && !_waitsForPicture,
        controlsShown: _controlsVisible,
      );
      if (over || !_tvTitleReturns.isOffered) timer.cancel();
    });
  }

  Future<void> _tvReturnToTitle() async {
    final left = _tvTitleReturn;
    if (left == null) return;
    _tvTitleReturns.clear();
    _tvHideControls();
    _dropScrubSession(resume: false);
    await _manager.playItems(
      left.queue,
      startIndex: left.index,
      startPosition: left.position,
      carryTrackSelections: true,
    );
    if (mounted) _noteViewerActivity();
  }

  /// Another item plays: its rows start over, and no place in the last one
  /// is a way back.
  void _tvOnNewItem() {
    _tvControls.reset();
    _tvDropReturn();
    _onDeckLoad++;
    _onDeck = const [];
    if (!_isCurrentPreroll) {
      _tvTitleReturns.onItem(_itemIdForQueueItem(_queue.currentItem));
    }
  }

  // ---------------------------------------------------------------------------
  // Showing and hiding
  // ---------------------------------------------------------------------------

  void _tvHideControls() {
    _hideTimer?.cancel();
    if (_controlsVisible) _refresh(() => _controlsVisible = false);
    _tvAfterHide();
  }

  /// A prompt that still waits for an answer goes on over the picture.
  void _tvAfterHide() {
    if (_newTvControls && _skipPromptAsks) _focusTvSkipSegment();
  }

  /// Right before the controls show.
  void _tvBeforeShow() {
    _tvPeekTimer?.cancel();
    _tvPeeking = false;
    _tvControls.reset();
    _tvSyncControls();
    if (_tvSkipSegmentFocus.hasFocus) _overlayFocus.requestFocus();
  }

  void _tvPeek() {
    _tvPeekTimer?.cancel();
    _tvPeekTimer = Timer(_peekStands, () {
      if (mounted) _refresh(() => _tvPeeking = false);
    });
    if (!_tvPeeking) _refresh(() => _tvPeeking = true);
  }

  /// Puts the remote on Pause or on the timeline, unless a menu has it.
  void _tvFocusControls({required bool onPause}) {
    if (_tvMenuOpen || !_controlsVisible) return;
    onPause
        ? _tvControls.focusButton(TvControlsButton.playPause)
        : _tvControls.focusTimeline();
    _overlayFocus.requestFocus();
  }

  /// A prompt came up over the controls. They stay, and it takes the remote
  /// unless the viewer is in the middle of something.
  void _tvFocusPrompt() {
    _scheduleHide();
    if (_tvMenuOpen ||
        _tvMenuIsOpening ||
        _tvControls.picking ||
        _tvSeekRate != 0) {
      return;
    }
    _tvSyncControls();
    _tvControls.focusCorner();
  }

  void _tvLiftSubtitles() {
    final backend = _activeMedia3Backend;
    if (backend == null || !mounted) return;
    final shown =
        _controlsVisible &&
        !_isOsdLocked &&
        !_isCurrentPreroll &&
        _tvOpenMenu != TvPlayerMenu.info;
    final covered =
        TvControlsMetrics.covered(
          shown: shown,
          rowsOpen: _tvControls.rowsOpen,
          previewing: _isSeeking && _hasTrickplayPreview,
          peeking: _tvPeeking,
        ) /
        MediaQuery.sizeOf(context).height;
    final lift = covered == 0
        ? 0.0
        : (covered - _prefs.get(UserPreferences.subtitlesOffsetPosition))
              .clamp(0.0, 0.5);
    if (lift == _subtitleLift) return;
    _subtitleLift = lift;
    unawaited(backend.setSubtitleLift(lift));
  }

  void _onTvControlsMoved() {
    if (_controlsVisible && _newTvControls) _tvLiftSubtitles();
  }

  bool get _tvMenuIsOpening => _tvMenuOpening == _tvMenuRequest;

  /// Left and Right among the buttons. A menu opens as soon as its button is
  /// reached, and closes again beside the first.
  void _tvStepButtons(int direction) {
    final from = _tvControls.button;
    _tvControls.side(direction);
    final to = _tvControls.button;
    if (to == from) return;
    if (_tvMenuOf(to) case final menu?) {
      unawaited(_openTvMenu(menu));
      return;
    }
    // One that is still reading its tracks no longer shows.
    _tvMenuRequest++;
    _closeTvMenu();
  }

  /// Lights the button of [menu], or Playback for a menu without one.
  void _tvFocusMenuButton(TvPlayerMenu menu) {
    if (!_controlsVisible) _showControls();
    _tvSyncControls();
    _tvControls.focusButton(
      _tvControls.buttons.firstWhere(
        (button) => _tvMenuOf(button) == menu,
        orElse: () => TvControlsButton.playback,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Remote
  // ---------------------------------------------------------------------------

  static bool _tvIsSelect(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.select ||
      key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter ||
      key == LogicalKeyboardKey.gameButtonA;

  /// The arrows, OK and the seek keys. The rest goes on to the keys both
  /// layouts share.
  KeyEventResult _onTvControlsKey(KeyEvent event) {
    final focus = FocusManager.instance.primaryFocus;
    if (_showNextUp ||
        _isOsdLocked ||
        _isCinemaSkipVisible ||
        (focus != _overlayFocus && focus != _tvSkipSegmentFocus)) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final select = _tvIsSelect(key);
    final side = key.isLeftKey || key.isRightKey;
    if (key == LogicalKeyboardKey.mediaFastForward ||
        key == LogicalKeyboardKey.mediaRewind) {
      if (event is! KeyUpEvent) {
        _tvSkip(key == LogicalKeyboardKey.mediaRewind ? -1 : 1);
      }
      return KeyEventResult.handled;
    }
    final plays =
        key == LogicalKeyboardKey.mediaPlay ||
        key == LogicalKeyboardKey.mediaPlayPause;
    if (plays && _tvControls.picking && event is KeyDownEvent) {
      _wasPlayingBeforeScrubPause = true;
      _tvLandPick();
      return KeyEventResult.handled;
    }
    if (!select && !side && !key.isUpKey && !key.isDownKey) {
      return KeyEventResult.ignored;
    }
    // A menu reads its tracks before it shows, and these are meant for it.
    if (_tvMenuOpen || _tvMenuIsOpening) {
      if (side && event is KeyDownEvent) {
        _tvStepButtons(key.isLeftKey ? -1 : 1);
      }
      return KeyEventResult.handled;
    }
    if (_tvSeekRate != 0) return _tvSeekKey(event);
    if (!_controlsVisible) return _onTvPictureKey(event, select, side);

    _scheduleHide();
    if (side) {
      final seeks =
          _tvControls.onTimeline ||
          _tvControls.onCorner && _isSkipSegmentButtonVisible;
      if (seeks || event is KeyUpEvent && _tvSeekPressKey == key) {
        return _tvSeekKey(event);
      }
      if (event is! KeyUpEvent) {
        final direction = key.isLeftKey ? -1 : 1;
        _tvControls.part == TvControlsPart.buttons
            ? _tvStepButtons(direction)
            : _tvControls.side(direction);
      }
      return KeyEventResult.handled;
    }
    // Up, Down and OK count once per press, so the one that opened the
    // controls does nothing else, however long it is held.
    if (event is! KeyDownEvent) return KeyEventResult.handled;
    // A Left or Right still down skips when it comes up, but no longer scans.
    _tvSeekHold?.cancel();
    if (select) {
      _tvPressFocused();
    } else {
      _tvSyncControls();
      key.isUpKey ? _tvControls.up() : _tvControls.down();
    }
    return KeyEventResult.handled;
  }

  /// A key over the bare picture: OK answers what is up there, else pauses or
  /// plays on; Up and Down open the controls; Left and Right seek.
  KeyEventResult _onTvPictureKey(KeyEvent event, bool select, bool side) {
    if (side) return _tvSeekKey(event);
    if (_quickSubtitleUp(event)) return KeyEventResult.handled;
    if (event is! KeyDownEvent) return KeyEventResult.handled;
    if (select && _skipPromptAsks) {
      _skipCurrentSegment();
    } else if (select && _tvReturnTo != null) {
      _tvReturnToPlace();
    } else if (select && !_waitsForPicture) {
      _tvPauseOrPlayOn();
    } else {
      _openOnControls();
    }
    return KeyEventResult.handled;
  }

  /// Pauses under the controls, or plays on without them.
  void _tvPauseOrPlayOn() {
    final playsOn = !_state.isPlaying;
    _togglePlayPause();
    playsOn ? _tvHideControls() : _openOnControls();
  }

  void _tvPressFocused() {
    _tvSyncControls();
    switch (_tvControls.part) {
      case TvControlsPart.timeline:
        _tvControls.picking ? _tvLandPick() : _tvBeginPick();
      case TvControlsPart.buttons:
        _tvPress(_tvControls.button);
      case TvControlsPart.corner:
        _tvPressCorner();
      case TvControlsPart.rows:
        final row = _tvControls.rowInView!;
        final card = _tvControls.cardOf(row);
        switch (row) {
          case TvControlsRow.chapters:
            _tvPlayChapter(card);
          case TvControlsRow.episodes:
            unawaited(_tvPlayEpisode(_tvUpcoming[card]));
          case TvControlsRow.onDeck:
            _tvPlayOnDeck(_onDeck[card]);
          case TvControlsRow.info:
            unawaited(_openTvMenu(TvPlayerMenu.info));
        }
    }
  }

  void _tvPress(TvControlsButton button) {
    switch (button) {
      case TvControlsButton.playPause:
        _tvPauseOrPlayOn();
      case TvControlsButton.returnToTitle:
        unawaited(_tvReturnToTitle());
      default:
        unawaited(_openTvMenu(_tvMenuOf(button)!));
    }
  }

  void _tvPressCorner() =>
      _isSkipSegmentButtonVisible ? _skipCurrentSegment() : _tvReturnToPlace();

  /// Skips by the seek interval. Over the bare picture only the timeline
  /// shows for it.
  void _tvSkip(int direction) {
    final ms = direction < 0
        ? -_prefs.get(UserPreferences.skipBackLength)
        : _prefs.get(UserPreferences.skipForwardLength);
    if (_tvControls.picking) return _tvNudgePick(ms);
    _seekRelative(ms, showControls: _controlsVisible);
    _tvScrubTick.value++;
    if (!_controlsVisible) _tvPeek();
  }

  // ---------------------------------------------------------------------------
  // Picking a place
  // ---------------------------------------------------------------------------

  /// OK on the timeline pauses, and Left and Right then move the place to
  /// jump to.
  void _tvBeginPick() {
    if (_state.duration <= Duration.zero) return;
    final start = _scrubBasePosition;
    _suppressSeekPrompts();
    _beginScrub();
    // Scrubbing pauses only for its preview pictures. A pick always does.
    if (!_isPausedScrubActive) {
      _isPausedScrubActive = true;
      if (!_wasPlayingBeforeScrubPause && !_state.isPaused) {
        _wasPlayingBeforeScrubPause = true;
        _manager.pause();
      }
    }
    _hideTimer?.cancel();
    _refresh(() {
      _pendingScrubSeekTarget = start;
      _isSeeking = true;
      _seekValue = start.inMilliseconds.toDouble();
    });
    _tvControls.picking = true;
  }

  void _tvNudgePick(int ms) {
    final target = _pendingScrubSeekTarget;
    if (target == null) return;
    final to = Duration(
      milliseconds: (target.inMilliseconds + ms).clamp(
        0,
        _state.duration.inMilliseconds,
      ),
    );
    _pendingScrubSeekTarget = to;
    _seekValue = to.inMilliseconds.toDouble();
    _prefetchTrickplayDirectional(to, forward: ms > 0);
    _tvScrubTick.value++;
  }

  /// Jumps to the place picked, and plays on if it was playing.
  void _tvLandPick() {
    final from = _transportPosition;
    final to = _pendingScrubSeekTarget;
    _suppressSeekPrompts();
    _commitPendingScrub();
    _showControls();
    if (to != null) _tvOfferReturn(from, to);
  }
}
