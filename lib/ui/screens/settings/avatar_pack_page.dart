import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:embx_design/embx_design.dart';

import '../../../data/services/local_avatar.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/pc_words.dart';
import '../../widgets/image_source.dart';
import '../../widgets/pc_pointed.dart';
import '../../widgets/settings/embx_settings_style.dart';
import 'settings_app_bar.dart';

/// BK's avatar picker as a Settings page: the saved avatar and the focused one,
/// larger, on top, the pack in a grid of circles below. OK makes the focused avatar this
/// device's profile picture. It is stored on the device only, never sent to
/// Emby, so people sharing one login can each pick their own.
///
/// Nothing is decoded until this page opens, and each avatar is decoded at
/// the size it's painted.
class AvatarPackPage extends StatefulWidget {
  const AvatarPackPage({super.key});

  @override
  State<AvatarPackPage> createState() => _AvatarPackPageState();
}

class _AvatarPackPageState extends State<AvatarPackPage> {
  static const _columns = 8;
  static const _cell = 72.0;
  static const _gap = 12.0;
  static const _preview = 115.2;
  static const _savedPreview = 86.4;

  late final String? _picked = LocalAvatar.current.value;
  late final _focused = ValueNotifier<String>(_picked ?? bkAvatars.first);
  String? _saved;

  final _scroll = ScrollController();
  EmbxCaptionController? _caption;

  /// The page has no captions, and the room their bar takes is what the last
  /// row of avatars needs.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_caption != null) return;
    _caption = EmbxCaptionScope.maybeOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _caption?.cover(this);
    });
  }

  @override
  void dispose() {
    final caption = _caption;
    if (caption != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => caption.uncover(this));
    }
    _focused.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Scrolls no further than the focused row needs, so the page comes back
  /// down as soon as focus moves up.
  void _reveal(BuildContext cell) {
    if (!_scroll.hasClients) return;
    final box = cell.findRenderObject();
    if (box == null) return;
    final position = _scroll.position;
    final atBottom =
        RenderAbstractViewport.of(box).getOffsetToReveal(box, 1).offset + _gap;
    final target = atBottom.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target == _scroll.offset) return;
    unawaited(
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
      ),
    );
  }

  void _apply(String id) {
    setState(() => _saved = id);
    unawaited(LocalAvatar.save(id));
  }

  /// The avatar in use, or null until one is picked.
  String? get _current => _saved ?? _picked;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cellPx = _decodeWidth(_AvatarCell.innerSize(_cell), dpr);
    final previewPx = _decodeWidth(_preview, dpr);
    final current = _current;
    return Scaffold(
      appBar: buildSettingsAppBar(context, const Text('Avatar')),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.only(bottom: _gap),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 36,
            children: [
              if (current != null)
                _TopAvatar(
                  label: 'Saved',
                  child: _AvatarCircle(
                    id: current,
                    size: _savedPreview,
                    decodeWidth: previewPx,
                  ),
                ),
              ValueListenableBuilder<String>(
                valueListenable: _focused,
                builder: (context, id, _) => _TopAvatar(
                  label: id == current ? 'Saved' : pcWords('Press OK to choose'),
                  child: Container(
                    padding: const EdgeInsets.all(3.6),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColorScheme.accent, width: 2.4),
                    ),
                    child: _AvatarCircle(
                      id: id,
                      size: _preview - 12,
                      decodeWidth: previewPx,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 19.2),
          Center(
            child: FocusTraversalGroup(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var row = 0; row * _columns < bkAvatars.length; row++)
                    Padding(
                      padding: EdgeInsets.only(top: row == 0 ? 0 : _gap),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (
                            var i = row * _columns;
                            i < (row + 1) * _columns && i < bkAvatars.length;
                            i++
                          )
                            Padding(
                              padding: EdgeInsets.only(
                                left: i % _columns == 0 ? 0 : _gap,
                              ),
                              child: _AvatarCell(
                                id: bkAvatars[i],
                                size: _cell,
                                decodeWidth: cellPx,
                                autofocus: bkAvatars[i] == (_picked ?? bkAvatars.first),
                                saved: bkAvatars[i] == current,
                                onFocused: (cell) {
                                  _focused.value = bkAvatars[i];
                                  _reveal(cell);
                                },
                                onSelect: () => _apply(bkAvatars[i]),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The pack's files are 512 px; nothing is decoded larger.
  static int _decodeWidth(double size, double dpr) =>
      ArtworkDecode.stepUp((size * dpr).ceil()).clamp(1, 512);
}

/// One of the avatars at the top, over its label. The width is fixed, so
/// neither moves when the label changes.
class _TopAvatar extends StatelessWidget {
  const _TopAvatar({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 168,
    child: Column(
      children: [
        SizedBox(
          height: _AvatarPackPageState._preview,
          child: Center(child: child),
        ),
        const SizedBox(height: 9.6),
        Text(
          label,
          maxLines: 1,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16.8,
            color: EmbxSettingsMetrics.secondaryText,
          ),
        ),
      ],
    ),
  );
}

class _AvatarCircle extends StatelessWidget {
  const _AvatarCircle({
    required this.id,
    required this.size,
    required this.decodeWidth,
  });

  final String id;
  final double size;
  final int decodeWidth;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Image(
      image: ResizeImage(AssetImage(avatarAsset(id)), width: decodeWidth),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    ),
  );
}

/// One avatar: an accent ring and a small lift while focused, a check in the
/// Selected colour on the one just saved.
class _AvatarCell extends StatefulWidget {
  const _AvatarCell({
    required this.id,
    required this.size,
    required this.decodeWidth,
    required this.autofocus,
    required this.saved,
    required this.onFocused,
    required this.onSelect,
  });

  final String id;
  final double size;
  final int decodeWidth;
  final bool autofocus;
  final bool saved;
  final ValueChanged<BuildContext> onFocused;
  final VoidCallback onSelect;

  /// BK's 3 dp selection ring, and the gap between it and the avatar.
  static const ring = 3.6;
  static const _ringGap = 3.6;

  static double innerSize(double size) => size - 2 * (ring + _ringGap);

  @override
  State<_AvatarCell> createState() => _AvatarCellState();
}

class _AvatarCellState extends State<_AvatarCell> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) {
    return Focus(
      autofocus: widget.autofocus,
      onFocusChange: (focused) {
        setState(() => _focused = focused);
        if (focused) widget.onFocused(context);
      },
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent && event.logicalKey.isSelectKey) {
          widget.onSelect();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: widget.onSelect,
        child: AnimatedScale(
          scale: lit ? 1.1 : 1,
          duration: const Duration(milliseconds: 120),
          child: SizedBox.square(
            dimension: widget.size,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                if (lit)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        width: _AvatarCell.ring,
                        color: AppColorScheme.accent,
                      ),
                    ),
                    child: const SizedBox.expand(),
                  ),
                _AvatarCircle(
                  id: widget.id,
                  size: _AvatarCell.innerSize(widget.size),
                  decodeWidth: widget.decodeWidth,
                ),
                if (widget.saved)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 21.6,
                      height: 21.6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColorScheme.selected,
                        border: Border.all(
                          color: EmbxSettingsMetrics.background,
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        Icons.check,
                        size: 13.2,
                        color: AppColorScheme.selectedContent,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
