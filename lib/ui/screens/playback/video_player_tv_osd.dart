part of 'video_player_screen.dart';

/// The Android TV controls in BK's layout: the title, timeline and transport
/// at the bottom, Audio, Subtitles and Playback menus above the timeline,
/// Info at the top. Other platforms keep the EmbX overlay.
extension _TvPlayerOsd on _VideoPlayerScreenState {
  static const _sleepPresets = [15, 30, 45, 60, 90];
  bool get _tvMenuOpen => _tvOpenMenu != null;

  bool get _tvControlMenuOpen =>
      _tvOpenMenu != null && _tvOpenMenu != TvPlayerMenu.info;

  // ---------------------------------------------------------------------------
  // Layout
  // ---------------------------------------------------------------------------

  /// The controls while they're up. Hidden under Info, which stands in for
  /// them at the top of the screen.
  Widget _buildTvOsd(BuildContext context) {
    _scheduleOverlayMeasurement();
    final menuOpen = _tvControlMenuOpen;
    final (eyebrow, title) = _tvTitleLines();
    return Stack(
      children: [
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: TvPlayerChrome.scrimHeight,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.56, 1],
                  colors: [
                    Colors.transparent,
                    Color(0x8C000000),
                    Color(0xDB000000),
                  ],
                ),
              ),
            ),
          ),
        ),
        // The server's preview rides just above the bar, over the title,
        // so it comes and goes without moving anything.
        Positioned(
          left: TvPlayerChrome.sideInset,
          right: TvPlayerChrome.sideInset,
          bottom: (_bottomOverlayHeight ?? _tvTimelineBlockHeight) + 6,
          child: IgnorePointer(
            child: ListenableBuilder(
              listenable: _tvScrubTick,
              builder: (context, _) => _buildTrickplaySeekPreview(),
            ),
          ),
        ),
        Positioned(
          left: TvPlayerChrome.sideInset,
          right: TvPlayerChrome.sideInset,
          bottom: 0,
          child: ExcludeFocus(
            excluding: menuOpen,
            child: Column(
              key: _tvControlsKey,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title.isNotEmpty)
                  Padding(
                    // A menu at the right keeps the title clear of it.
                    padding: EdgeInsets.only(
                      right: menuOpen ? TvPlayerChrome.pickerWidth + 19 : 0,
                      bottom: TvPlayerChrome.rowGap,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (eyebrow != null)
                          Text(
                            eyebrow.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TvPlayerType.titleEyebrow,
                          ),
                        const SizedBox(height: 5),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TvPlayerType.title,
                        ),
                      ],
                    ),
                  ),
                // Measured, so the Skip button and the preview sit just
                // above the timeline.
                _keepsClicks(Padding(
                  key: _bottomOverlayKey,
                  padding: const EdgeInsets.only(
                    bottom: TvPlayerChrome.bottomInset,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildTvTimeline(),
                      const SizedBox(height: TvPlayerChrome.rowGap),
                      _buildTvTransportRow(),
                    ],
                  ),
                )),
              ],
            ),
          ),
        ),
        if (PlatformDetection.isPc)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: PcPlayerBack(
              label: AppLocalizations.of(context).back,
              onPressed: () => unawaited(_exitPlayback()),
            ),
          ),
        // BK's skip chip, centred above the title so it clears it at any
        // title width.
        Positioned(
          left: TvPlayerChrome.sideInset,
          right: TvPlayerChrome.sideInset,
          bottom: 271,
          child: IgnorePointer(
            child: Center(
              child: ValueListenableBuilder<TvSkipChipState?>(
                valueListenable: _tvSkipChip,
                builder: (context, chip, _) => chip == null
                    ? const SizedBox.shrink()
                    : TvSkipChip(state: chip),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// A click between the buttons in a window on Windows does nothing, rather
  /// than pausing the video behind them.
  Widget _keepsClicks(Widget child) => PlatformDetection.isPc
      ? GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: child,
        )
      : child;

  /// The timeline, its clock row and the transport, with the bottom inset,
  /// until the first layout measures them.
  static const _tvTimelineBlockHeight =
      TvPlayerChrome.timelineHeight +
      TvPlayerChrome.timelineClockGap +
      19 +
      TvPlayerChrome.rowGap +
      TvPlayerChrome.buttonSize +
      TvPlayerChrome.bottomInset;

  /// "SEVERANCE · S2:E4" over an episode's own title, "MOVIE · 2026" over a
  /// film's.
  (String?, String) _tvTitleLines() {
    final item = _queue.currentItem;
    Map<String, dynamic>? raw;
    if (item is AggregatedItem) {
      raw = item.rawData;
    } else if (item is Map) {
      raw = item.cast<String, dynamic>();
    } else if (item is String) {
      raw = _manager.currentOfflineMetadata;
    }
    if (raw == null) return (null, '');
    final title = (raw['Name'] as String?)?.trim() ?? '';
    final series = (raw['SeriesName'] as String?)?.trim();
    if (series != null && series.isNotEmpty) {
      final season = raw['ParentIndexNumber'];
      final episode = raw['IndexNumber'];
      final code = season is int && episode is int ? 'S$season:E$episode' : null;
      return ([series, ?code].join(' · '), title);
    }
    final year = raw['ProductionYear'];
    final kind = raw['Type'] == 'Movie' ? 'Movie' : null;
    final eyebrow = [?kind, if (year is int) '$year'].join(' · ');
    return (eyebrow.isEmpty ? null : eyebrow, title);
  }

  /// The timeline and its clock row. Duration and buffer arrive with each
  /// position push, so one stream drives the bar; the clock tick keeps
  /// "Ends at" current and the scrub tick moves a held seek without
  /// rebuilding the player.
  Widget _buildTvTimeline() {
    return ListenableBuilder(
      listenable: Listenable.merge([_clockTick, _tvScrubTick]),
      builder: (context, _) => StreamBuilder<Duration>(
        stream: _state.positionStream,
        initialData: _state.position,
        builder: (context, snap) {
          final live = _castOwnsTransport
              ? _transportPosition
              : snap.data ?? Duration.zero;
          final duration = _state.duration;
          final durationMs = math.max(duration.inMilliseconds, 1);
          final scrubbing = _isSeeking;
          final shown = scrubbing
              ? Duration(milliseconds: _seekValue.round())
              : live;
          final played = (shown.inMilliseconds / durationMs).clamp(0.0, 1.0);
          final buffered = (_state.buffer.inMilliseconds / durationMs).clamp(
            0.0,
            1.0,
          );
          final remaining = duration - shown;
          final endsAt = formatPlaybackEndsAt(
            context,
            position: shown,
            duration: duration,
            use24Hour: _prefs.get(UserPreferences.use24HourClock),
            playbackSpeed: _state.playbackSpeed,
          );
          final focused = _seekbarFocused;
          final bar = TvTimelineBar(
            played: played,
            buffered: buffered,
            chapters: [
              for (final ms in chapterMarkerPositions(
                _chapters,
                duration.inMilliseconds,
              ))
                ms / durationMs,
            ],
            bands: _tvTimelineBands(durationMs),
            focused: focused,
            scrubbing: scrubbing,
            seekRate: _tvSeekRate,
            rainbow: _prefs.get(UserPreferences.rainbowProgressBar),
            byMouse: PlatformDetection.isPc,
            pointedAt: _pcPointedAt(duration),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Focus(
                focusNode: _tvSeekbarFocus,
                onKeyEvent: _onTvTimelineKey,
                child: PlatformDetection.isPc
                    ? _pcTimeline(duration, bar)
                    : bar,
              ),
              const SizedBox(height: TvPlayerChrome.timelineClockGap),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatPlaybackDuration(shown),
                      style: TvPlayerType.time,
                    ),
                  ),
                  Text(
                    [
                      if (duration > Duration.zero)
                        '−${formatPlaybackDuration(remaining)}',
                      if (endsAt.isNotEmpty) endsAt,
                    ].join(' · '),
                    style: TvPlayerType.time.copyWith(
                      color: TvPlayerChrome.graphite,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  List<TvTimelineBand> _tvTimelineBands(int durationMs) => [
    for (final segment in _segmentService.segments)
      if (_tvBandColor(segment.type) case final color?)
        (
          start: segment.start.inMilliseconds / durationMs,
          end: segment.end.inMilliseconds / durationMs,
          color: color,
        ),
  ];

  Color? _tvBandColor(MediaSegmentType type) => switch (type) {
    MediaSegmentType.intro => TvTimelineBandColors.intro,
    MediaSegmentType.recap => TvTimelineBandColors.recap,
    MediaSegmentType.outro => TvTimelineBandColors.credits,
    MediaSegmentType.preview => TvTimelineBandColors.preview,
    _ => null,
  };

  /// The menus this title offers, in BK's order. Audio needs another track
  /// or a delay to set; Subtitles needs a track or a way to find one.
  List<TvPlayerMenu> _tvMenus() => [
    if (_currentPlaybackMediaStreams().where((s) => s['Type'] == 'Audio').length >
            1 ||
        TrackPicker.currentDelay(_manager, audio: true) != null)
      TvPlayerMenu.audio,
    if (_hasSubtitleChoices) TvPlayerMenu.subtitles,
    TvPlayerMenu.playback,
  ];

  FocusNode _tvMenuButtonFocus(TvPlayerMenu menu) => _tvMenuButtons.putIfAbsent(
    menu,
    () => FocusNode(debugLabel: 'video_player_tv_menu_${menu.name}'),
  );

  /// Skip back, play and skip forward on the left; Up Next, the menus and
  /// Close on the right. Left and Right walk the row in order and stop at
  /// its ends; Up goes back to the timeline.
  Widget _buildTvTransportRow() {
    final menus = _tvMenus();
    final upNext = !_showNextUp && _nextUpCandidate() != null;
    final skipBack = _prefs.get(UserPreferences.skipBackLength);
    final skipForward = _prefs.get(UserPreferences.skipForwardLength);
    final order = <FocusNode>[
      _tvTransportFirstFocus,
      _primaryPlayFocus,
      _tvSkipForwardFocus,
      if (upNext) _tvUpNextFocus,
      for (final menu in menus) _tvMenuButtonFocus(menu),
      if (PlatformDetection.isPc) _pcFullscreenFocus,
      _tvSecondaryLastFocus,
    ];
    return Focus(
      skipTraversal: true,
      canRequestFocus: false,
      onKeyEvent: (node, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.arrowUp) {
          _tvSeekbarFocus.requestFocus();
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowDown) return KeyEventResult.handled;
        if (key != LogicalKeyboardKey.arrowLeft &&
            key != LogicalKeyboardKey.arrowRight) {
          return KeyEventResult.ignored;
        }
        final at = order.indexWhere((n) => n.hasFocus);
        if (at < 0) return KeyEventResult.ignored;
        final next = at + (key == LogicalKeyboardKey.arrowLeft ? -1 : 1);
        if (next >= 0 && next < order.length) {
          _tvMenuRequest++;
          order[next].requestFocus();
          // Moving onto a menu's button opens it.
          final menu = menus
              .where((m) => _tvMenuButtonFocus(m) == order[next])
              .firstOrNull;
          if (menu != null && event is KeyDownEvent) {
            unawaited(_openTvMenu(menu));
          }
        }
        return KeyEventResult.handled;
      },
      child: Row(
        children: [
          TvTransportButton(
            focusNode: _tvTransportFirstFocus,
            glyph: (color, size) => Icon(
              seekBackIcon(skipBack),
              color: color,
              size: size,
            ),
            semanticLabel: AppLocalizations.of(context).playerTooltipSeekBack,
            onPressed: () => _seekRelative(-skipBack),
            onPointed: _pointAtButton,
          ),
          const SizedBox(width: TvPlayerChrome.buttonGap),
          StreamBuilder<bool>(
            stream: _state.playingStream,
            initialData: _state.isPlaying,
            builder: (context, _) {
              final playing = _isPlayingShown;
              TvTransportButton button({bool restsLit = false}) =>
                  TvTransportButton(
                    focusNode: _primaryPlayFocus,
                    primary: true,
                    icon: playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    semanticLabel: playing
                        ? AppLocalizations.of(context).pause
                        : AppLocalizations.of(context).play,
                    onPressed: () {
                      _togglePlayPause();
                      _showControls();
                    },
                    restsLit: restsLit,
                    onPointed: _pointAtButton,
                  );
              if (!PlatformDetection.isPc) return button();
              return ValueListenableBuilder<bool>(
                valueListenable: _pcOverButton,
                builder: (_, over, _) =>
                    button(restsLit: !over && !_tvControlMenuOpen),
              );
            },
          ),
          const SizedBox(width: TvPlayerChrome.buttonGap),
          TvTransportButton(
            focusNode: _tvSkipForwardFocus,
            glyph: (color, size) => Icon(
              seekForwardIcon(skipForward),
              color: color,
              size: size,
            ),
            semanticLabel: AppLocalizations.of(
              context,
            ).playerTooltipSeekForward,
            onPressed: () => _seekRelative(skipForward),
            onPointed: _pointAtButton,
          ),
          if (PlatformDetection.isPc) _pcVolume(context),
          const Spacer(),
          if (upNext) ...[
            TvTransportButton(
              focusNode: _tvUpNextFocus,
              icon: Icons.skip_next_rounded,
              semanticLabel: AppLocalizations.of(context).upNext,
              onPressed: () => _presentNextUpOverlay(manual: true),
              onPointed: _pointAtButton,
            ),
            const SizedBox(width: TvPlayerChrome.buttonGap),
          ],
          for (final menu in menus) ...[
            TvTransportButton(
              key: ValueKey(menu),
              focusNode: _tvMenuButtonFocus(menu),
              icon: _tvMenuIcon(menu),
              label: _tvMenuLabel(menu),
              isOpen: _tvOpenMenu == menu,
              onPressed: PlatformDetection.isPc && _tvOpenMenu == menu
                  ? _closeTvMenu
                  : () => unawaited(_openTvMenu(menu)),
              onPointed: _pointAtButton,
            ),
            const SizedBox(width: TvPlayerChrome.buttonGap),
          ],
          if (PlatformDetection.isPc) _pcFullscreen(context),
          TvTransportButton(
            focusNode: _tvSecondaryLastFocus,
            icon: Icons.close_rounded,
            semanticLabel: AppLocalizations.of(context).close,
            onPressed: _exitPlayback,
            onPointed: _pointAtButton,
          ),
        ],
      ),
    );
  }

  IconData _tvMenuIcon(TvPlayerMenu menu) => switch (menu) {
    TvPlayerMenu.audio => Icons.volume_up_rounded,
    TvPlayerMenu.subtitles => Icons.subtitles_rounded,
    TvPlayerMenu.playback => Icons.tune_rounded,
    TvPlayerMenu.info => Icons.info_rounded,
  };

  String _tvMenuLabel(TvPlayerMenu menu) {
    final l10n = AppLocalizations.of(context);
    return switch (menu) {
      TvPlayerMenu.audio => l10n.audio,
      TvPlayerMenu.subtitles => l10n.subtitles,
      TvPlayerMenu.playback => l10n.playback,
      TvPlayerMenu.info => 'Info',
    };
  }

  /// The open menu, or Info. Info shows whether or not the controls are up.
  Widget? _buildTvMenuLayer() {
    final menu = _tvOpenMenu;
    if (menu == null) return null;
    if (menu == TvPlayerMenu.info) {
      return TvPlayerInfoPanel(
        info: _tvInfo(),
        onClose: _closeTvMenu,
      );
    }
    if (!_controlsVisible) return null;
    return TvPlayerMenuPanel(
      controller: _tvMenu,
      menuLabel: _tvMenuLabel(menu),
      onClose: _closeTvMenu,
      onSide: _newTvControls ? (_) {} : _tvSideMenu,
      left: _newTvControls ? _tvMenuLeft : null,
    );
  }

  /// Left and Right from an open menu: the one beside it, or back to the
  /// buttons before the first.
  void _tvSideMenu(int direction) {
    final menus = _tvMenus();
    final open = _tvOpenMenu;
    final next = open == null ? -1 : menus.indexOf(open) + direction;
    if (next >= menus.length) return;
    if (next >= 0) {
      unawaited(_openTvMenu(menus[next]));
      return;
    }
    _closeTvMenu();
    if (PlatformDetection.isPc) return;
    final beforeMenus = !_showNextUp && _nextUpCandidate() != null
        ? _tvUpNextFocus
        : _tvSkipForwardFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) beforeMenus.requestFocus();
    });
  }

  // ---------------------------------------------------------------------------
  // Opening and closing
  // ---------------------------------------------------------------------------

  Future<void> _openTvMenu(TvPlayerMenu menu) async {
    if (_isCurrentPreroll || _kidsMode) return;
    // A later move overtakes a menu still reading its tracks.
    final request = ++_tvMenuRequest;
    if (menu != TvPlayerMenu.info) {
      _tvMenuOpening = request;
      try {
        if (_newTvControls) await _tvAnchorMenu(menu);
        if (!mounted) return;
        // The track lists are read once per opening, so the menu is complete
        // the moment it shows.
        final l10n = AppLocalizations.of(context);
        if (menu == TvPlayerMenu.audio) {
          _tvAudioChoices = await TrackChoices.load(
            _manager,
            l10n,
            audio: true,
          );
        } else if (menu == TvPlayerMenu.subtitles) {
          _tvSubtitleChoices = await TrackChoices.load(
            _manager,
            l10n,
            audio: false,
          );
        }
      } finally {
        if (_tvMenuOpening == request) _tvMenuOpening = null;
      }
      if (!mounted || request != _tvMenuRequest) return;
    }
    _hideTimer?.cancel();
    _refresh(() {
      _tvOpenMenu = menu;
      if (menu != TvPlayerMenu.info) _controlsVisible = true;
    });
    if (menu != TvPlayerMenu.info) {
      _tvMenu.open(_phoneOsd ? _phoneRootPage(menu) : _tvRootPage(menu));
    }
  }

  /// Closes the open menu. Focus goes back to the button that opened it, to
  /// the timeline when that button is gone, or to the player when Info
  /// closes over hidden controls.
  void _closeTvMenu() {
    final menu = _tvOpenMenu;
    if (menu == null) return;
    _tvMenuRequest++;
    _tvMenu.close();
    _refresh(() => _tvOpenMenu = null);
    if (!_controlsVisible) {
      _overlayFocus.requestFocus();
      return;
    }
    _scheduleHide();
    if (_phoneOsd) return;
    if (PlatformDetection.isPc) return _focusPcPlayer();
    if (_newTvControls) return _overlayFocus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controlsVisible || _tvMenuOpen) return;
      final button = _tvMenuButtons[menu];
      if (menu != TvPlayerMenu.info && button?.context != null) {
        button!.requestFocus();
      } else {
        _tvSeekbarFocus.requestFocus();
      }
    });
  }

  /// Back while a menu or a held seek is up: steps out one level. True when
  /// it had something to do.
  bool _tvBack() {
    if (_tvSeekRate != 0) {
      _tvCancelScan();
      return true;
    }
    if (_tvControls.picking) {
      _dropScrubSession(resume: true);
      _scheduleHide();
      return true;
    }
    final menu = _tvOpenMenu;
    if (menu == null) return false;
    if (menu == TvPlayerMenu.info || !_tvMenu.back()) {
      _closeTvMenu();
    }
    return true;
  }

  /// Runs [action] once the menu has closed, for a row whose work opens a
  /// dialog of its own.
  void _tvAfterClose(void Function() action) {
    _closeTvMenu();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) action();
    });
  }

  // ---------------------------------------------------------------------------
  // Menus
  // ---------------------------------------------------------------------------

  TvMenuPageBuilder _tvRootPage(TvPlayerMenu menu) => switch (menu) {
    TvPlayerMenu.audio => _tvAudioPage,
    TvPlayerMenu.subtitles => _tvSubtitlesPage,
    TvPlayerMenu.playback => _tvPlaybackPage,
    TvPlayerMenu.info => () => const [],
  };

  List<TvMenuSection> _tvAudioPage() {
    final l10n = AppLocalizations.of(context);
    final choices = _tvAudioChoices;
    final delay = TrackPicker.currentDelay(_manager, audio: true);
    return [
      if (choices != null && choices.options.isNotEmpty)
        TvMenuSection(
          header: l10n.audio,
          items: [
            for (final (i, option) in choices.options.indexed)
              TvMenuItem(
                label: option.label,
                checked: i == choices.selectedIndex,
                chevron: false,
                onSelect: () {
                  final index = choices.streamIndexFor(i);
                  _closeTvMenu();
                  if (index == null || i == choices.selectedIndex) return;
                  unawaited(
                    _runSinglePlayerMutation(
                      'audio_$index',
                      () => _manager.changeAudioTrack(index),
                    ),
                  );
                },
              ),
          ],
        ),
      TvMenuSection(
        header: 'Timing',
        items: [_tvAudioDelayItem(l10n, delay)],
      ),
    ];
  }

  TvMenuItem _tvAudioDelayItem(AppLocalizations l10n, double? delay) =>
      TvMenuItem(
        label: l10n.audioDelay,
        value: delay == null
            ? 'Unavailable'
            : TrackPicker.formatDelay(l10n, delay),
        enabled: delay != null,
        onSelect: () => unawaited(_tvOpenDelay(audio: true)),
      );

  /// Keeps the menu up while the delay box gets ready (the subtitle lines
  /// can take a moment), then swaps the menu for the box in one step, focus
  /// inside it. Closing the box returns focus to the button that opened the
  /// menu.
  Future<void> _tvOpenDelay({required bool audio}) async {
    final menu = _tvOpenMenu;
    if (menu == null) return;
    final show = await TrackPicker.prepareDelay(
      context,
      manager: _manager,
      audio: audio,
      clientFor: _clientForItem,
      useRootNavigator: false,
      onDelayOpenChanged: _onTvDelayOpenChanged,
    );
    if (show == null || !mounted || _tvOpenMenu != menu) return;
    final button = _tvMenuButtons[menu];
    _tvMenu.close();
    _refresh(() => _tvOpenMenu = null);
    unawaited(
      show(
        restoreFocusTo: _newTvControls
            ? _overlayFocus
            : button?.context == null || PlatformDetection.isPc
            ? null
            : button,
      ),
    );
  }

  /// The controls step aside while a delay bar is open, so nothing sits
  /// under it, and come back when it closes.
  void _onTvDelayOpenChanged(bool open) {
    if (!mounted) return;
    _refresh(() => _delayOpen = open);
    if (!open && _controlsVisible) _scheduleHide();
  }

  List<TvMenuSection> _tvSubtitlesPage() {
    final l10n = AppLocalizations.of(context);
    final choices = _tvSubtitleChoices;
    final hasTracks = choices != null && choices.options.length > 1;
    final item = _queue.currentItem;
    final canSearch =
        item is AggregatedItem && TrackPicker.canDownloadRemoteSubtitles(item);
    final delay = TrackPicker.currentDelay(_manager, audio: false);
    final subtitlesOn = (_manager.subtitleStreamIndex ?? -1) >= 0;
    final selected = choices?.selectedIndex;
    final currentLabel = choices == null || selected == null
        ? l10n.off
        : choices.options[selected].label;
    final system = _prefs.get(UserPreferences.subtitlesUseSystemStyle);
    return [
      if (hasTracks)
        TvMenuSection(
          header: 'Tracks',
          items: [
            TvMenuItem(
              label: l10n.subtitles,
              value: currentLabel,
              onSelect: () => _tvMenu.push(_tvSubtitleTracksPage),
            ),
          ],
        ),
      if (canSearch)
        TvMenuSection(
          header: 'Find more',
          items: [
            _tvSearchSubtitlesItem(),
          ],
        ),
      if (hasTracks)
        TvMenuSection(
          header: 'Timing',
          items: [
            TvMenuItem(
              label: 'Delay',
              value: delay == null || !subtitlesOn
                  ? 'Unavailable'
                  : TrackPicker.formatDelay(l10n, delay),
              enabled: delay != null && subtitlesOn,
              onSelect: () => unawaited(_tvOpenDelay(audio: false)),
            ),
          ],
        ),
      if (hasTracks && !system)
        TvMenuSection(
          header: 'Style',
          items: [
            TvMenuItem(
              label: 'Appearance',
              value: _tvAppearanceSummary(),
              onSelect: () => _tvMenu.push(_tvAppearancePage),
            ),
          ],
        ),
    ];
  }

  TvMenuItem _tvSearchSubtitlesItem() => TvMenuItem(
    label: 'Search online',
    icon: Icons.search_rounded,
    onSelect: () => _tvAfterClose(
      () => unawaited(
        TrackPicker.openRemoteSubtitleSearch(
          context,
          manager: _manager,
          clientFor: _clientForItem,
          runMutation: _runSinglePlayerMutation,
          onSubtitlesChanged: () {
            if (mounted) _syncSubtitleActive();
          },
        ),
      ),
    ),
  );

  List<TvMenuSection> _tvSubtitleTracksPage() {
    final l10n = AppLocalizations.of(context);
    final choices = _tvSubtitleChoices;
    if (choices == null) return const [];
    return [
      TvMenuSection(
        header: '${l10n.subtitles} · ${choices.options.length - 1}',
        items: [
          for (final (i, option) in choices.options.indexed)
            TvMenuItem(
              label: option.label,
              checked: i == choices.selectedIndex,
              chevron: false,
              onSelect: () {
                final index = choices.streamIndexFor(i);
                _closeTvMenu();
                if (index == null || i == choices.selectedIndex) return;
                unawaited(() async {
                  await _runSinglePlayerMutation(
                    index == -1 ? 'subtitles_off' : 'subtitle_$index',
                    index == -1
                        ? _manager.disableSubtitles
                        : () => _manager.changeSubtitleTrack(index),
                  );
                  if (mounted) _syncSubtitleActive();
                }());
              },
            ),
        ],
      ),
    ];
  }

  /// The subtitle look this playback uses: the HDR set when HDR subtitles are
  /// kept apart and HDR is on screen.
  SubtitleAppearanceKeys get _tvSubtitleKeys {
    final hdr =
        _prefs.get(UserPreferences.subtitlesHdrSeparate) &&
        isHdrOnScreen(_manager.currentResolution);
    return hdr ? SubtitleAppearanceKeys.hdr : SubtitleAppearanceKeys.standard;
  }

  String _tvAppearanceSummary() {
    final keys = _tvSubtitleKeys;
    final size =
        SubtitleAppearanceOptions.sizes[SubtitleAppearanceOptions.nearest(
          [for (final (s, _) in SubtitleAppearanceOptions.sizes) s],
          _prefs.get(keys.textSize),
        )].$2;
    final colorAt = SubtitleAppearanceOptions.colorIndex(
      SubtitleAppearanceOptions.fontColors,
      _prefs.get(keys.textColor),
    );
    return [
      size,
      if (colorAt >= 0) SubtitleAppearanceOptions.fontColors[colorAt].$2,
    ].join(' · ');
  }

  /// BK's subtitle Appearance page. A choice here goes back to the page, so
  /// several can be set in a row while the subtitles show the result.
  List<TvMenuSection> _tvAppearancePage() {
    final keys = _tvSubtitleKeys;
    final textColor = _prefs.get(keys.textColor);
    final boxColor = _prefs.get(keys.backgroundColor);
    final stroke = _prefs.get(UserPreferences.subtitlesStrokeWidth);
    final background = keys.background(_prefs);
    final range = subtitleDynamicRange(_manager.currentResolution);
    const brightnessSteps = SubtitleAppearanceOptions.brightnessSteps;
    final brightness = _prefs.get(range.brightness);
    final sizes = SubtitleAppearanceOptions.sizes;
    final positions = SubtitleAppearanceOptions.positions;
    final opacities = SubtitleAppearanceOptions.opacities;
    final sizeAt = SubtitleAppearanceOptions.nearest([
      for (final (s, _) in sizes) s,
    ], _prefs.get(keys.textSize));
    final positionAt = SubtitleAppearanceOptions.nearest([
      for (final (p, _) in positions) p,
    ], _prefs.get(keys.offsetPosition));
    final textOpacityAt = SubtitleAppearanceOptions.nearest(
      opacities,
      SubtitleAppearanceOptions.alphaPercent(textColor),
    );
    final boxOpacityAt = SubtitleAppearanceOptions.nearest(
      opacities,
      SubtitleAppearanceOptions.alphaPercent(boxColor),
    );

    TvMenuItem picker(
      String label,
      String value,
      List<TvMenuOption> options,
      int? selected,
      Future<void> Function(int index) onChosen, {
      Color? swatch,
    }) => TvMenuItem(
      label: label,
      value: value,
      swatch: swatch,
      onSelect: () => _tvMenu.pushPicker(
        TvMenuPicker(
          title: label,
          options: options,
          selected: selected,
          closesMenu: false,
          onChosen: onChosen,
        ),
      ),
    );

    TvMenuItem colorRow(
      String label,
      List<(Color, String)> palette,
      Preference<int> preference,
    ) {
      final at = SubtitleAppearanceOptions.colorIndex(
        palette,
        _prefs.get(preference),
      );
      return picker(
        label,
        at >= 0 ? palette[at].$2 : 'Custom',
        [for (final (color, name) in palette) TvMenuOption(name, swatch: color)],
        at >= 0 ? at : null,
        (i) => SubtitleAppearanceKeys.setColor(
          _prefs,
          preference,
          palette[i].$1,
        ),
        swatch: Color(_prefs.get(preference) | 0xFF000000),
      );
    }

    List<TvMenuOption> opacityOptions() => [
      for (final p in opacities) TvMenuOption('$p%'),
    ];

    return [
      TvMenuSection(
        header: 'Appearance',
        items: [
          picker(
            'Size',
            sizes[sizeAt].$2,
            [for (final (_, name) in sizes) TvMenuOption(name)],
            sizeAt,
            (i) => setPrimarySubtitleSize(_manager, _prefs, sizes[i].$1),
          ),
          colorRow(
            'Font Color',
            SubtitleAppearanceOptions.fontColors,
            keys.textColor,
          ),
          picker(
            'Text Opacity',
            '${opacities[textOpacityAt]}%',
            opacityOptions(),
            textOpacityAt,
            (i) => _prefs.set(
              keys.textColor,
              SubtitleAppearanceOptions.withAlphaPercent(
                _prefs.get(keys.textColor),
                opacities[i],
              ),
            ),
          ),
          picker(
            'Background',
            background.label,
            [
              for (final style in SubtitleBackgroundStyle.values)
                TvMenuOption(style.label),
            ],
            background.index,
            (i) => keys.setBackground(
              _prefs,
              SubtitleBackgroundStyle.values[i],
            ),
          ),
          if (background == SubtitleBackgroundStyle.box) ...[
            picker(
              'Background Opacity',
              '${opacities[boxOpacityAt]}%',
              opacityOptions(),
              boxOpacityAt,
              (i) => _prefs.set(
                keys.backgroundColor,
                SubtitleAppearanceOptions.withAlphaPercent(
                  _prefs.get(keys.backgroundColor),
                  opacities[i],
                ),
              ),
            ),
            colorRow(
              'Background Color',
              SubtitleAppearanceOptions.backgroundColors,
              keys.backgroundColor,
            ),
          ],
          if (background == SubtitleBackgroundStyle.box ||
              background == SubtitleBackgroundStyle.shadow)
            TvMenuItem(
              label: 'Text Outline',
              value: stroke > 0 ? 'On' : 'Off',
              chevron: false,
              onSelect: () async {
                await _prefs.set(
                  UserPreferences.subtitlesStrokeWidth,
                  stroke > 0 ? 0 : 100,
                );
                _refresh(() {});
              },
            ),
          if (stroke > 0)
            colorRow(
              'Outline Color',
              SubtitleAppearanceOptions.outlineColors,
              keys.strokeColor,
            ),
          picker(
            'Position',
            positions[positionAt].$2,
            [for (final (_, name) in positions) TvMenuOption(name)],
            positionAt,
            (i) => setPrimarySubtitleAppearance(
              _manager,
              _prefs,
              verticalOffset: positions[i].$1,
            ),
          ),
          picker(
            range.label,
            '$brightness%',
            [for (final p in brightnessSteps) TvMenuOption('$p%')],
            SubtitleAppearanceOptions.nearest(brightnessSteps, brightness),
            (i) => _prefs.set(range.brightness, brightnessSteps[i]),
          ),
        ],
      ),
    ];
  }

  /// The Version row: the copies of the title, such as its 4K and HD
  /// libraries. Absent until the lookup finds a second copy, so a title with
  /// one never shows it.
  TvMenuItem? _tvVersionItem(AppLocalizations l10n) {
    final item = _queue.currentItem;
    final versions = _playVersions;
    if (item is! AggregatedItem || versions.length < 2) return null;
    final playingSource = _manager.currentResolution?.mediaSourceId;
    final playing = versions.indexWhere(
      (v) => v.isPlaying(item.id, playingSource),
    );
    return TvMenuItem(
      label: l10n.version,
      value: playing < 0 ? null : versions[playing].headline.split(' · ').first,
      onSelect: () => _tvMenu.pushPicker(
        TvMenuPicker(
          title: l10n.version,
          options: [
            for (final v in versions)
              TvMenuOption(v.headline, detail: v.detail),
          ],
          selected: playing < 0 ? null : playing,
          onChosen: (i) {
            if (i != playing) unawaited(_switchVersion(versions[i]));
          },
        ),
      ),
    );
  }

  List<TvMenuSection> _tvPlaybackPage({bool withEpisodes = true}) {
    final l10n = AppLocalizations.of(context);
    final item = _queue.currentItem;
    // The new controls have a row for them, and no Audio button for one track.
    final hasChapters =
        !_newTvControls &&
        item is AggregatedItem &&
        _playingChapters(item).isNotEmpty;
    final audioDelay = _newTvControls && _tvAudioTracks < 2
        ? TrackPicker.currentDelay(_manager, audio: true)
        : null;
    final hasEpisodes = withEpisodes && _canBrowseEpisodes(item);
    final cap = _manager.maxBitrateOverrideMbps;
    final sleep = GetIt.instance<SleepTimerController>();
    final intro = _tvSegmentAction(MediaSegmentType.intro);
    final autoplay = _prefs.get(UserPreferences.autoplayNextEpisode);
    final isEpisode = item is AggregatedItem && item.type == 'Episode';
    final crop = _activeBackend?.letterboxCropper;
    String speedLabel(double speed) =>
        (speed - 1).abs() < 0.001 ? 'Normal' : '${speed}x';
    String sleepLabel(int minutes) => minutes >= 60
        ? (minutes % 60 == 0
              ? '${minutes ~/ 60} h'
              : '${minutes ~/ 60} h ${minutes % 60} min')
        : '$minutes min';

    return [
      if (hasChapters || hasEpisodes)
        TvMenuSection(
          items: [
            if (hasChapters)
              TvMenuItem(
                label: l10n.chapters,
                icon: Icons.view_carousel_rounded,
                onSelect: () => _tvAfterClose(_showChapters),
              ),
            if (hasEpisodes)
              TvMenuItem(
                label: l10n.episodes,
                icon: Icons.video_library_outlined,
                onSelect: () => _tvAfterClose(_showEpisodes),
              ),
          ],
        ),
      TvMenuSection(
        header: 'Video',
        items: [
          ?_tvVersionItem(l10n),
          TvMenuItem(
            label: l10n.quality,
            value: cap == null
                ? l10n.auto
                : [
                    ?qualityCaps.where((q) => q.$2 == cap).firstOrNull?.$1,
                    l10n.bitrateValueMbps(cap),
                  ].join(' · '),
            onSelect: () => _tvMenu.pushPicker(
              TvMenuPicker(
                title: l10n.quality,
                options: [
                  TvMenuOption(l10n.auto),
                  for (final (label, mbps) in qualityCaps)
                    TvMenuOption(
                      label,
                      trailing: l10n.bitrateValueMbps(mbps),
                    ),
                ],
                selected: cap == null
                    ? 0
                    : switch (qualityCaps.indexWhere((q) => q.$2 == cap)) {
                        -1 => null,
                        final i => i + 1,
                      },
                onChosen: (i) {
                  final mbps = i == 0 ? null : qualityCaps[i - 1].$2;
                  if (mbps == cap) return;
                  _manager.changeBitrate(mbps);
                  unawaited(_pushMedia3UiMetadata());
                },
              ),
            ),
          ),
          TvMenuItem(
            label: 'Aspect',
            value: _zoomModeLabel(l10n, _zoomMode),
            onSelect: () => _tvMenu.pushPicker(
              TvMenuPicker(
                title: 'Aspect',
                options: [
                  for (final mode in ZoomMode.values)
                    TvMenuOption(_zoomModeLabel(l10n, mode)),
                ],
                selected: _zoomMode.index,
                onChosen: (i) => _setTvZoomMode(ZoomMode.values[i]),
              ),
            ),
          ),
          if (_letterboxCropOsd && crop != null && crop.isSupported)
            TvMenuItem(
              label: 'Black bars',
              value: _letterboxCropApplied ? 'Cropped' : 'Crop again',
              onSelect: () => _tvAfterClose(_recropBlackBarsFromUi),
            ),
        ],
      ),
      TvMenuSection(
        header: l10n.playback,
        items: [
          TvMenuItem(
            label: 'Speed',
            value: speedLabel(_state.playbackSpeed),
            onSelect: () => _tvMenu.pushPicker(
              TvMenuPicker(
                title: 'Speed',
                options: [for (final s in _speedSteps) TvMenuOption(speedLabel(s))],
                selected: _speedSteps.indexWhere(
                  (s) => (_state.playbackSpeed - s).abs() < 0.001,
                ),
                onChosen: (i) async {
                  final speed = _speedSteps[i];
                  final changed = await _runSinglePlayerMutation(
                    'speed_$speed',
                    () async => _manager.setPlaybackSpeed(speed),
                  );
                  if (changed && mounted) _refresh(() {});
                },
              ),
            ),
          ),
          if (audioDelay != null) _tvAudioDelayItem(l10n, audioDelay),
          TvMenuItem(
            label: 'Skip intros',
            value: switch (intro) {
              MediaSegmentAction.skip => 'Automatically',
              MediaSegmentAction.askToSkip => 'Ask',
              _ => 'Never',
            },
            chevron: false,
            onSelect: () async {
              await _setTvSegmentAction(MediaSegmentType.intro, switch (intro) {
                MediaSegmentAction.nothing => MediaSegmentAction.askToSkip,
                MediaSegmentAction.askToSkip => MediaSegmentAction.skip,
                _ => MediaSegmentAction.nothing,
              });
              _refresh(() {});
            },
          ),
          if (isEpisode)
            TvMenuItem(
              label: 'Autoplay next',
              value: autoplay ? 'On' : 'Off',
              chevron: false,
              onSelect: () async {
                await _prefs.set(
                  UserPreferences.autoplayNextEpisode,
                  !autoplay,
                );
                _refresh(() {});
              },
            ),
          TvMenuItem(
            label: 'Sleep timer',
            value: sleep.isActive
                ? 'Sleeping in ${formatPlaybackDuration(sleep.remaining)}'
                : l10n.off,
            onSelect: () => _tvMenu.pushPicker(
              TvMenuPicker(
                title: 'Sleep timer',
                options: [
                  TvMenuOption(sleep.isActive ? 'Cancel timer' : l10n.off),
                  for (final minutes in _sleepPresets)
                    TvMenuOption(sleepLabel(minutes)),
                ],
                selected: sleep.isActive ? null : 0,
                onChosen: (i) {
                  if (i == 0) {
                    sleep.cancel();
                    _sleepTimerStartedHere = false;
                    return;
                  }
                  sleep.startDuration(Duration(minutes: _sleepPresets[i - 1]));
                  _sleepTimerStartedHere = true;
                },
              ),
            ),
          ),
          TvMenuItem(
            label: 'Stats',
            icon: Icons.bar_chart_rounded,
            onSelect: () => _tvAfterClose(_showStreamInfo),
          ),
        ],
      ),
    ];
  }

  MediaSegmentAction _tvSegmentAction(MediaSegmentType type) =>
      parseMediaSegmentActions(
        _prefs.get(UserPreferences.mediaSegmentActions),
      )[type] ??
      MediaSegmentAction.nothing;

  Future<void> _setTvSegmentAction(
    MediaSegmentType type,
    MediaSegmentAction action,
  ) => _prefs.set(
    UserPreferences.mediaSegmentActions,
    withMediaSegmentAction(
      _prefs.get(UserPreferences.mediaSegmentActions),
      type,
      action,
    ),
  );

  void _setTvZoomMode(ZoomMode mode) {
    if (mode == _zoomMode) return;
    _refresh(() => _zoomMode = mode);
    unawaited(_prefs.set(UserPreferences.playerZoomMode, mode));
    unawaited(_syncMedia3ZoomMode());
    unawaited(_pushMedia3UiMetadata());
  }

  /// What BK's Info panel shows: the title, its runtime and picture badges,
  /// and how the stream plays.
  TvPlayerInfo _tvInfo() {
    final (_, title) = _tvTitleLines();
    final item = _queue.currentItem;
    final raw = item is AggregatedItem ? item.rawData : null;
    final season = raw?['ParentIndexNumber'];
    final episode = raw?['IndexNumber'];
    final resolution = _manager.currentResolution;
    final streams = _currentPlaybackMediaStreams();
    final video = _currentVideoStream();
    Map<String, dynamic>? stream(String type, int? index) => index == null
        ? null
        : streams.where((s) => s['Type'] == type && s['Index'] == index).firstOrNull;
    String? display(Map<String, dynamic>? s) => withoutDefaultMark(
      (s?['DisplayTitle'] ?? s?['Title'] ?? s?['Language']) as String?,
    );

    final range = (resolution?.videoRangeType ?? '').toUpperCase();
    final rangeBadge = range.contains('DOVI')
        ? 'Dolby Vision'
        : range.contains('HDR10PLUS')
        ? 'HDR10+'
        : range.contains('HDR')
        ? 'HDR10'
        : range.contains('HLG')
        ? 'HLG'
        : null;
    final width = (video?['Width'] as num?)?.toInt() ?? 0;
    final height = (video?['Height'] as num?)?.toInt() ?? 0;
    final resolutionBadge = width >= 3200 || height >= 2000
        ? '4K'
        : width >= 1800 || height >= 1000
        ? '1080p'
        : width >= 1200 || height >= 700
        ? '720p'
        : width > 0
        ? 'SD'
        : null;
    final codec = (video?['Codec'] as String?)?.toLowerCase();
    final videoCodec = switch (codec) {
      'hevc' || 'h265' => 'HEVC',
      'h264' || 'avc' => 'H.264',
      'av1' => 'AV1',
      'vp9' => 'VP9',
      'mpeg2video' => 'MPEG-2',
      null => null,
      _ => codec.toUpperCase(),
    };
    final route = switch (resolution?.playMethod) {
      StreamPlayMethod.directPlay => 'Direct Play',
      StreamPlayMethod.directStream => 'Direct Stream',
      StreamPlayMethod.transcode => 'Transcode',
      null => null,
    };
    final position = _state.position.inMicroseconds * 10;
    final chapter = item is AggregatedItem
        ? (_playingChapters(item)
                  .where(
                    (c) => (c['StartPositionTicks'] as int? ?? 0) <= position,
                  )
                  .lastOrNull?['Name']
              as String?)
        : null;
    final subtitle = (_manager.subtitleStreamIndex ?? -1) >= 0
        ? display(stream('Subtitle', _manager.subtitleStreamIndex))
        : null;
    final l10n = AppLocalizations.of(context);
    final series = (raw?['SeriesName'] as String?)?.trim();
    final year = raw?['ProductionYear'];
    return TvPlayerInfo(
      title: title,
      seriesTitle: series,
      year: year is int ? year : null,
      overview: (raw?['Overview'] as String?)?.trim(),
      episodeTag: season is int && episode is int ? 'S$season E$episode' : null,
      runtime: _state.duration > Duration.zero
          ? formatPlaybackDuration(_state.duration)
          : null,
      badges: [?rangeBadge, ?resolutionBadge],
      streamRows: [
        if (route != null) ('Route', route),
        if (videoCodec != null) (l10n.video, videoCodec),
        if (display(stream('Audio', _manager.audioStreamIndex)) case final audio?)
          (l10n.audio, audio),
        (l10n.subtitles, subtitle ?? l10n.off),
        if (chapter != null && chapter.trim().isNotEmpty) ('Chapter', chapter),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Remote
  // ---------------------------------------------------------------------------

  /// The timeline's keys: Left and Right seek (a tap skips, a hold scans),
  /// Up reaches the Skip button, Down the transport, OK plays or pauses.
  KeyEventResult _onTvTimelineKey(FocusNode node, KeyEvent event) {
    final seek = _tvSeekKey(event);
    if (seek != KeyEventResult.ignored) return seek;
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp:
        _focusTvSkipSegment();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowDown:
        if (_primaryPlayFocus.context != null) _primaryPlayFocus.requestFocus();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.select:
      case LogicalKeyboardKey.enter:
        if (event is KeyDownEvent) {
          _togglePlayPause();
          _showControls(focusSeekbar: true);
        }
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  /// Left and Right as BK reads them, with the controls hidden or the
  /// timeline focused. A tap skips by the seek interval. A hold starts a
  /// scan: the preview moves on its own, climbing 1x, 2x, 4x, 8x when it
  /// began with the controls hidden. During a scan a tap steps the speed
  /// (past 1x the other way reverses), OK lands there and Back cancels.
  KeyEventResult _tvSeekKey(KeyEvent event) {
    final key = event.logicalKey;
    final horizontal =
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight;
    final direction = key == LogicalKeyboardKey.arrowLeft ? -1 : 1;

    if (_tvSeekRate != 0) {
      if (horizontal) {
        if (event is KeyDownEvent) {
          _tvSeekTapKey = key;
          _tvSeekTapAt = event.timeStamp;
        } else if (event is KeyUpEvent && _tvSeekTapKey == key) {
          final held = event.timeStamp - (_tvSeekTapAt ?? event.timeStamp);
          _tvSeekTapKey = null;
          if (held < TvSeekRateLadder.holdThreshold) {
            _tvSeekRamp?.cancel();
            _tvSetSeekRate(TvSeekRateLadder.bumped(_tvSeekRate, direction));
          }
        }
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.select ||
          key == LogicalKeyboardKey.enter) {
        if (event is KeyUpEvent) _tvCommitScan();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.arrowDown) {
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (!horizontal) return KeyEventResult.ignored;
    if (event is KeyRepeatEvent) return KeyEventResult.handled;
    if (event is KeyDownEvent) {
      if (_tvSeekPressKey == key) return KeyEventResult.handled;
      final hidden = !_controlsVisible;
      if (!_clickpadSeekAllowed) {
        _clickpadBlockedKey = key;
        _showControls(focusSeekbar: hidden);
        return KeyEventResult.handled;
      }
      _tvSeekHold?.cancel();
      _tvSeekPressKey = key;
      _tvSeekPressHeld = false;
      _tvSeekHold = Timer(TvSeekRateLadder.holdThreshold, () {
        if (!mounted || _tvSeekPressKey != key) return;
        _tvSeekPressHeld = true;
        if (_clickpadSeekAllowed) _tvBeginScan(direction, ramp: hidden);
      });
      return KeyEventResult.handled;
    }
    if (event is KeyUpEvent) {
      if (_tvSeekPressKey != key) return KeyEventResult.ignored;
      _tvSeekHold?.cancel();
      _tvSeekPressKey = null;
      if (!_tvSeekPressHeld && _clickpadSeekAllowed) {
        if (_newTvControls) {
          _tvSkip(direction);
          return KeyEventResult.handled;
        }
        final hidden = !_controlsVisible;
        final from = _seekBasePosition;
        final ms = direction < 0
            ? -_prefs.get(UserPreferences.skipBackLength)
            : _prefs.get(UserPreferences.skipForwardLength);
        _seekRelative(ms, showControls: !hidden);
        if (hidden) _showControls(focusSeekbar: true);
        _tvShowSkipChip(from, ms);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Adds a tap to the run on the chip. The run ends once the chip has been
  /// up 1.2 s without a tap, as in BK.
  void _tvShowSkipChip(Duration from, int ms) {
    final origin = _tvSkipChipOrigin ??= from;
    final target = Duration(
      milliseconds: (from.inMilliseconds + ms).clamp(
        0,
        _state.duration.inMilliseconds,
      ),
    );
    _tvSkipChip.value = (
      deltaSeconds: ((target - origin).inMilliseconds / 1000).round(),
      target: target,
      visible: true,
    );
    _tvSkipChipTimer?.cancel();
    _tvSkipChipTimer = Timer(const Duration(milliseconds: 1200), () {
      _tvSkipChipOrigin = null;
      final shown = _tvSkipChip.value;
      if (shown != null) {
        _tvSkipChip.value = (
          deltaSeconds: shown.deltaSeconds,
          target: shown.target,
          visible: false,
        );
      }
    });
  }

  void _tvBeginScan(int direction, {required bool ramp}) {
    if (_state.duration <= Duration.zero) return;
    final start = _scrubBasePosition;
    if (_pendingScrubSeekTarget == null) _beginScrub();
    _refresh(() {
      _pendingScrubSeekTarget = start;
      _isSeeking = true;
      _seekValue = start.inMilliseconds.toDouble();
    });
    _tvSetSeekRate(TvSeekRateLadder.baseRate * direction);
    _tvScanFromPicture = !_controlsVisible;
    if (!_controlsVisible) {
      _showControls(focusSeekbar: true);
    } else {
      _hideTimer?.cancel();
    }
    _tvSeekLastTick = DateTime.now();
    _tvSeekTicker?.cancel();
    _tvSeekTicker = Timer.periodic(TvSeekRateLadder.tick, (_) => _tvScanTick());
    _tvSeekRamp?.cancel();
    if (ramp) {
      var step = 0;
      _tvSeekRamp = Timer.periodic(TvSeekRateLadder.rampStep, (timer) {
        if (step >= TvSeekRateLadder.rampRates.length) {
          timer.cancel();
          return;
        }
        _tvSetSeekRate(TvSeekRateLadder.rampRates[step++] * direction);
      });
    }
  }

  void _tvSetSeekRate(int rate) {
    if (rate == _tvSeekRate) return;
    _tvSeekRate = rate;
    _tvScrubTick.value++;
  }

  void _tvScanTick() {
    final target = _pendingScrubSeekTarget;
    if (!mounted || _tvSeekRate == 0 || target == null) {
      _tvStopScan();
      return;
    }
    // Set to seek only while paused, a resume ends the scan.
    if (!_clickpadSeekAllowed) {
      _dropScrubSession(resume: false);
      return;
    }
    final now = DateTime.now();
    final elapsed = now.difference(_tvSeekLastTick ?? now);
    _tvSeekLastTick = now;
    final next = target + TvSeekRateLadder.advance(_tvSeekRate, elapsed);
    final clamped = Duration(
      milliseconds: next.inMilliseconds.clamp(0, _state.duration.inMilliseconds),
    );
    _pendingScrubSeekTarget = clamped;
    _seekValue = clamped.inMilliseconds.toDouble();
    _prefetchTrickplayDirectional(clamped, forward: _tvSeekRate > 0);
    _tvScrubTick.value++;
  }

  /// Stops the scan's clock and leaves the preview where it is.
  void _tvStopScan() {
    _tvSeekTicker?.cancel();
    _tvSeekTicker = null;
    _tvSeekRamp?.cancel();
    _tvSeekRamp = null;
    _tvSeekTapKey = null;
    if (_tvSeekRate != 0) {
      // A release can go missing while a scan runs; the next press starts
      // fresh.
      _tvSeekPressKey = null;
      _tvSeekRate = 0;
      _tvScrubTick.value++;
    }
  }

  void _tvCommitScan() {
    final from = _transportPosition;
    final to = _pendingScrubSeekTarget;
    _tvStopScan();
    _commitPendingScrub();
    _showControls(focusSeekbar: true);
    if (!_newTvControls) return;
    if (_tvScanFromPicture) _tvFocusControls(onPause: true);
    if (to != null) _tvOfferReturn(from, to);
  }

  void _tvCancelScan() {
    _tvStopScan();
    _dropScrubSession(resume: true);
    _showControls(focusSeekbar: true);
  }
}
