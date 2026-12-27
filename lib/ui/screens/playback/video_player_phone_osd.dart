part of 'video_player_screen.dart';

/// The phone and tablet controls: the TV's title, times and menus, laid out
/// for thumbs. The menus are the TV's own pages, so a change there reaches
/// both.
extension _PhonePlayerOsd on _VideoPlayerScreenState {
  bool get _phoneOsd => PlatformDetection.useMobileUi && !_kidsMode;

  bool get _phoneMenuOpen => _phoneOsd && _tvMenuOpen;

  Widget _buildPhoneOsd(BuildContext context) {
    _scheduleOverlayMeasurement();
    final menuOpen = _tvMenuOpen;
    final docked = _transportDocked;
    final hidesCenter =
        _isSeeking && _trickplayInfo != null && _trickplayInfo!.isValid;
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: PhonePlayer.shade,
              ),
            ),
            child: Padding(
              key: _topOverlayKey,
              // The title stops short of a menu at the side.
              padding: EdgeInsets.only(
                right: menuOpen && !PhonePlayer.isUpright(context)
                    ? PhonePlayerMenu.widthOf(context)
                    : 0,
              ),
              child: _buildPhoneTop(),
            ),
          ),
        ),
        if (!menuOpen) ...[
          if (!docked && !hidesCenter)
            Positioned.fill(
              top: DeviceHinge.laptopFoldY(context) ?? 0,
              child: Center(child: _buildPhoneTransport()),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildPhoneBottom(context, docked: docked),
          ),
        ],
      ],
    );
  }

  Widget _buildPhoneTop() {
    final l10n = AppLocalizations.of(context);
    final (eyebrow, title) = _tvTitleLines();
    return PhonePlayerTop(
      eyebrow: eyebrow,
      title: title,
      backLabel: l10n.back,
      onBack: _exitPlayback,
      trailing: _prefs.get(UserPreferences.osdLockEnabled)
          ? PhonePlayerDisc(
              icon: Icons.lock_outline,
              label: l10n.osdLockButton,
              size: 42,
              iconSize: 20,
              onTap: _lockPhoneOsd,
            )
          : null,
    );
  }

  void _lockPhoneOsd() {
    _hideTimer?.cancel();
    _refresh(() {
      _tvOpenMenu = null;
      _controlsVisible = false;
      _isOsdLocked = true;
    });
  }

  Widget _buildPhoneTransport({bool docked = false}) {
    final l10n = AppLocalizations.of(context);
    final skipBack = _prefs.get(UserPreferences.skipBackLength);
    final skipForward = _prefs.get(UserPreferences.skipForwardLength);
    return StreamBuilder<bool>(
      stream: _state.playingStream,
      initialData: _state.isPlaying,
      builder: (context, _) {
        final playing = _isPlayingShown;
        return PhonePlayerTransport(
          docked: docked,
          playing: playing,
          playFocus: _primaryPlayFocus,
          playLabel: playing ? l10n.pause : l10n.play,
          onPlayPause: () => _handleControlButtonPress(
            playing ? _manager.pause : _resumeWithConfiguredRewind,
          ),
          skipBackIcon: seekBackIcon(skipBack),
          skipBackLabel: l10n.playerTooltipSeekBack,
          onSkipBack: () =>
              _handleControlButtonPress(() => _seekRelative(-skipBack)),
          skipForwardIcon: seekForwardIcon(skipForward),
          skipForwardLabel: l10n.playerTooltipSeekForward,
          onSkipForward: () =>
              _handleControlButtonPress(() => _seekRelative(skipForward)),
        );
      },
    );
  }

  Widget _buildPhoneBottom(BuildContext context, {required bool docked}) {
    final side = PhonePlayer.sideOf(context);
    final upright = PhonePlayer.isUpright(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: _buildTrickplaySeekPreview(),
        ),
        DecoratedBox(
          key: _bottomOverlayKey,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: PhonePlayer.shade,
            ),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              side,
              12,
              side,
              MediaQuery.paddingOf(context).bottom + (upright ? 20 : 16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildPhoneTimeline(),
                const SizedBox(height: 6),
                if (docked && upright) ...[
                  Center(child: _buildPhoneTransport(docked: true)),
                  const SizedBox(height: 14),
                ],
                _buildPhoneButtons(
                  leading: docked && !upright
                      ? _buildPhoneTransport(docked: true)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The buttons a viewer hid in Settings stay away, and the ones they put in
  /// an order of their own keep it.
  List<OsdButton> _phoneButtons(List<OsdButton> buttons) {
    final hidden = osdButtonLayout.hidden(_prefs);
    final shown = buttons.where((b) => !hidden.contains(b.id)).toSet();
    if (_prefs.get(osdButtonLayout.orderPreference).isEmpty) {
      return shown.toList();
    }
    return osdButtonLayout
        .ordered(OsdButton.values, (b) => b.id, _prefs)
        .where(shown.contains)
        .toList();
  }

  Widget _buildPhoneButtons({Widget? leading}) => ValueListenableBuilder(
    valueListenable: _castService.activeKindNotifier,
    builder: (context, castKind, _) {
      final l10n = AppLocalizations.of(context);
      final icons = MediaQuery.sizeOf(context).width >= 560;
      final menus = _tvMenus();
      final hasNext = _nextUpCandidate() != null;
      final narrow = hasNext && !icons;
      final quickSubtitles =
          _hasSubtitleStreams &&
          _prefs.get(UserPreferences.quickSubtitleToggle);

      PhonePlayerPill pill(
        IconData icon,
        String label,
        VoidCallback onTap, {
        VoidCallback? onLongPress,
      }) => PhonePlayerPill(
        icon: icons ? icon : null,
        narrow: narrow,
        label: label,
        onTap: onTap,
        onLongPress: onLongPress,
      );

      void open(TvPlayerMenu menu) => unawaited(_openTvMenu(menu));
      PhonePlayerPill menuPill(TvPlayerMenu menu) {
        final quick = quickSubtitles && menu == TvPlayerMenu.subtitles;
        return pill(
          _tvMenuIcon(menu),
          _tvMenuLabel(menu),
          quick
              ? () => _handleControlButtonPress(
                  () => unawaited(_toggleSubtitlesQuick()),
                )
              : () => open(menu),
          onLongPress: quick ? () => open(menu) : null,
        );
      }

      return PhonePlayerRow(
        gap: narrow ? 6 : 9,
        leading: [
          ?leading,
          if (_canBrowseEpisodes(_queue.currentItem) &&
              _phoneButtons(const [OsdButton.episodes]).isNotEmpty)
            pill(Icons.format_list_bulleted_rounded, l10n.episodes, _showEpisodes),
          if (hasNext)
            PhonePlayerDisc(
              icon: Icons.skip_next_rounded,
              label: l10n.next,
              size: 42,
              iconSize: 25,
              onTap: () => _handleControlButtonPress(
                () => unawaited(_manager.next()),
              ),
            ),
          // The controls of a running cast answer to the cast button's switch.
          if (castKind != null && _phoneButtons(const [OsdButton.cast]).isNotEmpty)
            pill(
              switch (castKind) {
                CastTargetKind.googleCast => Icons.cast_connected,
                CastTargetKind.airPlay => Icons.airplay,
                _ => Icons.router,
              },
              l10n.cast,
              _showCastControls,
            ),
        ],
        trailing: [
          for (final button in _phoneButtons(const [
            OsdButton.audio,
            OsdButton.subtitles,
          ]))
            if (button == OsdButton.audio
                    ? TvPlayerMenu.audio
                    : TvPlayerMenu.subtitles
                case final menu when menus.contains(menu))
              menuPill(menu),
          menuPill(TvPlayerMenu.playback),
        ],
      );
    },
  );

  /// The times over the bar, as on the TV, unless the viewer arranged their
  /// own around it.
  Widget _buildPhoneTimeline() => ListenableBuilder(
    listenable: _clockTick,
    builder: (context, _) => StreamBuilder<Duration>(
      stream: _state.positionStream,
      initialData: _state.position,
      builder: (context, snap) {
        final duration = _state.duration;
        final position = _isSeeking
            ? Duration(milliseconds: _seekValue.round())
            : _castOwnsTransport
            ? _transportPosition
            : snap.data ?? Duration.zero;
        final durationMs = math.max(duration.inMilliseconds, 1);
        double onBar(Duration at) =>
            at.inMilliseconds.clamp(0, duration.inMilliseconds).toDouble();
        final own = _hasOwnTimeSlots;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            own
                ? _phoneTimeSlots(position, duration, above: true)
                : _phoneTimes(position, duration),
            // The bar itself lines up with the times and the buttons.
            LayoutBuilder(
              builder: (context, constraints) => SizedBox(
                height: 36,
                child: OverflowBox(
                  maxWidth: constraints.maxWidth + PhonePlayer.seekInset * 2,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      _buildSeekSlider(
                        positionMs: onBar(position),
                        durationMs: durationMs.toDouble(),
                        bufferMs: onBar(_state.buffer),
                        theme: PhonePlayer.seekBar,
                      ),
                      if (_prefs.get(UserPreferences.showChapterMarkers))
                        ChapterMarkerTrack(
                          positionsMs: chapterMarkerPositions(
                            _chapters,
                            duration.inMilliseconds,
                          ),
                          durationMs: duration.inMilliseconds,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (own) _phoneTimeSlots(position, duration, above: false),
          ],
        );
      },
    ),
  );

  Widget _phoneTimes(Duration position, Duration duration) {
    final endsAt = formatPlaybackEndsAt(
      context,
      position: position,
      duration: duration,
      use24Hour: _prefs.get(UserPreferences.use24HourClock),
      playbackSpeed: _state.playbackSpeed,
    );
    return Row(
      children: [
        Text(formatPlaybackDuration(position), style: PhonePlayer.time),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            [
              if (duration > Duration.zero)
                '−${formatPlaybackDuration(duration - position)}',
              if (endsAt.isNotEmpty) endsAt,
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: PhonePlayer.time,
          ),
        ),
      ],
    );
  }

  static final _timeSlotsAbove = [
    UserPreferences.playbackTimeAboveLeft,
    UserPreferences.playbackTimeAboveCenter,
    UserPreferences.playbackTimeAboveRight,
  ];
  static final _timeSlotsBelow = [
    UserPreferences.playbackTimeBelowLeft,
    UserPreferences.playbackTimeBelowCenter,
    UserPreferences.playbackTimeBelowRight,
  ];

  bool get _hasOwnTimeSlots => _timeSlotsAbove
      .followedBy(_timeSlotsBelow)
      .any((slot) => _prefs.get(slot) != slot.defaultValue);

  Widget _phoneTimeSlots(
    Duration position,
    Duration duration, {
    required bool above,
  }) {
    final use24Hour = _prefs.get(UserPreferences.use24HourClock);
    final [left, center, right] = [
      for (final slot in above ? _timeSlotsAbove : _timeSlotsBelow)
        _timeSlotLabel(
          _prefs.get(slot),
          position: position,
          duration: duration,
          use24Hour: use24Hour,
        ),
    ];
    return PlaybackTimeRow(
      left: left,
      center: center,
      right: right,
      bold: above,
    );
  }

  // ---------------------------------------------------------------------------
  // Menus
  // ---------------------------------------------------------------------------

  Widget _buildPhoneMenu(BuildContext context) {
    final menu = _tvOpenMenu;
    if (menu == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final audio = menu == TvPlayerMenu.audio;
    final hasDelay =
        menu != TvPlayerMenu.playback &&
        TrackPicker.currentDelay(_manager, audio: audio) != null &&
        (audio || (_manager.subtitleStreamIndex ?? -1) >= 0);
    final hasStyle =
        menu == TvPlayerMenu.subtitles &&
        _hasSubtitleStreams &&
        !_prefs.get(UserPreferences.subtitlesUseSystemStyle);
    return PhonePlayerMenu(
      controller: _tvMenu,
      title: _tvMenuLabel(menu),
      onClose: _closeTvMenu,
      actions: [
        if (hasStyle)
          PhonePlayerPill(
            label: 'Style',
            onTap: () => _tvMenu.push(_tvAppearancePage),
          ),
        if (hasDelay)
          PhonePlayerPill(
            label: 'Delay',
            onTap: () => unawaited(_tvOpenDelay(audio: audio)),
          ),
      ],
    );
  }

  TvMenuPageBuilder _phoneRootPage(TvPlayerMenu menu) => switch (menu) {
    TvPlayerMenu.audio => _phoneAudioPage,
    TvPlayerMenu.subtitles => _phoneSubtitlesPage,
    TvPlayerMenu.playback => _phonePlaybackPage,
    TvPlayerMenu.info => () => const [],
  };

  /// The tracks themselves, where the TV has them a page further in.
  List<TvMenuSection> _phoneSubtitlesPage() {
    final l10n = AppLocalizations.of(context);
    final item = _queue.currentItem;
    final canSearch =
        item is AggregatedItem && TrackPicker.canDownloadRemoteSubtitles(item);
    final secondary =
        _manager.backend is SecondarySubtitleBackend &&
        (_manager.secondarySubtitleStreamIndex != null ||
            _prefs.get(UserPreferences.secondarySubtitlesEnabled));
    return [
      if (_hasSubtitleStreams)
        TvMenuSection(
          items: [
            for (final section in _tvSubtitleTracksPage()) ...section.items,
          ],
        ),
      if (canSearch || secondary)
        TvMenuSection(
          header: 'Find more',
          items: [
            if (canSearch) _tvSearchSubtitlesItem(),
            if (secondary)
              TvMenuItem(
                label: l10n.secondarySubtitleTrack,
                icon: Icons.subtitles_rounded,
                onSelect: () => _tvAfterClose(
                  () => _showTrackSelector(audio: false, secondary: true),
                ),
              ),
          ],
        ),
    ];
  }

  List<TvMenuSection> _phoneAudioPage() => [
    TvMenuSection(items: _tvAudioPage().first.items),
  ];

  /// The TV's page, and under it what only a phone has. Episodes has a button
  /// of its own here.
  List<TvMenuSection> _phonePlaybackPage() {
    final l10n = AppLocalizations.of(context);
    final item = _queue.currentItem;
    final canFavorite =
        !_isPrerollQueueItem(item) &&
        ((_itemIdForQueueItem(item)?.isNotEmpty) ?? false);
    final isFavorite = canFavorite && _queueItemIsFavorite(item);
    final extras = {
      if (canFavorite)
        OsdButton.favorite: TvMenuItem(
          label: isFavorite
              ? l10n.contextMenuRemoveFromFavorites
              : l10n.contextMenuAddToFavorites,
          icon: isFavorite ? Icons.favorite : Icons.favorite_border,
          chevron: false,
          onSelect: _toggleCurrentItemFavorite,
        ),
      if (_queueButtonEligible)
        OsdButton.queue: TvMenuItem(
          label: l10n.playerQueue,
          icon: Icons.playlist_play_rounded,
          onSelect: () => _tvAfterClose(_showQueue),
        ),
      if (_hasCastCrew(item))
        OsdButton.castAndCrew: TvMenuItem(
          label: l10n.castAndCrew,
          icon: Icons.people_outline_rounded,
          onSelect: () => _tvAfterClose(() => unawaited(_showCast())),
        ),
      OsdButton.cast: TvMenuItem(
        label: l10n.cast,
        icon: Icons.cast,
        onSelect: () => _tvAfterClose(() => unawaited(_castToDevice())),
      ),
      OsdButton.orientation: TvMenuItem(
        label: l10n.orientationLock,
        icon: Icons.screen_rotation_outlined,
        value: _forcedLandscape ? 'On' : 'Off',
        chevron: false,
        onSelect: _toggleOrientationLock,
      ),
    };
    return [
      TvMenuSection(
        items: [
          TvMenuItem(
            label: l10n.playerTooltipPrevious,
            icon: Icons.skip_previous_rounded,
            chevron: false,
            onSelect: () {
              _closeTvMenu();
              _manager.previous();
            },
          ),
          TvMenuItem(
            label: l10n.next,
            icon: Icons.skip_next_rounded,
            chevron: false,
            onSelect: () {
              _closeTvMenu();
              _manager.next();
            },
          ),
        ],
      ),
      ..._tvPlaybackPage(withEpisodes: false),
      TvMenuSection(
        header: l10n.more,
        items: [
          for (final button in _phoneButtons(extras.keys.toList()))
            extras[button]!,
        ],
      ),
    ];
  }
}
