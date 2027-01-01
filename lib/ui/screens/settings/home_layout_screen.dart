import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:server_core/server_core.dart';

import '../../../data/models/aggregated_library.dart';
import '../../../data/repositories/user_views_repository.dart';
import '../../../data/services/plugin_sync_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../../data/services/default_home.dart';
import '../../../preference/home_layout_export.dart';
import '../../../preference/home_section_config.dart';
import '../../../preference/library_page_layout.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/embx_build.dart';
import '../../../util/pc_words.dart';
import '../../../util/platform_detection.dart';
import '../../../util/signed_in_server_features.dart';
import '../../navigation/home_refresh_bus.dart';
import '../../widgets/overlay_sheet.dart';
import '../../widgets/settings/embx_full_screen.dart';
import '../../widgets/settings/embx_settings_style.dart';
import '../../widgets/settings/preference_tiles.dart';
import 'collection_picker_screen.dart';
import 'home_sections_screen.dart';

/// Opens BK's Home Sections editor over the whole screen.
Future<void> openHomeSections(BuildContext context) =>
    pushEmbxFullScreen<void>(context, const HomeLayoutScreen());

/// BK's Home Sections editor: pages on the left (Home, Library menus, then
/// each
/// library with a Recommended page), the open page on the right. Each row is a card with its show/hide button; Edit adds the
/// arrows that move it, and a bin on the Home rows that can be taken off the
/// list. Changes save as they're made.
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
  HomeSectionType.activeRecordings,
  HomeSectionType.liveTv,
  HomeSectionType.onNow,
  HomeSectionType.favoriteMusicVideos,
};

enum _Page { home, topBar, library }

bool get _onPhone => PlatformDetection.useMobileUi;

/// The narrowest window with room for the pages beside the open one.
const _besideWidth = 640.0;

class _HomeLayoutScreenState extends State<HomeLayoutScreen> {
  static const _saveDelay = Duration(milliseconds: 600);

  final _prefs = GetIt.instance<UserPreferences>();
  final _viewsRepo = GetIt.instance<UserViewsRepository>();
  final _sync = GetIt.instance<PluginSyncService>();

  _Page _page = _Page.home;

  /// The library whose page is open, on [_Page.library].
  AggregatedLibrary? _library;
  bool _editing = false;

  /// The viewer has set up Home themselves, so the default leaves it alone.
  late bool _ownHome = !_prefs.get(UserPreferences.defaultHomeFollowed);

  final _editFocus = FocusNode(debugLabel: 'home sections edit');
  final _doneFocus = FocusNode(debugLabel: 'home sections done');
  final _layoutFocus = FocusNode(debugLabel: 'home sections layout');
  final _nextUpFocus = FocusNode(debugLabel: 'home sections next up');
  final _addRowFocus = FocusNode(debugLabel: 'home sections add row');
  final _exportFocus = FocusNode(debugLabel: 'home sections export');
  final _opensOnFocus = FocusNode(debugLabel: 'home sections opens on');
  final _useForAllFocus = FocusNode(debugLabel: 'home sections use for all');

  late List<HomeSectionConfig> _rows;
  HomeSectionConfig? _mediaBar;
  Timer? _rowsTimer;

  List<AggregatedLibrary>? _libraries;
  Set<String> _hiddenLibraries = {};
  bool _librariesFailed = false;
  Timer? _librariesTimer;
  Future<void> _libraryWrites = Future.value();

  /// Each card's up, down, remove and show/hide buttons, left to right, by id, so
  /// focus stays on the button pressed as its card moves.
  final _nodes = <String, List<FocusNode>>{};

  @override
  void initState() {
    super.initState();
    _readRows();
    syncHomeFamilySwitches(_prefs, _rows);
    _loadLibraries();
  }

