import 'dart:async';
import 'dart:math' as math;

import 'package:custom_tv_text_field/custom_tv_text_field.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:embx_design/embx_design.dart';
import 'package:server_core/server_core.dart';

import '../../data/services/item_membership_service.dart';
import '../../data/services/media_server_client_factory.dart';
import '../../l10n/app_localizations.dart';
import '../screens/playback/tv/tv_player_chrome.dart';
import '../screens/playback/tv/tv_player_menu.dart';
import '../../preference/user_preferences.dart';
import '../../util/focus/dpad_keys.dart';
import '../../util/last_step.dart';
import '../../util/platform_detection.dart';
import 'focus/menu_action_row.dart';
import 'overlay_sheet.dart';

class AddToPlaylistDialog extends StatefulWidget {
  final List<String> itemIds;
  final String? serverId;

  const AddToPlaylistDialog({super.key, required this.itemIds, this.serverId});

  static Future<bool?> show(
    BuildContext context, {
    required List<String> itemIds,
    String? serverId,
  }) {
    return showFocusRestoringDialog<bool>(
      context: context,
      builder: (_) => AddToPlaylistDialog(itemIds: itemIds, serverId: serverId),
    );
  }

  @override
  State<AddToPlaylistDialog> createState() => _AddToPlaylistDialogState();
}

class _AddToPlaylistDialogState extends State<AddToPlaylistDialog> {
  late final MediaServerClient _client;
  List<_PlaylistEntry>? _playlists;
  final _nameController = TextEditingController();

  // A remote has no way out of a plain text field, so on TV the name field
  // owns its focus and passes it to the buttons on a press down.
  final _nameFocusNode = FocusNode();
  final _createFocusNode = FocusNode();
  final _closeFocusNode = FocusNode();
  final _tvNameKey = GlobalKey<CustomTVTextFieldState>();

