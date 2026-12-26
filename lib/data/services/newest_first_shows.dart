import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';

import '../../preference/user_preferences.dart';
import '../../util/lab_timer.dart';
import '../repositories/multi_server_repository.dart';
import '../repositories/user_views_repository.dart';

/// Shows whose seasons and episodes list newest first. Offered in the Sports
/// Replay library only, and remembered per show.
abstract final class NewestFirstShows {
  static const _library = 'sportsreplay';
  static const _readAgainAfter = Duration(hours: 1);
  static const _pageSize = 500;
  static const _lab = 'Newest First';

  /// The shows each library held when last read, so opening a show rarely
  /// costs a request.
  static final _shows = <String, (DateTime, Set<String>)>{};

  static Set<String> _saved(UserPreferences prefs) => {
    for (final id in prefs.get(UserPreferences.newestFirstShows).split(','))
      if (id.isNotEmpty) id,
  };

  static bool isOn(UserPreferences prefs, String? seriesId) =>
      seriesId != null && _saved(prefs).contains(seriesId);

  static Future<void> toggle(UserPreferences prefs, String seriesId) {
    final saved = _saved(prefs);
    if (!saved.remove(seriesId)) saved.add(seriesId);
    return prefs.set(UserPreferences.newestFirstShows, saved.join(','));
  }

  /// The ids of the Sports Replay library, from the same list the navigation
  /// reads: the multi-server one is only filled while that is switched on.
  static Future<List<String>> _libraryIds() async {
    if (GetIt.instance<UserPreferences>().get(
      UserPreferences.enableMultiServerLibraries,
    )) {
      return GetIt.instance<MultiServerRepository>().listedLibrariesNamed(
        _library,
      );
    }
    final views = await GetIt.instance<UserViewsRepository>().getUserViews();
    return [
      for (final view in views)
        if (libraryNameContains(view.name, _library)) view.id,
    ];
  }

  static Future<bool> offeredFor(
    MediaServerClient client,
    String seriesId,
  ) async {
    if (!GetIt.instance.isRegistered<UserViewsRepository>()) return false;
    var libraries = const <String>[];
    var read = 0;
    var listed = false;
    try {
      libraries = await _libraryIds();
      for (final id in libraries) {
        final shows = await _showsIn(client, id);
        read += shows.length;
        listed = shows.contains(seriesId);
        if (listed) break;
      }
    } catch (error) {
      LabTimer.note('$_lab: read failed, ${error.runtimeType}', replacing: _lab);
      rethrow;
    }
    LabTimer.note(
      '$_lab: ${libraries.length} libraries, $read shows, '
      'this one ${listed ? 'listed' : 'not listed'}',
      replacing: _lab,
    );
    return listed;
  }

  static Future<Set<String>> _showsIn(
    MediaServerClient client,
    String libraryId,
  ) async {
    final now = DateTime.now();
    if (_shows[libraryId] case (final read, final shows)
        when now.difference(read) < _readAgainAfter) {
      return shows;
    }
    final shows = <String>{};
    for (var start = 0; ; start += _pageSize) {
      final data = await client.itemsApi.getItems(
        parentId: libraryId,
        includeItemTypes: const ['Series'],
        recursive: true,
        startIndex: start,
        limit: _pageSize,
        fields: '',
        enableTotalRecordCount: false,
        enableUserData: false,
      );
      final page = (data['Items'] as List?) ?? const [];
      shows.addAll([
        for (final item in page)
          if (item is Map) '${item['Id']}',
      ]);
      if (page.length < _pageSize) break;
    }
    _shows[libraryId] = (now, shows);
    return shows;
  }
}
