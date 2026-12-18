import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:server_core/server_core.dart';

import '../../../data/models/aggregated_library.dart';
import '../../../data/repositories/user_views_repository.dart';
import '../../../data/services/plugin_sync_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../../preference/home_section_config.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/signed_in_server_features.dart';
import '../../navigation/home_refresh_bus.dart';
import '../../widgets/settings/embx_full_screen.dart';
import '../../widgets/settings/embx_settings_style.dart';
import '../../widgets/settings/preference_tiles.dart';
import '../../widgets/settings/settings_panel.dart';
import 'collection_picker_screen.dart';
import 'home_row_settings_screen.dart';
import 'home_row_toggles_screen.dart';
import 'home_sections_screen.dart';

/// Opens BK's Home Sections editor over the whole screen.
Future<void> openHomeSections(BuildContext context) =>
    pushEmbxFullScreen<void>(context, const HomeLayoutScreen());

/// BK's Home Sections editor: pages on the left (Home, Top bar, Row options),
/// the open page on the right. Each row is a card with its show/hide button;
/// Edit adds the arrows that move it. Rows with settings of their own get a
/// button that opens them. Changes save as they're made.
///
/// Everything here draws from what's saved on the device, so it opens at
/// once; only the library list waits for the server, and only on its page.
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

enum _Page { home, topBar, rowOptions }

class _HomeLayoutScreenState extends State<HomeLayoutScreen> {
  static const _saveDelay = Duration(milliseconds: 600);

  final _prefs = GetIt.instance<UserPreferences>();
  final _viewsRepo = GetIt.instance<UserViewsRepository>();
  final _sync = GetIt.instance<PluginSyncService>();

  _Page _page = _Page.home;
  bool _editing = false;

  late List<HomeSectionConfig> _rows;
  HomeSectionConfig? _mediaBar;
  Timer? _rowsTimer;

  List<AggregatedLibrary>? _libraries;
  Set<String> _hiddenLibraries = {};
  bool _librariesFailed = false;
  Timer? _librariesTimer;
  Future<void> _libraryWrites = Future.value();

  /// Each card's show/hide, up, down and settings buttons, by id, so focus
  /// stays on the button pressed as its card moves.
  final _nodes = <String, List<FocusNode>>{};

  @override
  void initState() {
    super.initState();
    _readRows();
    _syncFamilySwitches(_rows);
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
    super.dispose();
  }

  void _readRows() {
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
    final libraries = _libraries;
    if (libraries != null) _splitLibraryRows(libraries, const {});
  }

  void _openPage(_Page page) {
    if (page == _page) return;
    // Row options writes some rows itself, so Home is read again after it,
    // and anything still waiting to save from Home goes first.
    if (_rowsTimer?.isActive ?? false) {
      _rowsTimer!.cancel();
      _saveRows();
    }
    setState(() {
      if (page == _Page.home) _readRows();
      _page = page;
      _editing = false;
    });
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
    () => List.generate(4, (i) => FocusNode(debugLabel: 'home sections $id $i')),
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
    _syncFamilySwitches(saved);
    _prefs.setHomeSectionsConfig(saved);
    if (_sync.pluginAvailable) {
      _sync.pushSettings(GetIt.instance<MediaServerClient>());
    }
  }

  /// Home hides a whole family of rows (collections, genres...) when its
  /// switch is off. Here each row's own show/hide decides, so a family's
  /// switch simply follows whether any of its rows is shown.
  void _syncFamilySwitches(List<HomeSectionConfig> rows) {
    bool any(bool Function(HomeSectionConfig row) test) =>
        rows.any((r) => r.enabled && test(r));
    bool family(HomeSectionType type, HomeSectionPluginSource source) =>
        any((r) => r.isBuiltin ? r.type == type : r.pluginSource == source);
    void follow(Preference<bool> preference, bool shown) {
      if (_prefs.get(preference) != shown) _prefs.set(preference, shown);
    }

    follow(
      UserPreferences.displayCollectionsRows,
      family(HomeSectionType.collections, HomeSectionPluginSource.collections),
    );
    follow(
      UserPreferences.displayGenresRows,
      family(HomeSectionType.genres, HomeSectionPluginSource.genres),
    );
    follow(
      UserPreferences.displayPlaylistsRows,
      family(HomeSectionType.playlists, HomeSectionPluginSource.playlists),
    );
    follow(
      UserPreferences.displayFavoritesRows,
      any((r) => r.isBuiltin && r.type.name.startsWith('favorite')),
    );
    follow(
      UserPreferences.displayStudiosRows,
      any((r) => r.isBuiltin && r.type == HomeSectionType.studios),
    );
    follow(
      UserPreferences.displaySinceYouWatchedRows,
      any((r) => r.isBuiltin && r.type.sinceYouWatchedRow > 0),
    );
  }

