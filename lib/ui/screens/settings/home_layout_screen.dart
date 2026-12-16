import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:moonfin_design/moonfin_design.dart';
import 'package:server_core/server_core.dart';

import '../../../data/models/aggregated_library.dart';
import '../../../data/repositories/user_views_repository.dart';
import '../../../data/services/plugin_sync_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../../preference/home_section_config.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../navigation/home_refresh_bus.dart';
import 'collection_picker_screen.dart';
import 'home_sections_screen.dart';
import 'settings_app_bar.dart';

/// Libraries and Home rows in one list each: OK shows or hides one, the
/// arrows beside it move it up or down. Each library's recently added and
/// recently released rows are rows of their own here. Changes save as they're
/// made.
class HomeLayoutScreen extends StatefulWidget {
  const HomeLayoutScreen({super.key});

  @override
  State<HomeLayoutScreen> createState() => _HomeLayoutScreenState();
}

/// Rows for features EmbX doesn't have, never offered here.
const _unoffered = {
  HomeSectionType.none,
  HomeSectionType.mediaBar,
  // Split into one row per library below.
  HomeSectionType.latestMedia,
  HomeSectionType.recentlyReleased,
  HomeSectionType.resumeAudio,
  HomeSectionType.resumeBook,
  HomeSectionType.activeRecordings,
  HomeSectionType.liveTv,
  HomeSectionType.onNow,
  HomeSectionType.audioArtists,
  HomeSectionType.audioAlbums,
  HomeSectionType.audioPlaylists,
  HomeSectionType.favoriteArtists,
  HomeSectionType.favoriteMusicVideos,
  HomeSectionType.favoriteAlbums,
  HomeSectionType.favoriteSongs,
  HomeSectionType.radarrCalendar,
  HomeSectionType.sonarrCalendar,
};

class _HomeLayoutScreenState extends State<HomeLayoutScreen> {
  static const _saveDelay = Duration(milliseconds: 600);

  final _prefs = GetIt.instance<UserPreferences>();
  final _viewsRepo = GetIt.instance<UserViewsRepository>();
  final _sync = GetIt.instance<PluginSyncService>();

  late List<HomeSectionConfig> _rows;
  HomeSectionConfig? _mediaBar;
  Timer? _rowsTimer;

  List<AggregatedLibrary>? _libraries;
  Set<String> _hiddenLibraries = {};
  bool _librariesFailed = false;
  Timer? _librariesTimer;
  Future<void> _libraryWrites = Future.value();

  /// Each entry's tile and arrows, by id, so focus stays put as it moves.
  final _nodes = <String, List<FocusNode>>{};
  final _addNode = FocusNode(debugLabel: 'layout add collection');

  @override
  void initState() {
    super.initState();
    final all = _prefs.homeSectionsConfig;
    _mediaBar = all.where((s) => s.type == HomeSectionType.mediaBar).firstOrNull;
    final rows = all.where((s) => s.type != HomeSectionType.mediaBar).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    final present = {for (final s in rows) if (s.isBuiltin) s.type};
    for (final type in HomeSectionType.values) {
      if (_offered(type) && !present.contains(type)) {
        rows.add(HomeSectionConfig(type: type, enabled: false, order: rows.length));
      }
    }
    // Shown rows first, so the hidden ones never sit between them.
    _rows = [...rows.where((r) => r.enabled), ...rows.where((r) => !r.enabled)];
    _loadLibraries();
  }

  @override
  void dispose() {
    // Backing out right after a change still keeps it.
    if (_rowsTimer?.isActive ?? false) _saveRows();
    if (_librariesTimer?.isActive ?? false) _saveLibraries();
    _rowsTimer?.cancel();
    _librariesTimer?.cancel();
    for (final nodes in _nodes.values) {
      for (final node in nodes) {
        node.dispose();
      }
    }
    _addNode.dispose();
    super.dispose();
  }

  bool _offered(HomeSectionType type) =>
      !_unoffered.contains(type) &&
      !type.name.startsWith('seerr') &&
      !type.name.startsWith('justwatch');

  /// Merged into Continue Watching, Next Up moves with it rather than alone.
  bool get _nextUpMerged =>
      _prefs.get(UserPreferences.mergeContinueWatchingNextUp);

  bool _listed(HomeSectionConfig row) {
    if (row.pluginSource == HomeSectionPluginSource.library) {
      return _libraries?.any((l) => l.id == row.pluginAdditionalData) ?? false;
    }
    if (row.isPluginDynamic) return true;
    if (row.type == HomeSectionType.nextUp && _nextUpMerged) return false;
    return _offered(row.type) && _sync.externalRowAvailable(row.type) != false;
  }

