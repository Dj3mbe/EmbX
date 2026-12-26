import 'dart:convert';

import 'user_preferences.dart';

/// The rows a library's Recommended page can show, in their default order.
enum LibraryPageRow { resume, nextUp, recentlyAdded, recentlyReleased, topRated }

enum LibraryPageView { recommended, browse }

/// How one library's page is set up in Home Sections.
class LibraryPageLayout {
  const LibraryPageLayout({
    this.rows = LibraryPageRow.values,
    this.hidden = const {},
    this.opensOn = LibraryPageView.recommended,
  });

  /// Every row, whether or not it's shown, so one a library has no use for
  /// keeps its place when the layout is copied to one that has.
  final List<LibraryPageRow> rows;
  final Set<LibraryPageRow> hidden;
  final LibraryPageView opensOn;

  /// Whether the library [name] of [collectionType] has a Recommended page.
  /// The others open on their grid, sports among them: the server calls those
  /// movies or shows, which have nothing to recommend.
  static bool offeredFor(String? collectionType, String name) =>
      const {'movies', 'tvshows'}.contains(collectionType?.toLowerCase()) &&
      !name.toLowerCase().contains('sport');

  /// The rows a library of [collectionType] can show, hidden ones included.
  List<LibraryPageRow> rowsFor(String collectionType) => [
    for (final row in rows)
      if (row != LibraryPageRow.nextUp ||
          collectionType.toLowerCase() == 'tvshows')
        row,
  ];

  List<LibraryPageRow> shownFor(String collectionType) => [
    for (final row in rowsFor(collectionType))
      if (!hidden.contains(row)) row,
  ];

  LibraryPageLayout copyWith({
    List<LibraryPageRow>? rows,
    Set<LibraryPageRow>? hidden,
    LibraryPageView? opensOn,
  }) => LibraryPageLayout(
    rows: rows ?? this.rows,
    hidden: hidden ?? this.hidden,
    opensOn: opensOn ?? this.opensOn,
  );

  factory LibraryPageLayout.fromJson(Map<String, dynamic> json) {
    final byName = LibraryPageRow.values.asNameMap();
    List<LibraryPageRow> read(String key) => [
      for (final name in json[key] as List? ?? const []) ?byName[name],
    ];
    final saved = read('rows').toSet();
    return LibraryPageLayout(
      rows: [
        ...saved,
        ...LibraryPageRow.values.where((row) => !saved.contains(row)),
      ],
      hidden: read('hidden').toSet(),
      opensOn:
          LibraryPageView.values.asNameMap()[json['opensOn']] ??
          LibraryPageView.recommended,
    );
  }

  Map<String, dynamic> toJson() => {
    'rows': [for (final row in rows) row.name],
    'hidden': [for (final row in hidden) row.name],
    'opensOn': opensOn.name,
  };
}

/// Every library's page layout, by library id.
extension LibraryPageLayouts on UserPreferences {
  /// The layout "Use for all libraries" set, for those without their own.
  static const _all = '*';

  Map<String, dynamic> get _saved {
    try {
      return jsonDecode(get(UserPreferences.libraryPages))
          as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  LibraryPageLayout libraryPage(String libraryId) {
    final saved = _saved;
    final json = saved[libraryId] ?? saved[_all];
    return json is Map<String, dynamic>
        ? LibraryPageLayout.fromJson(json)
        : const LibraryPageLayout();
  }

  Future<void> setLibraryPage(String libraryId, LibraryPageLayout layout) =>
      set(
        UserPreferences.libraryPages,
        jsonEncode({..._saved, libraryId: layout.toJson()}),
      );

  Future<void> setEveryLibraryPage(LibraryPageLayout layout) => set(
    UserPreferences.libraryPages,
    jsonEncode({_all: layout.toJson()}),
  );
}