  Future<void> _openRowSettings(HomeSectionConfig row, String title) async {
    if (_rowsTimer?.isActive ?? false) {
      _rowsTimer!.cancel();
      _saveRows();
    }
    await context.pushSettingsScreen(
      HomeRowSettingsScreen(section: row, title: title),
    );
  }

  Future<void> _addRow() async {
    final kind = await showDialog<RowItemKind>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => SettingsPickerDialog(
        title: 'Add a row',
        children: [
          for (final kind in RowItemKind.values)
            if (kind != RowItemKind.playlist || playlistsOnAnySignedInServer())
              SettingsPickerOption(
                label: kind.label,
                selected: false,
                autofocus: kind == RowItemKind.collection,
                onTap: () => Navigator.of(dialogContext).pop(kind),
              ),
        ],
      ),
    );
    if (kind == null || !mounted) return;
    final picked = await Navigator.of(context).push<({String id, String name})>(
      MaterialPageRoute(builder: (_) => RowItemPickerScreen(kind: kind)),
    );
    if (picked == null || !mounted) return;
    final row = HomeSectionConfig.pluginDynamic(
      serverId: GetIt.instance<MediaServerClient>().baseUrl,
      pluginSection: kind.section,
      pluginAdditionalData: picked.id,
      pluginDisplayText: picked.name,
      pluginSource: kind.source,
    );
    final existing = _rows.indexWhere((r) => r.stableId == row.stableId);
    setState(() {
      if (existing >= 0) _rows.removeAt(existing);
      // Under the last shown row, where it can be moved up from.
      _rows.insert(_rows.lastIndexWhere((r) => r.enabled) + 1, row);
    });
    _queueRows();
  }

  // Libraries: the server's own order and visibility, which every app signed
  // in to the account follows.

  Future<void> _loadLibraries() async {
    setState(() => _librariesFailed = false);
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

  // Layout

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Home Sections',
            style: TextStyle(
              fontSize: 29,
              height: 1.2,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 19),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 262,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                    children: [
                      for (final page in _Page.values) ...[
                        if (page != _Page.home) const SizedBox(height: 7),
                        EmbxPageButton(
                          label: _pageLabel(page),
                          active: page == _page,
                          autofocus: page == _Page.home,
                          onPressed: () => _openPage(page),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 29),
                Expanded(child: _panel(AppLocalizations.of(context))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _pageLabel(_Page page) => switch (page) {
    _Page.home => 'Home',
    _Page.topBar => 'Top bar',
    _Page.rowOptions => 'Row options',
  };

  Widget _panel(AppLocalizations l10n) {
    switch (_page) {
      case _Page.home:
        final rows = _rows.where(_listed).toList();
        return _ListPanel(
          title: 'Home',
          hint: _editing
              ? 'Move rows into your preferred order.'
              : 'Choose which rows appear on Home.',
          actions: [
            EmbxControlButton(icon: Icons.add, label: 'Add row', onPressed: _addRow),
            _editButton(rows.length),
            _doneButton(),
          ],
          itemCount: rows.length,
          keyOf: (i) => 'row:${rows[i].stableId}',
          itemBuilder: (i) {
            final row = rows[i];
            final title = _rowLabel(row, l10n);
            final id = 'row:${row.stableId}';
            return _card(
              id: id,
              title: title,
              shown: row.enabled,
              hiddenLabel: 'Hidden from Home',
              first: i == 0,
              last: i == rows.length - 1,
              onToggle: () => _toggleRow(row),
              onMove: (step, node) => _moveRow(row, step, node),
              onSettings: () => _openRowSettings(row, title),
            );
          },
        );
      case _Page.topBar:
        final libraries = _libraries;
        return _ListPanel(
          title: 'Top bar',
          hint: _editing
              ? 'Move libraries into your preferred order.'
              : 'Choose which libraries appear in the top bar.',
          actions: [_editButton(libraries?.length ?? 0), _doneButton()],
          message: libraries != null
              ? (libraries.isEmpty ? l10n.noLibrariesFound : null)
              : (_librariesFailed ? l10n.failedToLoadLibraries : 'Loading…'),
          onRetry: _librariesFailed ? _loadLibraries : null,
          itemCount: libraries?.length ?? 0,
          keyOf: (i) => 'library:${libraries![i].id}',
          itemBuilder: (i) {
            final library = libraries![i];
            return _card(
              id: 'library:${library.id}',
              title: library.name,
              shown: !_hiddenLibraries.contains(library.id),
              hiddenLabel: 'Hidden from the top bar',
              first: i == 0,
              last: i == libraries.length - 1,
              onToggle: () => _toggleLibrary(library),
              onMove: (step, node) => _moveLibrary(library, step, node),
            );
          },
        );
      case _Page.rowOptions:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _HeaderCard(
              title: 'Row options',
              hint: 'Sorting and display for Home rows.',
              actions: [_doneButton()],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: HomeRowTogglesScreen(
                embedded: true,
                leading: const [HomeRowsAllTiles()],
                trailing: [
                  const EmbxSettingsGroupTitle('Reset'),
                  EmbxSettingsRow(
                    destructive: true,
                    title: const Text('Reset Home rows to defaults'),
                    onTap: _confirmReset,
                  ),
                ],
              ),
            ),
          ],
        );
    }
  }

  Future<void> _confirmReset() async {
    final reset = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => SettingsPickerDialog(
        title: 'Reset Home rows?',
        children: [
          SettingsPickerOption(
            label: 'Reset',
            subtitle: 'Shows the default rows in their default order.',
            selected: false,
            onTap: () => Navigator.of(dialogContext).pop(true),
          ),
          SettingsPickerOption(
            label: 'Cancel',
            selected: false,
            autofocus: true,
            onTap: () => Navigator.of(dialogContext).pop(false),
          ),
        ],
      ),
    );
    if (reset != true || !mounted) return;
    _rowsTimer?.cancel();
    await _prefs.set(
      UserPreferences.mergeContinueWatchingNextUp,
      UserPreferences.mergeContinueWatchingNextUp.defaultValue,
    );
    _prefs.setHomeSectionsConfig(HomeSectionConfig.defaults());
    _readRows();
    _saveRows();
    _openPage(_Page.home);
  }

  Widget _editButton(int count) => EmbxControlButton(
    label: _editing ? 'Done Editing' : 'Edit',
    onPressed: count >= 2 ? () => setState(() => _editing = !_editing) : null,
  );

  Widget _doneButton() => EmbxControlButton(
    label: 'Done',
    onPressed: () => Navigator.of(context, rootNavigator: true).maybePop(),
  );

  Widget _card({
    required String id,
    required String title,
    required bool shown,
    required String hiddenLabel,
    required bool first,
    required bool last,
    required VoidCallback onToggle,
    required void Function(int step, FocusNode node) onMove,
    VoidCallback? onSettings,
  }) {
    final nodes = _nodesFor(id);
    const gap = SizedBox(width: 8);
    return EmbxCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Row(
          children: [
            Expanded(
              child: Opacity(
                opacity: shown ? 1 : 0.42,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                    if (!shown)
                      Text(
                        hiddenLabel,
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.25,
                          color: Colors.white.withValues(alpha: 0.6),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_editing) ...[
              gap,
              EmbxControlButton(
                icon: Icons.keyboard_arrow_up,
                tooltip: 'Move $title earlier',
                focusNode: nodes[1],
                onPressed: first ? null : () => onMove(-1, nodes[1]),
              ),
              gap,
              EmbxControlButton(
                icon: Icons.keyboard_arrow_down,
                tooltip: 'Move $title later',
                focusNode: nodes[2],
                onPressed: last ? null : () => onMove(1, nodes[2]),
              ),
            ] else if (onSettings != null) ...[
              gap,
              EmbxControlButton(
                icon: Icons.tune,
                tooltip: '$title settings',
                focusNode: nodes[3],
                onPressed: onSettings,
              ),
            ],
            gap,
            EmbxControlButton(
              icon: shown ? Icons.visibility : Icons.visibility_off,
              tooltip: shown ? 'Hide $title' : 'Show $title',
              focusNode: nodes[0],
              onPressed: onToggle,
            ),
          ],
        ),
      ),
    );
  }
}