  List<FocusNode> _nodesFor(String id) => _nodes.putIfAbsent(
    id,
    () => List.generate(3, (i) => FocusNode(debugLabel: 'layout $id $i')),
  );

  void _keepInView(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = node.context;
      if (!mounted || context == null) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: const Duration(milliseconds: 150),
      );
    });
  }

  // Home rows

  void _toggleRow(HomeSectionConfig row) {
    final i = _rows.indexOf(row);
    setState(() => _rows[i] = row.copyWith(enabled: !row.enabled));
    _queueRows();
  }

  /// Moves [row] past the next listed row in [step]'s direction.
  void _moveRow(HomeSectionConfig row, int step, FocusNode node) {
    final from = _rows.indexOf(row);
    var to = from + step;
    while (to >= 0 && to < _rows.length && !_listed(_rows[to])) {
      to += step;
    }
    if (to < 0 || to >= _rows.length) return;
    setState(() => _rows.insert(to, _rows.removeAt(from)));
    _keepInView(node);
    _queueRows();
  }

  void _queueRows() {
    _rowsTimer?.cancel();
    _rowsTimer = Timer(_saveDelay, _saveRows);
  }

  void _saveRows() {
    final rows = [..._rows];
    if (_nextUpMerged) {
      final nextUp = rows.indexWhere((r) => r.type == HomeSectionType.nextUp);
      if (nextUp >= 0) {
        final moved = rows.removeAt(nextUp);
        final resume = rows.indexWhere((r) => r.type == HomeSectionType.resume);
        rows.insert(resume + 1, moved);
      }
    }
    final saved = [
      for (var i = 0; i < rows.length; i++) rows[i].copyWith(order: i),
      ?_mediaBar,
    ];
    syncHomeSectionSwitches(_prefs, saved);
    _prefs.setHomeSectionsConfig(saved);
    if (_sync.pluginAvailable) {
      _sync.pushSettings(GetIt.instance<MediaServerClient>());
    }
  }

  // Libraries: the server's own order and visibility, which every app signed
  // in to the account follows.

  Future<void> _loadLibraries() async {
    try {
      final results = await Future.wait([
        _viewsRepo.getAllViewsIncludingHidden(),
        _viewsRepo.getUserConfiguration(),
      ]);
      if (!mounted) return;
      final config = results[1] as UserConfiguration;
      final libraries = results[0] as List<AggregatedLibrary>;
      setState(() {
        _libraries = libraries;
        _hiddenLibraries = config.myMediaExcludes.toSet();
      });
      if (_splitLibraryRows(libraries, config.latestItemsExcludes.toSet())) {
        _saveRows();
      }
    } catch (_) {
      if (mounted) setState(() => _librariesFailed = true);
    }
  }

  /// Gives every library its own recently added and recently released rows,
  /// where Home had them as two blocks. The first time, they take the blocks'
  /// places and shown states; a library added later gets them after the
  /// others. True when anything was added.
  bool _splitLibraryRows(
    List<AggregatedLibrary> libraries,
    Set<String> latestExcludes,
  ) {
    final serverId = GetIt.instance<MediaServerClient>().baseUrl;
    final withRows = libraries.where((l) {
      final type = l.collectionType.toLowerCase();
      return type != 'playlists' && type != 'boxsets' && type != 'livetv';
    });
    var added = false;
    for (final section in const ['latest', 'released']) {
      final block = section == 'latest'
          ? HomeSectionType.latestMedia
          : HomeSectionType.recentlyReleased;
      final blockIndex = _rows.indexWhere((r) => r.isBuiltin && r.type == block);
      final blockShown = blockIndex >= 0 && _rows[blockIndex].enabled;
      bool isOwn(HomeSectionConfig r) =>
          r.pluginSource == HomeSectionPluginSource.library &&
          r.pluginSection == section;
      final have = {for (final r in _rows) if (isOwn(r)) r.pluginAdditionalData};
      var at = have.isEmpty
          ? (blockIndex >= 0 ? blockIndex : _rows.length)
          : _rows.lastIndexWhere(isOwn) + 1;
      for (final lib in withRows) {
        if (have.contains(lib.id)) continue;
        _rows.insert(
          at++,
          HomeSectionConfig.pluginDynamic(
            serverId: serverId,
            pluginSection: section,
            pluginAdditionalData: lib.id,
            pluginDisplayText: lib.name,
            pluginSource: HomeSectionPluginSource.library,
            enabled: have.isEmpty
                ? blockShown && !latestExcludes.contains(lib.id)
                : true,
          ),
        );
        added = true;
      }
      final i = _rows.indexWhere((r) => r.isBuiltin && r.type == block);
      if (i >= 0 && _rows[i].enabled) {
        _rows[i] = _rows[i].copyWith(enabled: false);
        added = true;
      }
    }
    return added;
  }

  void _toggleLibrary(AggregatedLibrary library) {
    setState(() {
      if (!_hiddenLibraries.remove(library.id)) {
        _hiddenLibraries.add(library.id);
      }
    });
    _queueLibraries();
  }

  void _moveLibrary(AggregatedLibrary library, int step, FocusNode node) {
    final libraries = _libraries!;
    final from = libraries.indexOf(library);
    final to = from + step;
    if (to < 0 || to >= libraries.length) return;
    setState(() => libraries.insert(to, libraries.removeAt(from)));
    _keepInView(node);
    _queueLibraries();
  }

  void _queueLibraries() {
    _librariesTimer?.cancel();
    _librariesTimer = Timer(_saveDelay, _saveLibraries);
  }

  /// The server replaces the whole configuration on a write, so each one
  /// starts from the configuration as it is now. Writes queue so a slow one
  /// can't undo a later change.
  void _saveLibraries() {
    final order = [for (final library in _libraries!) library.id];
    final hidden = _hiddenLibraries.toList();
    _libraryWrites = _libraryWrites.then((_) async {
      try {
        final config = await _viewsRepo.getUserConfiguration();
        await _viewsRepo.updateUserConfiguration(
          config.copyWith(orderedViews: order, myMediaExcludes: hidden),
        );
        homeRefreshBus.requestNowOrAfterNavigation();
        // Read back, so a server that ignores the order says so.
        final kept = [
          for (final l in await _viewsRepo.getAllViewsIncludingHidden()) l.id,
        ];
        if (_sameOrder(kept, order)) return;
        _report("Emby didn't keep the library order.");
      } catch (_) {
        _report("Couldn't save the libraries. Try again.");
      }
    });
  }

  /// Whether the libraries in both lists come in the same order.
  static bool _sameOrder(List<String> kept, List<String> wanted) =>
      const ListEquality<String>().equals(
        kept.where(wanted.contains).toList(),
        wanted.where(kept.contains).toList(),
      );

  void _report(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addCollection() async {
    final picked = await Navigator.of(context).push<({String id, String name})>(
      MaterialPageRoute(builder: (_) => const CollectionPickerScreen()),
    );
    if (picked == null || !mounted) return;
    final row = HomeSectionConfig.pluginDynamic(
      serverId: GetIt.instance<MediaServerClient>().baseUrl,
      pluginSection: 'collection',
      pluginAdditionalData: picked.id,
      pluginDisplayText: picked.name,
      pluginSource: HomeSectionPluginSource.collections,
    );
    final existing = _rows.indexWhere((r) => r.stableId == row.stableId);
    setState(() {
      if (existing >= 0) _rows.removeAt(existing);
      // Under the last shown row, where it can be moved up from.
      _rows.insert(_rows.lastIndexWhere((r) => r.enabled) + 1, row);
    });
    _prefs.set(UserPreferences.displayCollectionsRows, true);
    _queueRows();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final libraries = _libraries;
    final rows = _rows.where(_listed).toList();
    return Scaffold(
      appBar: buildSettingsAppBar(context, const Text('Home layout')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 48),
        children: [
          const _Hint(),
          const _Header('Libraries in the top bar'),
          if (libraries == null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: _librariesFailed
                  ? Text(l10n.failedToLoadLibraries)
                  : const Center(child: CircularProgressIndicator()),
            )
          else
            for (var i = 0; i < libraries.length; i++)
              _entry(
                id: 'library:${libraries[i].id}',
                label: libraries[i].name,
                shown: !_hiddenLibraries.contains(libraries[i].id),
                first: i == 0,
                last: i == libraries.length - 1,
                autofocus: i == 0,
                onToggle: () => _toggleLibrary(libraries[i]),
                onMove: (step, node) => _moveLibrary(libraries[i], step, node),
              ),
          const _Header('Home rows'),
          for (var i = 0; i < rows.length; i++)
            _entry(
              id: 'row:${rows[i].stableId}',
              label: _rowLabel(rows[i], l10n),
              shown: rows[i].enabled,
              first: i == 0,
              last: i == rows.length - 1,
              autofocus: libraries != null && libraries.isEmpty && i == 0,
              onToggle: () => _toggleRow(rows[i]),
              onMove: (step, node) => _moveRow(rows[i], step, node),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _Pressable(
              node: _addNode,
              onPressed: _addCollection,
              builder: (focused) => Row(
                children: [
                  Icon(
                    Icons.add,
                    color: focused
                        ? AppColorScheme.selectedContent
                        : AppColorScheme.onSurface,
                  ),
                  const SizedBox(width: 14),
                  Text(
                    'Add a collection',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      color: focused
                          ? AppColorScheme.selectedContent
                          : AppColorScheme.onSurface,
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

  String _rowLabel(HomeSectionConfig row, AppLocalizations l10n) {
    if (row.pluginSource == HomeSectionPluginSource.library) {
      final name =
          _libraries?.firstWhereOrNull((l) => l.id == row.pluginAdditionalData)?.name ??
          row.pluginDisplayText ??
          '';
      return row.pluginSection == 'released'
          ? l10n.recentlyReleasedLibraryName(name)
          : l10n.latestLibraryName(name);
    }
    if (row.isPluginDynamic) {
      final text = row.pluginDisplayText;
      return text != null && text.isNotEmpty ? text : (row.pluginSection ?? '');
    }
    if (row.type == HomeSectionType.resume) return l10n.continueWatching;
    return homeSectionTypeLabel(row.type, l10n);
  }

  Widget _entry({
    required String id,
    required String label,
    required bool shown,
    required bool first,
    required bool last,
    required bool autofocus,
    required VoidCallback onToggle,
    required void Function(int step, FocusNode node) onMove,
  }) {
    final nodes = _nodesFor(id);
    return Padding(
      key: ValueKey(id),
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: _Pressable(
              node: nodes[0],
              autofocus: autofocus,
              onPressed: onToggle,
              builder: (focused) => Row(
                children: [
                  Icon(
                    shown ? Icons.check_box : Icons.check_box_outline_blank,
                    size: 24,
                    color: focused
                        ? AppColorScheme.selectedContent
                        : shown
                        ? AppColorScheme.accent
                        : AppColorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        color: focused
                            ? AppColorScheme.selectedContent
                            : AppColorScheme.onSurface.withValues(
                                alpha: shown ? 1 : 0.55,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _Arrow(
            node: nodes[1],
            icon: Icons.keyboard_arrow_up,
            enabled: !first,
            onPressed: () => onMove(-1, nodes[1]),
          ),
          const SizedBox(width: 6),
          _Arrow(
            node: nodes[2],
            icon: Icons.keyboard_arrow_down,
            enabled: !last,
            onPressed: () => onMove(1, nodes[2]),
          ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
    child: Text(
      'OK shows or hides. Use the arrows on the right to move.',
      style: TextStyle(
        fontSize: 14,
        color: AppColorScheme.onSurface.withValues(alpha: 0.6),
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        color: AppColorScheme.onSurface.withValues(alpha: 0.7),
      ),
    ),
  );
}

class _Arrow extends StatelessWidget {
  const _Arrow({
    required this.node,
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });

  final FocusNode node;
  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _Pressable(
    node: node,
    onPressed: enabled ? onPressed : null,
    square: true,
    builder: (focused) => Icon(
      icon,
      size: 26,
      color: focused
          ? AppColorScheme.selectedContent
          : AppColorScheme.onSurface.withValues(alpha: enabled ? 0.8 : 0.25),
    ),
  );
}

/// A focusable, pressable surface that fills with the theme's selection
/// colour while focused.
class _Pressable extends StatelessWidget {
  const _Pressable({
    required this.node,
    required this.onPressed,
    required this.builder,
    this.autofocus = false,
    this.square = false,
  });

  final FocusNode node;
  final VoidCallback? onPressed;
  final Widget Function(bool focused) builder;
  final bool autofocus;
  final bool square;

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: node,
    autofocus: autofocus,
    onKeyEvent: (_, event) {
      if (event is KeyDownEvent && event.logicalKey.isSelectKey) {
        onPressed?.call();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
    child: ListenableBuilder(
      listenable: node,
      builder: (context, _) {
        final focused = node.hasFocus;
        return GestureDetector(
          onTap: onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            height: 48,
            width: square ? 48 : null,
            alignment: square ? Alignment.center : null,
            padding: square
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: focused
                  ? AppColorScheme.selectedFill
                  : AppColorScheme.onSurface.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(10),
            ),
            child: builder(focused),
          ),
        );
      },
    ),
  );
}
