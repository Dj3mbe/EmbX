part of 'video_player_screen.dart';

/// The TV's controls in a window on Windows: the mouse on the timeline and
/// the buttons, and a computer's own player keys. Focus stays on the player
/// itself there, so the arrows skip and change the volume; Tab still walks the
/// buttons for whoever has no mouse.
extension _PcPlayer on _VideoPlayerScreenState {
  static const _title = 'EmbX';

  /// How often a held arrow skips again.
  static const _heldSkip = Duration(milliseconds: 250);

  /// The top of the volume bar. mpv goes past it by distorting.
  double get _topVolume => PlatformDetection.isPc ? 100 : maxPlayerVolume;

  void _focusPcPlayer() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _routeCovered || _tvMenuOpen || _showNextUp) return;
      _overlayFocus.requestFocus();
    });
  }

  void _pointAtButton(bool over) => _pcOverButton.value = over;

  /// "Harbor Nine · EmbX" on the window and in the taskbar while it plays.
  void _syncPcWindowTitle() {
    if (!PlatformDetection.isPc) return;
    final (_, title) = _tvTitleLines();
    final item = _queue.currentItem;
    final series = item is AggregatedItem ? item.seriesName?.trim() ?? '' : '';
    final playing = series.isEmpty ? title : series;
    unawaited(
      windowManager.setTitle(playing.isEmpty ? _title : '$playing · $_title'),
    );
  }

  void _clearPcWindowTitle() {
    if (PlatformDetection.isPc) unawaited(windowManager.setTitle(_title));
  }

  // ---------------------------------------------------------------------------
  // Keys
  // ---------------------------------------------------------------------------

  /// The keys a computer's player has. Ignored ones go on to the TV's, which
  /// cover media keys and Back.
  KeyEventResult _onPcKey(KeyEvent event) {
    // Alt+Enter, which switches full screen for the whole app.
    if (HardwareKeyboard.instance.isAltPressed) return KeyEventResult.handled;
    final pressed = event is KeyDownEvent;
    final action = _keyBindings.actionFor(
      event.logicalKey,
      shift: HardwareKeyboard.instance.isShiftPressed,
    );
    switch (action) {
      case PlayerAction.toggleFullscreen:
        if (pressed) unawaited(_toggleDesktopFullscreen());
        return KeyEventResult.handled;
      case PlayerAction.mute:
        if (pressed) _toggleMute();
        return KeyEventResult.handled;
      case PlayerAction.toggleSubtitles:
        if (pressed) unawaited(_toggleSubtitlesQuick());
        return KeyEventResult.handled;
      case PlayerAction.escape:
        if (pressed &&
            !_isBackNavigationSuppressed() &&
            !_dismissControlsOrOverlays(controls: false)) {
          unawaited(_leaveFullscreenOrPlayback());
        }
        return KeyEventResult.handled;
      default:
        break;
    }
    // An open menu, a question or the next episode's page moves its own focus.
    if (_tvMenuOpen ||
        _showNextUp ||
        _kidsMode ||
        _offer != null ||
        _dvNotice != null) {
      return KeyEventResult.ignored;
    }
    switch (action) {
      case PlayerAction.playPause:
      case PlayerAction.showControlsOrPlayPause:
        if (pressed) {
          _togglePlayPause();
          _showControls();
        }
        return KeyEventResult.handled;
      case PlayerAction.seekBack:
        _pcSkip(event, -_prefs.get(UserPreferences.skipBackLength));
        return KeyEventResult.handled;
      case PlayerAction.seekForward:
        _pcSkip(event, _prefs.get(UserPreferences.skipForwardLength));
        return KeyEventResult.handled;
      case PlayerAction.volumeUp:
        unawaited(_changeVolumeBy(0.05));
        _showControls();
        return KeyEventResult.handled;
      case PlayerAction.volumeDown:
        unawaited(_changeVolumeBy(-0.05));
        _showControls();
        return KeyEventResult.handled;
      case PlayerAction.skipSegment:
        if (!_isSkipSegmentButtonVisible) return KeyEventResult.ignored;
        if (pressed) _skipCurrentSegment();
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  void _pcSkip(KeyEvent event, int ms) {
    final last = _lastSeekTime;
    if (event is KeyRepeatEvent &&
        last != null &&
        DateTime.now().difference(last) < _heldSkip) {
      return;
    }
    final from = _seekBasePosition;
    _seekRelative(ms);
    _tvShowSkipChip(from, ms);
  }

  // ---------------------------------------------------------------------------
  // Timeline
  // ---------------------------------------------------------------------------

  /// Where along the timeline the mouse is, for the line that marks it.
  double? _pcPointedAt(Duration duration) {
    final position = _hoverPosition;
    if (!PlatformDetection.isPc ||
        position == null ||
        _isSeeking ||
        duration <= Duration.zero) {
      return null;
    }
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  /// [bar] taking the mouse: a click seeks there, a drag scrubs, and resting
  /// on it shows what is there.
  Widget _pcTimeline(Duration duration, Widget bar) => LayoutBuilder(
    builder: (context, constraints) {
      Duration at(Offset position) => duration *
          (position.dx / constraints.maxWidth).clamp(0.0, 1.0);
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        onHover: (event) => _pcPoint(at(event.localPosition), duration),
        onExit: (_) => _pcPoint(null, duration),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _pcSeekTo(at(details.localPosition), duration),
          onHorizontalDragStart: (details) =>
              _pcScrubStart(at(details.localPosition), duration),
          onHorizontalDragUpdate: (details) {
            if (!_isSeeking) return;
            _suppressSeekPrompts(dismissVisiblePrompts: false);
            _pcScrubTo(at(details.localPosition));
          },
          onHorizontalDragEnd: (_) => _pcScrubEnd(),
          child: bar,
        ),
      );
    },
  );

  void _pcPoint(Duration? position, Duration duration) {
    if (_isSeeking || duration <= Duration.zero || position == _hoverPosition) {
      return;
    }
    if (_hoverPosition == null && position != null) {
      _prefetchAllTrickplaySheets(position);
    }
    _hoverPosition = position;
    _tvScrubTick.value++;
  }

  void _pcSeekTo(Duration target, Duration duration) {
    if (duration <= Duration.zero) return;
    _suppressSeekPrompts();
    _dropScrubSession(resume: true);
    _refresh(() {
      _isSeeking = true;
      _seekValue = target.inMilliseconds.toDouble();
    });
    _pendingScrubSeekTarget = target;
    _commitPendingScrub();
    _showControls();
  }

  void _pcScrubStart(Duration from, Duration duration) {
    if (duration <= Duration.zero) return;
    _suppressSeekPrompts();
    _pendingScrubSeekTarget = null;
    _beginScrub();
    _refresh(() => _isSeeking = true);
    _pcScrubTo(from);
    _hideTimer?.cancel();
  }

  void _pcScrubTo(Duration position) {
    _seekValue = position.inMilliseconds.toDouble();
    _prefetchVisibleTrickplayPreview(position);
    _hideTimer?.cancel();
    _tvScrubTick.value++;
  }

  void _pcScrubEnd() {
    if (!_isSeeking) return;
    _suppressSeekPrompts();
    _accumulateScrub(
      Duration(milliseconds: _seekValue.round()),
      showControls: false,
    );
    _commitPendingScrub();
    _scheduleHide();
  }

  // ---------------------------------------------------------------------------
  // Buttons
  // ---------------------------------------------------------------------------

  /// The volume, beside the skip buttons.
  Widget _pcVolume(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: TvPlayerChrome.buttonGap),
    child: PcVolumeControl(
      volume: _osdVolume,
      onChanged: _setOsdVolume,
      onToggleMute: _toggleMute,
      // With every menu there, a narrow window has room for the speaker alone.
      showBar: MediaQuery.sizeOf(context).width >= 1130,
    ),
  );

  Widget _pcFullscreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: TvPlayerChrome.buttonGap),
      child: TvTransportButton(
        focusNode: _pcFullscreenFocus,
        icon: _isDesktopFullscreen
            ? Icons.fullscreen_exit_rounded
            : Icons.fullscreen_rounded,
        semanticLabel: _isDesktopFullscreen
            ? l10n.playerTooltipExitFullscreen
            : l10n.playerTooltipEnterFullscreen,
        onPressed: () => unawaited(_toggleDesktopFullscreen()),
        onPointed: _pointAtButton,
      ),
    );
  }
}