/// A page of cards under BK's header card.
class _ListPanel extends StatelessWidget {
  const _ListPanel({
    required this.title,
    required this.hint,
    required this.actions,
    required this.itemCount,
    required this.keyOf,
    required this.itemBuilder,
    this.message,
    this.onRetry,
  });

  final String title;
  final String hint;
  final List<Widget> actions;
  final int itemCount;
  final String Function(int index) keyOf;
  final Widget Function(int index) itemBuilder;

  /// Shown in place of the cards: loading, failed or empty.
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HeaderCard(title: title, hint: hint, actions: actions),
        const SizedBox(height: 12),
        if (message != null)
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(
                      fontSize: 17,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                if (onRetry case final retry?)
                  EmbxControlButton(label: 'Retry', onPressed: retry),
              ],
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 29),
              itemCount: itemCount,
              findChildIndexCallback: (key) {
                if (key is! ValueKey<String>) return null;
                for (var i = 0; i < itemCount; i++) {
                  if (keyOf(i) == key.value) return i;
                }
                return null;
              },
              itemBuilder: (context, i) => Padding(
                key: ValueKey(keyOf(i)),
                padding: EdgeInsets.only(top: i == 0 ? 0 : 7),
                child: itemBuilder(i),
              ),
            ),
          ),
      ],
    );
  }
}

/// BK's header card: the page title over a hint, its buttons on the right.
class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.title,
    required this.hint,
    required this.actions,
  });

  final String title;
  final String hint;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => EmbxCard(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                Text(
                  hint,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.2,
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          for (final action in actions) ...[const SizedBox(width: 10), action],
        ],
      ),
    ),
  );
}