  @override
  void dispose() {
    // Backing out right after a change still keeps it.
    if (_rowsTimer?.isActive ?? false) _saveRows();
    if (_librariesTimer?.isActive ?? false) _saveLibraries();
    _rowsTimer?.cancel();
    _librariesTimer?.cancel();
    for (final node in [
      _editFocus,
      _doneFocus,
      _layoutFocus,
      _nextUpFocus,
      _addRowFocus,
      _exportFocus,
      _opensOnFocus,
      _useForAllFocus,
      ..._nodes.values.flattened,
    ]) {
      node.dispose();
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

  void _openPage(_Page page, [AggregatedLibrary? library]) {
    if (page == _page && library?.id == _library?.id) return;
    setState(() {
      _page = page;
      _library = library;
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

  /// The open page's buttons, a line for the header and for each card.
  List<List<FocusNode>> _lines(Iterable<String> cardIds) => [
    [_editFocus, if (_page == _Page.home && isEmbxLab) _exportFocus, _doneFocus],
    if (_page == _Page.home) ...[
      [_layoutFocus],
      [_nextUpFocus],
      [_addRowFocus],
    ],
    if (_page == _Page.library) ...[
      [_opensOnFocus],
      [_useForAllFocus],
    ],
    for (final id in cardIds) _nodesFor(id),
  ];

  /// Up and Down go one line at a time, staying in the same column counted
  /// from the right. The buttons differ in width, so picking the nearest one
  /// on screen would skip lines.
  KeyEventResult _onPanelKey(KeyEvent event, List<List<FocusNode>> lines) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowUp => -1,
      _ => 0,
    };
    if (step == 0) return KeyEventResult.ignored;
    final from = lines.indexWhere((line) => line.any((n) => n.hasPrimaryFocus));
    if (from < 0) return KeyEventResult.ignored;
    final column = lines[from].reversed.toList().indexWhere(
      (n) => n.hasPrimaryFocus,
    );
    final to = from + step;
    if (to < 0 || to >= lines.length) return KeyEventResult.ignored;
    final target = lines[to].reversed
        .take(column + 1)
        // A button scrolled away or hidden has no parent.
        .lastWhereOrNull((n) => n.parent != null && n.canRequestFocus);
    if (target == null) return KeyEventResult.ignored;
    FocusTraversalPolicy.defaultTraversalRequestFocusCallback(
      target,
      alignmentPolicy: step > 0
          ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
          : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
    return KeyEventResult.handled;
  }

  // Home rows

  void _toggleRow(HomeSectionConfig row) {
    final i = _rows.indexOf(row);
    setState(() => _rows[i] = row.copyWith(enabled: !row.enabled));
    _queueRows();
  }

  /// Rows picked with Add row or an external list, from the viewer or the
  /// default Home. EmbX adds the built-in and library rows itself, so those
  /// can only be hidden.
  bool _removable(HomeSectionConfig row) =>
      row.isPluginDynamic &&
      row.pluginSource != HomeSectionPluginSource.library;

  Future<void> _removeRow(HomeSectionConfig row, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => SettingsPickerDialog(
        title: 'Remove $title from Home?',
        children: [
          SettingsPickerOption(
            label: 'Keep',
            selected: false,
            autofocus: true,
            onTap: () => Navigator.of(dialogContext).pop(false),
          ),
          SettingsPickerOption(
            label: 'Remove',
            selected: false,
            onTap: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final listed = _rows.where(_listed).toList();
    final at = listed.indexOf(row);
    if (at < 0) return;
    listed.removeAt(at);
    setState(() => _rows.remove(row));
    _queueRows();

    // Focus goes to the same button on the row that moved up into its place.
    final next = listed.isEmpty
        ? null
        : listed[at.clamp(0, listed.length - 1)];
    final target = next == null
        ? _addRowFocus
        : _nodesFor('row:${next.stableId}')[_removable(next) ? 2 : 3];
    final removed = _nodes.remove('row:${row.stableId}');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final node in removed ?? const <FocusNode>[]) {
        node.dispose();
      }
      if (!mounted) return;
      target.requestFocus();
      _keepInView(target);
    });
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
    _prefs.homeEdited();
    if (!_ownHome) setState(() => _ownHome = true);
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
    syncHomeFamilySwitches(_prefs, saved);
    _prefs.setHomeSectionsConfig(saved);
    if (_sync.pluginAvailable) {
      _sync.pushSettings(GetIt.instance<MediaServerClient>());
    }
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
      _rows.insert(0, row);
    });
    _queueRows();
  }

  /// Back to the BingeKings Home, replacing the rows here once confirmed.
  Future<void> _useDefaultHome() async {
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => SettingsPickerDialog(
        title: 'Replace your Home?',
        children: [
          SettingsPickerOption(
            label: 'Keep Mine',
            selected: false,
            autofocus: true,
            onTap: () => Navigator.of(dialogContext).pop(false),
          ),
          SettingsPickerOption(
            label: 'Use Default',
            selected: false,
            onTap: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (_rowsTimer?.isActive ?? false) {
      _rowsTimer!.cancel();
      _saveRows();
    }
    final restored = await DefaultHome.restore(_prefs);
    if (!mounted) return;
    if (!restored) {
      _report("Couldn't get the BingeKings Home. Yours is unchanged.");
      return;
    }
    setState(() {
      _ownHome = false;
      _readRows();
    });
    _report('Home now follows BingeKings.');
  }

  /// Lab only: this Home as QR codes to photograph, from which the default
  /// for new installs is made.
  Future<void> _exportLayout() async {
    if (_rowsTimer?.isActive ?? false) {
      _rowsTimer!.cancel();
      _saveRows();
    }
    final parts = exportHomeLayout(_prefs);
    var shown = 0;
    await showFocusRestoringDialog<void>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => withBackClose(
        dialogContext,
        StatefulBuilder(
          builder: (_, rebuild) => _ExportCode(
            data: parts[shown],
            label: 'Code ${shown + 1} of ${parts.length}',
            last: shown == parts.length - 1,
            onNext: () => shown == parts.length - 1
                ? Navigator.of(dialogContext).pop()
                : rebuild(() => shown++),
          ),
        ),
      ),
    );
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

  // Library pages

  /// The libraries with a page to set up, without those off the top bar.
  Iterable<AggregatedLibrary> get _pagedLibraries =>
      (_libraries ?? const <AggregatedLibrary>[]).where(
        (l) =>
            LibraryPageLayout.offeredFor(l.collectionType, l.name) &&
            !_hiddenLibraries.contains(l.id),
      );

  Future<void> _setLibraryPage(LibraryPageLayout layout) async {
    await _prefs.setLibraryPage(_library!.id, layout);
    if (mounted) setState(() {});
  }

  void _toggleLibraryRow(LibraryPageLayout layout, LibraryPageRow row) =>
      _setLibraryPage(
        layout.copyWith(
          hidden: layout.hidden.contains(row)
              ? layout.hidden.difference({row})
              : {...layout.hidden, row},
        ),
      );

  /// Moves [row] past the next one this library lists in [step]'s direction.
  Future<void> _moveLibraryRow(
    LibraryPageLayout layout,
    LibraryPageRow row,
    int step,
    FocusNode node,
  ) async {
    final listed = layout.rowsFor(_library!.collectionType);
    final to = listed.indexOf(row) + step;
    if (to < 0 || to >= listed.length) return;
    final target = layout.rows.indexOf(listed[to]);
    await _setLibraryPage(
      layout.copyWith(
        rows: [...layout.rows]
          ..remove(row)
          ..insert(target, row),
      ),
    );
    _keepInView(node);
  }

  Future<void> _useForAllLibraries(LibraryPageLayout layout) async {
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => SettingsPickerDialog(
        title: 'Use this page for all libraries?',
        children: [
          SettingsPickerOption(
            label: 'Cancel',
            selected: false,
            autofocus: true,
            onTap: () => Navigator.of(dialogContext).pop(false),
          ),
          SettingsPickerOption(
            label: 'Apply',
            selected: false,
            onTap: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _prefs.setEveryLibraryPage(layout);
    if (!mounted) return;
    setState(() {});
    _report('Every library now uses this page.');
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
  Widget build(BuildContext context) => _onPhone ? _phone() : _tv();

  /// A phone's: the pages in a strip over the open one, or beside it where
  /// there's room.
  Widget _phone() => Scaffold(
    body: LayoutBuilder(
      builder: (context, constraints) {
        final beside = constraints.maxWidth >= _besideWidth;
        final pages = [
          for (final (label, page, library) in [
            ('Home', _Page.home, null),
            ('Libraries', _Page.topBar, null),
            for (final l in _pagedLibraries) (l.name, _Page.library, l),
          ])
            _PageTab(
              key: ValueKey(library?.id ?? page),
              label: label,
              active: page == _page && library?.id == _library?.id,
              onPressed: () => _openPage(page, library),
            ),
        ];
        final panel = Expanded(child: _panel(AppLocalizations.of(context)));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () =>
                      Navigator.of(context, rootNavigator: true).maybePop(),
                ),
                const SizedBox(width: 4),
                const Expanded(
                  child: Text(
                    'Home Sections',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (beside)
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 190,
                      child: ListView.separated(
                        padding: EdgeInsets.only(
                          bottom: 16 + MediaQuery.viewPaddingOf(context).bottom,
                        ),
                        itemCount: pages.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, i) => pages[i],
                      ),
                    ),
                    const SizedBox(width: 16),
                    panel,
                  ],
                ),
              )
            else ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(spacing: 8, children: pages),
              ),
              const SizedBox(height: 12),
              panel,
            ],
          ],
        );
      },
    ),
  );

  Widget _tv() {
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (PlatformDetection.isPc) ...[
                EmbxPcBack(
                  onPressed: () =>
                      Navigator.of(context, rootNavigator: true).maybePop(),
                ),
                const SizedBox(width: 14),
              ],
              const Text(
                'Home Sections',
                style: TextStyle(
                  fontSize: 29,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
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
                      EmbxPageButton(
                        label: 'Home',
                        active: _page == _Page.home,
                        autofocus: true,
                        onPressed: () => _openPage(_Page.home),
                      ),
                      const SizedBox(height: 7),
                      EmbxPageButton(
                        label: 'Library menus',
                        active: _page == _Page.topBar,
                        onPressed: () => _openPage(_Page.topBar),
                      ),
                      if (_pagedLibraries.isNotEmpty)
                        const Divider(
                          height: 19,
                          color: EmbxSettingsMetrics.divider,
                        ),
                      for (final library in _pagedLibraries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: EmbxPageButton(
                            key: ValueKey(library.id),
                            label: library.name,
                            active: library.id == _library?.id,
                            onPressed: () => _openPage(_Page.library, library),
                          ),
                        ),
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
            _editButton(rows.length),
            if (isEmbxLab && !_onPhone)
              EmbxControlButton(
                focusNode: _exportFocus,
                label: 'Export',
                onPressed: _exportLayout,
              ),
            ?_doneButton(),
          ],
          onKey: (event) => _onPanelKey(
            event,
            _lines([for (final row in rows) 'row:${row.stableId}']),
          ),
          leads: [_homeLayoutCard(), _nextUpCard(), _addRowCard()],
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
              onRemove: _removable(row) ? () => _removeRow(row, title) : null,
              removeColumn: rows.any(_removable),
            );
          },
        );
      case _Page.topBar:
        final libraries = _libraries;
        return _ListPanel(
          title: _onPhone ? 'Libraries' : 'Library menus',
          hint: _editing
              ? 'Move libraries into your preferred order.'
              : _onPhone
              ? 'Choose which libraries EmbX shows.'
              : 'Choose which libraries appear in the menus at the top.',
          actions: [_editButton(libraries?.length ?? 0), ?_doneButton()],
          onKey: (event) => _onPanelKey(
            event,
            _lines([for (final l in libraries ?? const []) 'library:${l.id}']),
          ),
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
              hiddenLabel: _onPhone ? 'Hidden' : 'Hidden from the menus',
              first: i == 0,
              last: i == libraries.length - 1,
              onToggle: () => _toggleLibrary(library),
              onMove: (step, node) => _moveLibrary(library, step, node),
            );
          },
        );
      case _Page.library:
        return _libraryPanel(_library!, l10n);
    }
  }

  Widget _libraryPanel(AggregatedLibrary library, AppLocalizations l10n) {
    final layout = _prefs.libraryPage(library.id);
    final rows = layout.rowsFor(library.collectionType);
    String idOf(LibraryPageRow row) => 'page:${library.id}:${row.name}';
    return _ListPanel(
      title: library.name,
      hint: _editing
          ? 'Move rows into your preferred order.'
          : "Choose which rows appear on this library's page.",
      actions: [_editButton(rows.length), ?_doneButton()],
      onKey: (event) => _onPanelKey(event, _lines(rows.map(idOf))),
      leads: [_opensOnCard(layout), _useForAllCard(layout)],
      itemCount: rows.length,
      keyOf: (i) => idOf(rows[i]),
      itemBuilder: (i) {
        final row = rows[i];
        return _card(
          id: idOf(row),
          title: switch (row) {
            LibraryPageRow.resume => l10n.continueWatching,
            LibraryPageRow.nextUp => l10n.nextUp,
            LibraryPageRow.recentlyAdded => l10n.recentlyAdded,
            LibraryPageRow.recentlyReleased => l10n.recentlyReleased,
            LibraryPageRow.topRated => l10n.siloSectionTopRated,
          },
          shown: !layout.hidden.contains(row),
          hiddenLabel: 'Hidden from this page',
          first: i == 0,
          last: i == rows.length - 1,
          onToggle: () => _toggleLibraryRow(layout, row),
          onMove: (step, node) => _moveLibraryRow(layout, row, step, node),
        );
      },
    );
  }

  Widget _opensOnCard(LibraryPageLayout layout) {
    final browse = layout.opensOn == LibraryPageView.browse;
    return _settingCard(
      title: 'Opens on',
      caption: pcWords(
        'Press OK to switch between Recommended and Browse.',
      ),
      button: EmbxControlButton(
        focusNode: _opensOnFocus,
        label: browse ? 'Browse' : 'Recommended',
        onPressed: () => _setLibraryPage(
          layout.copyWith(
            opensOn: browse
                ? LibraryPageView.recommended
                : LibraryPageView.browse,
          ),
        ),
      ),
    );
  }

  Widget _useForAllCard(LibraryPageLayout layout) => _settingCard(
    title: 'Use for all libraries',
    caption: 'Copies this page, and what it opens on, to every library.',
    button: EmbxControlButton(
      focusNode: _useForAllFocus,
      label: 'Apply',
      onPressed: () => _useForAllLibraries(layout),
    ),
  );

  /// Whose Home this is: the viewer's own, which nothing else changes, or the
  /// default one, which updates by itself until they change it.
  Widget _homeLayoutCard() => _settingCard(
    title: 'Home layout',
    caption: _ownHome
        ? "Locked. Updates won't change it."
        : 'Updates by itself. Change any row and it becomes yours.',
    button: EmbxControlButton(
      focusNode: _layoutFocus,
      label: _ownHome ? 'Yours' : 'Default',
      onPressed: _ownHome
          ? _useDefaultHome
          : () => _report('Change any row and Home becomes yours.'),
    ),
  );

  /// BK's choice of where Next Up goes: inside Continue Watching or its own
  /// row.
  Widget _nextUpCard() {
    final merged = _nextUpMerged;
    return _settingCard(
      title: 'Next up episodes',
      wideButton: true,
      button: EmbxControlButton(
        focusNode: _nextUpFocus,
        label: merged ? 'With Continue Watching' : 'Separate row',
        onPressed: () async {
          await _prefs.set(
            UserPreferences.mergeContinueWatchingNextUp,
            !merged,
          );
          if (!mounted) return;
          setState(() {});
          _queueRows();
        },
      ),
    );
  }

  Widget _addRowCard() => _settingCard(
    title: 'Add row',
    button: EmbxControlButton(
      focusNode: _addRowFocus,
      icon: Icons.add,
      tooltip: 'Add row',
      onPressed: _addRow,
    ),
  );

  /// A [wideButton] goes under the words where a phone is too narrow for both.
  Widget _settingCard({
    required String title,
    required Widget button,
    String? caption,
    bool wideButton = false,
  }) {
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: _onPhone ? EmbxPhoneMetrics.textSize : 17,
            height: 1.2,
            fontWeight: FontWeight.w500,
            color: Colors.white,
          ),
        ),
        if (caption != null)
          Text(
            caption,
            style: TextStyle(
              fontSize: _onPhone ? EmbxPhoneMetrics.captionSize : 14,
              height: 1.3,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          ),
      ],
    );
    return EmbxCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: _onPhone && wideButton
            ? OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                overflowSpacing: 8,
                children: [words, button],
              )
            : Row(
                children: [
                  Expanded(child: words),
                  if (_onPhone) const SizedBox(width: 10),
                  button,
                ],
              ),
      ),
    );
  }

  Widget _editButton(int count) => EmbxControlButton(
    focusNode: _editFocus,
    label: _editing ? 'Done Editing' : 'Edit',
    onPressed: count >= 2 ? () => setState(() => _editing = !_editing) : null,
  );

  /// None on a phone, whose Back button sits above.
  Widget? _doneButton() => _onPhone
      ? null
      : EmbxControlButton(
          focusNode: _doneFocus,
          label: 'Done',
          onPressed: () =>
              Navigator.of(context, rootNavigator: true).maybePop(),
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
    VoidCallback? onRemove,
    bool removeColumn = false,
  }) {
    final nodes = _nodesFor(id);
    const gap = SizedBox(width: 8);
    final remove = onRemove == null
        ? null
        : EmbxControlButton(
            icon: Icons.delete_outline,
            tooltip: 'Remove $title',
            focusNode: nodes[2],
            onPressed: onRemove,
          );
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
                      maxLines: _onPhone ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: _onPhone ? EmbxPhoneMetrics.textSize : 17,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                    if (!shown)
                      Text(
                        hiddenLabel,
                        style: TextStyle(
                          fontSize: _onPhone ? EmbxPhoneMetrics.captionSize : 17,
                          height: 1.25,
                          color: Colors.white.withValues(alpha: 0.6),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_editing) ...[
              // First on a phone, so the arrows line up at the end.
              if (_onPhone && remove != null) ...[gap, remove],
              gap,
              EmbxControlButton(
                icon: Icons.keyboard_arrow_up,
                tooltip: 'Move $title earlier',
                focusNode: nodes[0],
                onPressed: first ? null : () => onMove(-1, nodes[0]),
              ),
              gap,
              EmbxControlButton(
                icon: Icons.keyboard_arrow_down,
                tooltip: 'Move $title later',
                focusNode: nodes[1],
                onPressed: last ? null : () => onMove(1, nodes[1]),
              ),
              if (!_onPhone && remove != null) ...[
                gap,
                remove,
              ] else if (!_onPhone && removeColumn) ...[
                // Keeps the arrows in line with the rows that have a bin.
                gap,
                const SizedBox(width: EmbxControlButton.size),
              ],
            ],
            // A phone has no room for it beside the arrows.
            if (!_onPhone || !_editing) ...[
              gap,
              EmbxControlButton(
                icon: shown ? Icons.visibility : Icons.visibility_off,
                tooltip: shown ? 'Hide $title' : 'Show $title',
                focusNode: nodes[3],
                onPressed: onToggle,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One page in a phone's strip or column of them.
class _PageTab extends StatelessWidget {
  const _PageTab({
    super.key,
    required this.label,
    required this.active,
    required this.onPressed,
  });

  final String label;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: active,
    button: true,
    child: Material(
      color: active
          ? EmbxSettingsMetrics.focusedFill
          : Colors.white.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44, maxWidth: 220),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          // Widens to the column, and hugs the name in the strip.
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: EmbxPhoneMetrics.textSize,
              height: 1.45,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color: active ? EmbxSettingsMetrics.focusedText : Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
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
    required this.onKey,
    this.leads = const [],
    this.message,
    this.onRetry,
  });

  final String title;
  final String hint;
  final List<Widget> actions;
  final int itemCount;
  final String Function(int index) keyOf;
  final Widget Function(int index) itemBuilder;

  final KeyEventResult Function(KeyEvent event) onKey;

  /// Cards above the list's own, scrolling with them, as BK's Next Up choice
  /// does.
  final List<Widget> leads;

  /// Shown in place of the cards: loading, failed or empty.
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) => onKey(event),
      child: Column(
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
                padding: EdgeInsets.only(
                  bottom:
                      29 +
                      (_onPhone
                          ? MediaQuery.viewPaddingOf(context).bottom
                          : 0),
                ),
                itemCount: leads.length + itemCount,
                findChildIndexCallback: (key) {
                  if (key is! ValueKey<String>) return null;
                  for (var i = 0; i < itemCount; i++) {
                    if (keyOf(i) == key.value) return leads.length + i;
                  }
                  return null;
                },
                itemBuilder: (context, index) {
                  final i = index - leads.length;
                  return Padding(
                    key: i < 0 ? null : ValueKey(keyOf(i)),
                    padding: EdgeInsets.only(top: index == 0 ? 0 : 7),
                    child: i < 0 ? leads[index] : itemBuilder(i),
                  );
                },
              ),
            ),
        ],
      ),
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
                    fontSize: _onPhone ? EmbxPhoneMetrics.captionSize : 17,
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

/// One QR code of the exported layout, as large as the screen allows.
class _ExportCode extends StatelessWidget {
  const _ExportCode({
    required this.data,
    required this.label,
    required this.last,
    required this.onNext,
  });

  final String data;
  final String label;
  final bool last;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => Center(
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(19),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: AspectRatio(
                aspectRatio: 1,
                child: QrImageView(
                  data: data,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                  padding: EdgeInsets.zero,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: const TextStyle(fontSize: 17, color: Colors.black),
            ),
            const SizedBox(height: 8),
            ColoredBox(
              color: Colors.black,
              child: EmbxControlButton(
                label: last ? 'Done' : 'Next',
                autofocus: true,
                onPressed: onNext,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
