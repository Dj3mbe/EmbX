import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:moonfin_design/moonfin_design.dart';
import 'package:server_core/server_core.dart';

import '../../../auth/repositories/session_repository.dart';
import '../../../auth/repositories/user_repository.dart';
import '../../../auth/store/authentication_store.dart';
import '../../../data/services/profile_picture_service.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../widgets/image_source.dart';
import '../../widgets/settings/embx_settings_style.dart';
import 'settings_app_bar.dart';

/// The BingeKings avatars, in the order the picker shows them. Each is a
/// 512 px transparent WebP in assets/avatars/.
const bkAvatars = [
  'lion-king',
  'jewel-queen',
  'popcorn-king',
  'crown-knight',
  'royal-corgi',
  'robot-king',
  'star-queen',
  'panda-prince',
  'director-prince',
  'fox-queen',
  'cushion-cat',
  'elder-king',
  'mammoth-king',
  'curly-queen',
  'music-princess',
  'gamer-king',
  'wise-owl',
  'golden-pup',
  'penguin-king',
  'remote-queen',
  'bunny-princess',
  'pirate-king',
  'tiger-knight',
  'little-king',
];

String _assetOf(String id) => 'assets/avatars/$id.webp';

String _labelOf(String id) => id
    .split('-')
    .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
    .join(' ');

/// BK's avatar picker as a Settings page: the focused avatar large on top,
/// the pack in a grid of circles below. OK makes the focused avatar the
/// user's Emby picture, which every app signed in to the account then shows.
///
/// Nothing is decoded until this page opens, and each avatar is decoded at
/// the size it's painted.
class AvatarPackPage extends StatefulWidget {
  const AvatarPackPage({super.key});

  @override
  State<AvatarPackPage> createState() => _AvatarPackPageState();
}

enum _Status { idle, saving, saved, failed, notAllowed }

class _AvatarPackPageState extends State<AvatarPackPage> {
  static const _columns = 8;
  static const _cell = 72.0;
  static const _gap = 12.0;
  static const _preview = 115.2;

  final _focused = ValueNotifier<String>(bkAvatars.first);
  ProfilePictureService? _service;
  UserImageUpload? _rules;
  bool _rulesRead = false;
  _Status _status = _Status.idle;
  String? _saved;

  @override
  void initState() {
    super.initState();
    final session = GetIt.instance<SessionRepository>();
    final serverId = session.activeServerId;
    final userId = session.activeUserId;
    if (serverId == null || userId == null) {
      _status = _Status.failed;
      return;
    }
    final service = ProfilePictureService(
      GetIt.instance<MediaServerClient>(),
      GetIt.instance<AuthenticationStore>(),
      GetIt.instance<UserRepository>(),
      serverId: serverId,
      userId: userId,
    );
    _service = service;
    unawaited(service.rules().then(
      (rules) {
        if (!mounted) return;
        setState(() {
          _rules = rules;
          _rulesRead = true;
          if (rules == null) _status = _Status.notAllowed;
        });
      },
      // Unknown: the upload itself will say whether it's allowed.
      onError: (Object e) {
        if (mounted) setState(() => _rulesRead = true);
      },
    ));
  }

  @override
  void dispose() {
    _focused.dispose();
    super.dispose();
  }

  Future<void> _apply(String id) async {
    final service = _service;
    if (service == null ||
        _status == _Status.saving ||
        _status == _Status.notAllowed) {
      return;
    }
    setState(() => _status = _Status.saving);
    try {
      final data = await rootBundle.load(_assetOf(id));
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final rules = _rules;
      if (rules != null && !rules.accepts('image/webp', bytes.length)) {
        throw const ProfilePictureUnsupported();
      }
      await service.upload((bytes: bytes, contentType: 'image/webp'));
      if (!mounted) return;
      setState(() {
        _saved = id;
        _status = _Status.saved;
      });
    } catch (e) {
      ServerLog.network(
        'Avatar upload failed',
        level: ServerLogLevel.error,
        error: e,
      );
      if (mounted) setState(() => _status = _Status.failed);
    }
  }

  String get _statusText => switch (_status) {
    _Status.idle => 'Press OK to make it your profile picture',
    _Status.saving => 'Saving…',
    _Status.saved => 'Saved. It shows on every app signed in to your account',
    _Status.failed => "Couldn't save it. Check the connection and try again",
    _Status.notAllowed => "Your Emby account isn't allowed to change its picture",
  };

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cellPx = _decodeWidth(_AvatarCell.innerSize(_cell), dpr);
    final previewPx = _decodeWidth(_preview, dpr);
    final error = _status == _Status.failed || _status == _Status.notAllowed;
    return Scaffold(
      appBar: buildSettingsAppBar(context, const Text('Profile picture')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 48),
        children: [
          ValueListenableBuilder<String>(
            valueListenable: _focused,
            builder: (context, id, _) => Column(
              children: [
                _AvatarCircle(
                  id: id,
                  size: _preview,
                  decodeWidth: previewPx,
                ),
                const SizedBox(height: 9.6),
                Text(
                  _labelOf(id),
                  style: const TextStyle(
                    fontSize: 21.6,
                    fontWeight: FontWeight.w600,
                    color: EmbxSettingsMetrics.text,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2.4),
          Text(
            _statusText,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16.8,
              color: error
                  ? EmbxSettingsMetrics.destructive
                  : EmbxSettingsMetrics.secondaryText,
            ),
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
                                autofocus: i == 0,
                                saved: bkAvatars[i] == _saved,
                                onFocused: () => _focused.value = bkAvatars[i],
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
      image: ResizeImage(AssetImage(_assetOf(id)), width: decodeWidth),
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
  final VoidCallback onFocused;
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
  Widget build(BuildContext context) {
    return Focus(
      autofocus: widget.autofocus,
      onFocusChange: (focused) {
        setState(() => _focused = focused);
        if (focused) widget.onFocused();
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
          scale: _focused ? 1.1 : 1,
          duration: const Duration(milliseconds: 120),
          child: SizedBox.square(
            dimension: widget.size,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                if (_focused)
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