  @override
  void initState() {
    super.initState();
    final factory = GetIt.instance<MediaServerClientFactory>();
    _client = widget.serverId != null
        ? (factory.getClientIfExists(widget.serverId!) ??
              GetIt.instance<MediaServerClient>())
        : GetIt.instance<MediaServerClient>();
    _loadPlaylists();
    unawaited(_checkTitles());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocusNode.dispose();
    _createFocusNode.dispose();
    _closeFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadPlaylists() async {
    try {
      final data = await _client.itemsApi.getPlaylists();
      final items = (data['Items'] as List?) ?? [];
      if (mounted) {
        setState(() {
          _playlists = items.cast<Map<String, dynamic>>().map((raw) {
            return _PlaylistEntry(
              id: raw['Id']?.toString() ?? '',
              name: raw['Name'] as String? ?? '',
            );
          }).toList();
        });
      }
    } catch (_) {
      if (mounted) setState(() => _playlists = []);
    }
  }

  /// How many ids go up at once. They travel in the address, which a server
  /// refuses past a few thousand characters.
  static const _addBatch = 100;

  /// What is being added to: a playlist's id, or [_newPlaylist]. Null when
  /// nothing is.
  String? _addingTo;
  static const _newPlaylist = '';

  /// Why nothing can be added, shown in place of the playlists.
  String? _refusal;

  Future<List<String>>? _titles;

  Future<List<String>> _titleIds() async {
    try {
      return await (_titles ??= _readTitleIds());
    } catch (_) {
      _titles = null;
      rethrow;
    }
  }

  /// Says straight away when a collection holds nothing a playlist can take.
  Future<void> _checkTitles() async {
    try {
      await _titleIds();
    } on _NothingToAdd catch (e) {
      _refuse(e.reason);
    } catch (_) {}
  }

  void _refuse(String reason) {
    if (!mounted) return;
    setState(() => _refusal = reason);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _closeFocusNode.requestFocus();
    });
  }

  /// The ids to add, with each collection replaced by its movies. Sending the
  /// collection's own id can leave the server adding every episode of every
  /// show in it.
  Future<List<String>> _readTitleIds() async {
    final data = await _client.itemsApi.getItems(ids: widget.itemIds);
    final collections = {
      for (final item in (data['Items'] as List? ?? const []).whereType<Map>())
        if (item['Type'] == 'BoxSet') '${item['Id']}',
    };
    if (collections.isEmpty) return widget.itemIds;
    final ids = <String>[];
    var hasShows = false;
    for (final id in widget.itemIds) {
      if (!collections.contains(id)) {
        ids.add(id);
        continue;
      }
      final titles = await _client.itemsApi.getItems(
        parentId: id,
        includeItemTypes: const ['Movie', 'Series'],
        recursive: true,
      );
      for (final title
          in (titles['Items'] as List? ?? const []).whereType<Map>()) {
        if (title['Type'] == 'Series') {
          hasShows = true;
        } else {
          ids.add('${title['Id']}');
        }
      }
    }
    if (ids.isEmpty) {
      throw _NothingToAdd(
        hasShows
            ? "This collection only has TV shows, so it can't be added to a "
                  'playlist.'
            : 'This collection has no movies to add.',
      );
    }
    return ids;
  }

  Future<void> _addInBatches(String playlistId, List<String> ids) async {
    for (var i = 0; i < ids.length; i += _addBatch) {
      await _client.itemsApi.addToPlaylist(
        playlistId,
        ids.sublist(i, math.min(i + _addBatch, ids.length)),
      );
    }
  }

  void _noteAdded(String playlistId, List<String> ids) {
    markStep('added ${ids.length} to playlist');
    ItemMembershipService.instance.notifyItemAddedToPlaylist(
      widget.serverId ?? '',
      playlistId,
      ids,
    );
  }

  /// Runs one add at a time: a second OK while the server is slow would add
  /// everything again.
  Future<void> _adding(
    String target,
    String failure,
    Future<void> Function(List<String> ids) add,
  ) async {
    if (_addingTo != null) return;
    setState(() => _addingTo = target);
    try {
      final ids = await _titleIds();
      markStep('adding ${ids.length} to playlist');
      await add(ids);
      if (mounted) Navigator.pop(context, true);
    } on _NothingToAdd catch (e) {
      _refuse(e.reason);
    } catch (_) {
      if (!mounted) return;
      setState(() => _addingTo = null);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failure)));
    }
  }

  Future<void> _addToPlaylist(String playlistId) => _adding(
    playlistId,
    AppLocalizations.of(context).playlistAddFailed,
    (ids) async {
      await _addInBatches(playlistId, ids);
      _noteAdded(playlistId, ids);
    },
  );

  Future<void> _createAndAdd() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    await _adding(
      _newPlaylist,
      AppLocalizations.of(context).playlistCreateFailed,
      (ids) async {
        final result = await _client.itemsApi.createPlaylist(
          name: name,
          itemIds: ids.take(_addBatch).toList(),
        );
        final id = result['Id']?.toString() ?? '';
        if (id.isEmpty) throw StateError('No playlist came back');
        await _addInBatches(id, ids.skip(_addBatch).toList());
        _noteAdded(id, ids);
      },
    );
  }

  void _showCreateNew() {
    if (_addingTo != null) return;
    _nameController.clear();
    showFocusRestoringDialog(
      context: context,
      useRootNavigator: false,
      builder: (ctx) {
        final insets = MediaQuery.of(ctx).viewInsets;
        final hint = AppLocalizations.of(ctx).playlistName;
        final fillColor = AppColorScheme.onSurface.withValues(alpha: 0.08);
        final hintStyle = TextStyle(
          color: AppColorScheme.onSurface.withValues(alpha: 0.4),
        );
        final keyboardStyle = GetIt.instance<UserPreferences>().get(
          UserPreferences.keyboardStyle,
        );
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.only(bottom: insets.bottom),
            child: SingleChildScrollView(
              child: Container(
                constraints: const BoxConstraints(minWidth: 320, maxWidth: 440),
                decoration: TvPlayerChrome.panel(color: TvPlayerChrome.card),
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(ctx).playlistNew,
                      style: TvPlayerType.dialogTitle,
                    ),
                    const SizedBox(height: 16),
                    if (PlatformDetection.isTV)
                      Focus(
                        focusNode: _nameFocusNode,
                        autofocus: true,
                        onKeyEvent: (_, event) {
                          if (!event.isActionable) {
                            return KeyEventResult.ignored;
                          }
                          final key = event.logicalKey;
                          if (key.isSelectKey) {
                            _tvNameKey.currentState?.openKeyboard();
                            return KeyEventResult.handled;
                          }
                          if (key.isDownKey) {
                            _createFocusNode.requestFocus();
                            return KeyEventResult.handled;
                          }
                          return KeyEventResult.ignored;
                        },
                        child: ListenableBuilder(
                          listenable: _nameFocusNode,
                          builder: (_, _) => CustomTVTextField(
                            key: _tvNameKey,
                            controller: _nameController,
                            isFocused: _nameFocusNode.hasFocus,
                            inputPurpose: InputPurpose.text,
                            keyboardType: KeyboardType.alphabetic,
                            keyboardStyle: keyboardStyle,
                            hint: hint,
                            filled: true,
                            fillColor: fillColor,
                            hintStyle: hintStyle,
                            textStyle: TextStyle(
                              color: AppColorScheme.onSurface,
                            ),
                            popParentOnKeyboardClose: false,
                          ),
                        ),
                      )
                    else
                      TextField(
                        controller: _nameController,
                        autofocus: true,
                        style: TextStyle(color: AppColorScheme.onSurface),
                        decoration: InputDecoration(
                          hintText: hint,
                          hintStyle: hintStyle,
                          filled: true,
                          fillColor: fillColor,
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.circular(8),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onSubmitted: (_) {
                          Navigator.pop(ctx);
                          _createAndAdd();
                        },
                      ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            AppLocalizations.of(ctx).cancel,
                            style: TextStyle(
                              color: AppColorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          focusNode: _createFocusNode,
                          onPressed: () {
                            Navigator.pop(ctx);
                            _createAndAdd();
                          },
                          child: Text(AppLocalizations.of(ctx).playlistCreate),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final playlists = _playlists;
    final refusal = _refusal;
    if (refusal != null) {
      return TvMenuDialog(
        eyebrow: l10n.addToPlaylist,
        children: [
          TvMenuNote(refusal),
          TvMenuRow(
            focusNode: _closeFocusNode,
            icon: Icons.close,
            label: l10n.close,
            onSelect: () => Navigator.pop(context),
          ),
        ],
      );
    }
    return TvMenuDialog(
      eyebrow: l10n.addToPlaylist,
      children: [
        MenuActionRow(
          icon: Icons.add,
          label: _addingTo == _newPlaylist
              ? 'Adding…'
              : l10n.playlistCreateNew,
          autofocus: true,
          onPressed: _showCreateNew,
        ),
        if (playlists == null)
          const TvMenuBusy()
        else if (playlists.isEmpty)
          TvMenuNote(l10n.playlistNoneFound)
        else
          for (final playlist in playlists)
            MenuActionRow(
              icon: Icons.queue_music,
              label: _addingTo == playlist.id ? 'Adding…' : playlist.name,
              onPressed: () => _addToPlaylist(playlist.id),
            ),
        MenuActionRow(
          icon: Icons.close,
          label: l10n.cancel,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

class _NothingToAdd implements Exception {
  const _NothingToAdd(this.reason);

  final String reason;
}

class _PlaylistEntry {
  final String id;
  final String name;
  const _PlaylistEntry({required this.id, required this.name});
}
