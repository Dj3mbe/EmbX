import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:moonfin_design/moonfin_design.dart';
import 'package:server_core/server_core.dart';

import 'settings_app_bar.dart';

/// Picks one of the server's collections, by search or from the first ones in
/// name order. Pops with the collection's id and name.
class CollectionPickerScreen extends StatefulWidget {
  const CollectionPickerScreen({super.key});

  @override
  State<CollectionPickerScreen> createState() => _CollectionPickerScreenState();
}

class _CollectionPickerScreenState extends State<CollectionPickerScreen> {
  /// A server can hold thousands; past this, search narrows it.
  static const _limit = 250;

  final _client = GetIt.instance<MediaServerClient>();
  final _search = TextEditingController();
  Timer? _debounce;
  List<({String id, String name})>? _results;
  bool _failed = false;
  int _query = 0;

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

  Future<void> _load(String text) async {
    final query = ++_query;
    final term = text.trim();
    try {
      final response = await _client.itemsApi.getItems(
        includeItemTypes: const ['BoxSet'],
        recursive: true,
        sortBy: 'SortName',
        searchTerm: term.isEmpty ? null : term,
        limit: _limit,
        enableTotalRecordCount: false,
      );
      if (!mounted || query != _query) return;
      setState(() {
        _failed = false;
        _results = [
          for (final item in response['Items'] as List? ?? const [])
            if (item is Map && item['Id'] != null && item['Name'] != null)
              (id: item['Id'].toString(), name: item['Name'].toString()),
        ];
      });
    } catch (_) {
      if (mounted && query == _query) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return Scaffold(
      appBar: buildSettingsAppBar(context, const Text('Add a collection')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
            child: TextField(
              controller: _search,
              onChanged: _onChanged,
              onSubmitted: _load,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search collections',
              ),
            ),
          ),
          Expanded(
            child: results == null
                ? Center(
                    child: _failed
                        ? const Text("Couldn't load collections. Try again.")
                        : const CircularProgressIndicator(),
                  )
                : results.isEmpty
                ? const Center(child: Text('No collections match.'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                    itemCount: results.length,
                    itemBuilder: (context, i) => ListTile(
                      autofocus: i == 0,
                      focusColor: AppColorScheme.selectedFill,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      leading: const Icon(Icons.collections_bookmark_outlined),
                      title: Text(results[i].name),
                      onTap: () => Navigator.of(context).pop(results[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
