import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tv_player_chrome.dart';

/// What the Info panel shows: the title on the left, how it plays on the
/// right.
class TvPlayerInfo {
  const TvPlayerInfo({
    required this.title,
    this.seriesTitle,
    this.year,
    this.overview,
    this.episodeTag,
    this.runtime,
    this.badges = const [],
    this.streamRows = const [],
  });

  final String title;

  /// The show an episode is from.
  final String? seriesTitle;
  final int? year;
  final String? overview;

  /// "S2 E4" for an episode.
  final String? episodeTag;
  final String? runtime;

  /// The video's range and resolution, such as Dolby Vision and 4K.
  final List<String> badges;
  final List<(String, String)> streamRows;
}

/// BK's Info panel, at the top centre. It holds focus so the remote has
/// somewhere to land: Up closes it (after scrolling back to the top when it
/// is taller than the screen), Down scrolls on, Back closes it too.
class TvPlayerInfoPanel extends StatefulWidget {
  const TvPlayerInfoPanel({
    super.key,
    required this.info,
    required this.onClose,
    this.titleLabel = 'Title',
    this.streamLabel = 'Stream',
  });

  final TvPlayerInfo info;
  final VoidCallback onClose;
  final String titleLabel;
  final String streamLabel;

  @override
  State<TvPlayerInfoPanel> createState() => _TvPlayerInfoPanelState();
}

class _TvPlayerInfoPanelState extends State<TvPlayerInfoPanel> {
  final _focus = FocusNode(debugLabel: 'tv_player_info');
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final canScroll = _scroll.hasClients;
    if (key == LogicalKeyboardKey.arrowDown) {
      if (canScroll && _scroll.offset < _scroll.position.maxScrollExtent - 1) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
        );
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      if (event is KeyRepeatEvent) return KeyEventResult.handled;
      if (canScroll && _scroll.offset > 0) {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
        );
      } else {
        widget.onClose();
      }
      return KeyEventResult.handled;
    }
    // Read-only: OK and the sideways keys have nothing to do here.
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(
          top: TvPlayerChrome.infoTop,
          bottom: TvPlayerChrome.infoTop,
        ),
        child: Focus(
          focusNode: _focus,
          onKeyEvent: _onKey,
          child: Container(
            width: TvPlayerChrome.infoWidth,
            decoration: TvPlayerChrome.panel(),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(26, 24, 26, 22),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 33,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _eyebrow(widget.titleLabel),
                        if (info.seriesTitle?.isNotEmpty ?? false)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Text(
                              info.seriesTitle!.toUpperCase(),
                              style: TvPlayerType.eyebrow,
                            ),
                          ),
                        if (info.episodeTag != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Text(
                              info.episodeTag!.toUpperCase(),
                              style: TvPlayerType.eyebrow,
                            ),
                          ),
                        Text(
                          info.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TvPlayerType.dialogTitle,
                        ),
                        if (info.year != null || info.runtime != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Text(
                              [
                                if (info.year != null) '${info.year}',
                                ?info.runtime,
                              ].join(' · '),
                              style: TvPlayerType.figures.copyWith(
                                color: TvPlayerChrome.graphite,
                              ),
                            ),
                          ),
                        if (info.badges.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: [
                                for (final badge in info.badges) _chip(badge),
                              ],
                            ),
                          ),
                        if (info.overview?.isNotEmpty ?? false)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              info.overview!,
                              style: TvPlayerType.rowDetail.copyWith(
                                color: TvPlayerChrome.paper,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 31),
                  Expanded(
                    flex: 38,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _eyebrow(widget.streamLabel),
                        for (final (label, value) in info.streamRows)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  label,
                                  style: TvPlayerType.row.copyWith(
                                    color: TvPlayerChrome.paper,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    value,
                                    textAlign: TextAlign.right,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TvPlayerType.rowDetail.copyWith(
                                      color: TvPlayerChrome.graphite,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _eyebrow(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text.toUpperCase(), style: TvPlayerType.eyebrow),
  );

  Widget _chip(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      color: TvPlayerChrome.chip,
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(text.toUpperCase(), style: TvPlayerType.chip),
  );
}
