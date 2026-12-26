import 'package:server_core/server_core.dart';

import '../models/aggregated_item.dart';
import '../utils/blocked_ratings.dart';

class SearchRepository {
  final MediaServerClient _client;

  // ProviderIds lets a title several servers hold fold into one result when
  // libraries are merged.
  static const _searchFields =
      'Type,UserData,ProductionYear,SeriesName,ParentIndexNumber,IndexNumber,'
      'AlbumArtist,Album,ImageTags,BackdropImageTags,ParentBackdropItemId,'
      'ParentBackdropImageTags,SeriesId,SeriesPrimaryImageTag,OfficialRating,'
      'ProviderIds';

  SearchRepository(this._client);

  Future<List<String>> suggest(
    String query, {
    String? parentId,
    int limit = 5,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    if (trimmed.toLowerCase().startsWith('studio:')) return const [];
    final normalizedQuery = trimmed.toLowerCase();

    final filter = activeParentalFilter;
    final response = await _client.itemsApi.getItems(
      searchTerm: trimmed,
      parentId: parentId,
      includeItemTypes: const ['Movie', 'Series', 'Person'],
      // Dropping blocked titles costs suggestion slots, so ask for more of
      // them when anything is blocked.
      limit: filter.isActive ? limit * 4 : limit,
      recursive: true,
      fields: 'Type,OfficialRating',
      enableTotalRecordCount: false,
    );

    final items = response['Items'] as List? ?? const [];
    final seen = <String>{};
    final suggestions = <String>[];
    for (final item in items) {
      final data = item as Map<String, dynamic>;
      if (filter.isBlockedRaw(data)) continue;
      final name = (data['Name'] as String?)?.trim();
      if (name == null || name.isEmpty) continue;
      final key = name.toLowerCase();
      if (key == normalizedQuery) continue;
      if (seen.add(key)) {
        suggestions.add(name);
      }
      if (suggestions.length >= limit) break;
    }

    return suggestions;
  }

  /// People are not returned by the global `/Items` recursive query, so they
  /// need the dedicated `/Persons` endpoint. Results are tagged `Person` so the
  /// UI renders them as circular avatars and groups them correctly.
  Future<List<AggregatedItem>> searchPeople(
    String query, {
    int limit = 24,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || trimmed.toLowerCase().startsWith('studio:')) {
      return const [];
    }

    final response = await _client.itemsApi.getPersons(
      searchTerm: trimmed,
      limit: limit,
      fields: 'PrimaryImageAspectRatio',
      enableImageTypes: 'Primary',
    );

    final items = response['Items'] as List? ?? const [];
    return items.map((item) {
      final data = Map<String, dynamic>.from(item as Map);
      data['Type'] ??= 'Person';
      return AggregatedItem(
        id: data['Id']?.toString() ?? '',
        serverId: data['ServerId']?.toString() ?? '',
        rawData: data,
      );
    }).toList();
  }

  Future<List<AggregatedItem>> search(
    String query, {
    List<String>? includeItemTypes,
    String? parentId,
    int? limit,
  }) async => withoutBlockedItems(
    await _search(
      query,
      includeItemTypes: includeItemTypes,
      parentId: parentId,
      limit: limit,
    ),
  );

  // Types EmbX has no screen for, kept out so they don't fill the page.
  static const _hiddenTypes = [
    'Audio',
    'MusicAlbum',
    'MusicArtist',
    'Book',
    'AudioBook',
    'Game',
    'GameSystem',
    'Program',
    'Recording',
    'TvChannel',
  ];

  /// The types that show first.
  static const titleTypes = ['Movie', 'Series'];

  /// Movies and series alone, which the server answers without going through
  /// every episode.
  Future<List<AggregatedItem>> searchTitles(
    String query, {
    required int limit,
  }) => search(query, includeItemTypes: titleTypes, limit: limit);

  /// One search across every library, without [except] and the types EmbX
  /// can't open.
  Future<List<AggregatedItem>> searchGroups(
    String query,
    List<List<String>> groups, {
    required int perGroup,
    required int limit,
    List<String> except = const [],
  }) async {
    return withoutBlockedItems(
      await _search(
        query,
        excludeItemTypes: [..._hiddenTypes, ...except],
        limit: limit,
      ),
    );
  }

  Future<List<AggregatedItem>> _search(
    String query, {
    List<String>? includeItemTypes,
    List<String>? excludeItemTypes,
    String? parentId,
    int? limit,
  }) async {
    final isStudioQuery = query.toLowerCase().startsWith('studio:');
    final searchTerm = isStudioQuery ? null : query;
    final studios = isStudioQuery ? [query.substring('studio:'.length)] : null;

    final response = await _client.itemsApi.getItems(
      searchTerm: searchTerm,
      parentId: parentId,
      includeItemTypes: includeItemTypes,
      excludeItemTypes: excludeItemTypes,
      limit: limit ?? 24,
      recursive: true,
      fields: _searchFields,
      studios: studios,
      enableTotalRecordCount: false,
    );

    final items = response['Items'] as List? ?? [];
    return items.map((item) {
      final data = item as Map<String, dynamic>;
      return AggregatedItem(
        id: data['Id']?.toString() ?? '',
        serverId: data['ServerId']?.toString() ?? '',
        rawData: data,
      );
    }).toList();
  }
}
