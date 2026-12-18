import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:moonfin_design/moonfin_design.dart';
import 'package:server_core/server_core.dart';

import '../../../preference/home_section_config.dart';
import '../../../preference/user_preferences.dart';
import '../../widgets/settings/embx_settings_style.dart';
import 'settings_app_bar.dart';

/// What a picked Home row shows: one collection, genre or playlist.
enum RowItemKind {
  collection('Collection', 'collection', HomeSectionPluginSource.collections),
  genre('Genre', 'genre', HomeSectionPluginSource.genres),
  playlist('Playlist', 'playlist', HomeSectionPluginSource.playlists);

  const RowItemKind(this.label, this.section, this.source);

  final String label;
  final String section;
  final HomeSectionPluginSource source;
}

/// Picks one of the server's collections, genres or playlists, by search or
/// from the first ones in name order. Pops with its id and name.
class RowItemPickerScreen extends StatefulWidget {
  const RowItemPickerScreen({super.key, required this.kind});

  final RowItemKind kind;

  @override
  State<RowItemPickerScreen> createState() => _RowItemPickerScreenState();
}

class _RowItemPickerScreenState extends State<RowItemPickerScreen> {
  /// A server can hold thousands of collections; past this, search narrows.
  static const _limit = 250;

  final _client = GetIt.instance<MediaServerClient>();
  final _search = TextEditingController();
  Timer? _debounce;
  List<({String id, String name})>? _results;
  bool _failed = false;
  int _query = 0;

  /// Genres come all at once and are searched on the device.
  List<({String id, String name})>? _allGenres;

  String get _noun => widget.kind.label.toLowerCase();

  @override
  void initState() {
    super.initState();
    _load('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _load(text));
  }

  static List<({String id, String name})> _items(Map<String, dynamic> response) => [
    for (final item in response['Items'] as List? ?? const [])
      if (item is Map && item['Id'] != null && item['Name'] != null)
        (id: item['Id'].toString(), name: item['Name'].toString()),
  ];

  Future<void> _load(String text) async {
    final query = ++_query;
    final term = text.trim();
    try {
      final List<({String id, String name})> results;
      if (widget.kind == RowItemKind.genre) {
        final genres = _allGenres ??= _items(
          await _client.itemsApi.getGenres(
            sortBy: 'SortName',
            sortOrder: 'Ascending',
            recursive: true,
            limit: _limit,
            includeItemTypes: GetIt.instance<UserPreferences>()
                .get(UserPreferences.genresRowItemFilter)
                .includeItemTypes,
          ),
        );
        final lower = term.toLowerCase();
        results = [
          for (final genre in genres)
            if (lower.isEmpty || genre.name.toLowerCase().contains(lower)) genre,
        ];
      } else {
        results = _items(
          await _client.itemsApi.getItems(
            includeItemTypes: [
              widget.kind == RowItemKind.collection ? 'BoxSet' : 'Playlist',
            ],
            recursive: true,
            sortBy: 'SortName',
            searchTerm: term.isEmpty ? null : term,
            limit: _limit,
            enableTotalRecordCount: false,
          ),
        );
      }
      if (!mounted || query != _query) return;
      setState(() {
        _failed = false;
        _results = results;
      });
    } catch (_) {
      if (mounted && query == _query) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    final message = results == null
        ? (_failed ? "Couldn't load ${_noun}s. Try again." : 'Loading…')
        : (results.isEmpty ? 'No ${_noun}s match.' : null);
    return Scaffold(
      appBar: buildSettingsAppBar(context, Text('Add a $_noun row')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: EmbxSettingsMetrics.rowMaxWidth,
              ),
              child: TextField(
                controller: _search,
                onChanged: _onChanged,
                onSubmitted: _load,
                textInputAction: TextInputAction.search,
                style: const TextStyle(
                  fontSize: EmbxSettingsMetrics.textSize,
                  color: Colors.white,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(
                    Icons.search,
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                  hintText: 'Search ${_noun}s',
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.07),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      EmbxSettingsMetrics.rowRadius,
                    ),
                    borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.09),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      EmbxSettingsMetrics.rowRadius,
                    ),
                    borderSide: BorderSide(
                      color: AppColorScheme.accent,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: EmbxSettingsMetrics.groupGap),
          Expanded(
            child: message != null
                ? Padding(
                    padding: const EdgeInsets.all(EmbxSettingsMetrics.rowPadding),
                    child: Text(
                      message,
                      style: TextStyle(
                        fontSize: 17,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 29),
                    itemCount: results!.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: EmbxSettingsMetrics.rowGap),
                    itemBuilder: (context, i) => EmbxSettingsRow(
                      autofocus: i == 0,
                      title: Text(results[i].name),
                      chevron: true,
                      onTap: () => Navigator.of(context).pop(results[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
