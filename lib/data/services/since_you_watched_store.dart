import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../util/platform_detection.dart';
import '../models/aggregated_item.dart';

/// The finished "Since you watched" rows, kept on the device for a few hours,
/// so a cold start doesn't redo their dozen library searches.
///
/// Only rows built for the same signature (account, row settings, libraries
/// shown) come back; a new signature replaces the old rows.
class SinceYouWatchedStore {
  SinceYouWatchedStore._();

  static final instance = SinceYouWatchedStore._();

  static const keptFor = Duration(hours: 4);
  static const _fileName = 'since_you_watched_rows.json';

  /// The most titles a row's list holds: its cards and the rest behind its
  /// Explore all.
  static const itemsKept = 45;

  String? _signature;
  final _rows = <int, ({String title, List<AggregatedItem> items, int at})>{};
  Future<void>? _loading;
  Future<void> _lastWrite = Future.value();

  Future<({String title, List<AggregatedItem> items})?> read(
    String signature,
    int rowIndex,
  ) async {
    await _open(signature);
    final row = _rows[rowIndex];
    if (row == null) return null;
    final age = DateTime.now().millisecondsSinceEpoch - row.at;
    if (age < 0 || age > keptFor.inMilliseconds) return null;
    return (title: row.title, items: row.items);
  }

  void write(
    String signature,
    int rowIndex,
    String title,
    List<AggregatedItem> items,
  ) {
    if (signature != _signature) {
      _signature = signature;
      _rows.clear();
    }
    _rows[rowIndex] = (
      title: title,
      items: items.take(itemsKept).toList(growable: false),
      at: DateTime.now().millisecondsSinceEpoch,
    );
    final envelope = {
      'signature': signature,
      'rows': {
        for (final MapEntry(:key, :value) in _rows.entries)
          '$key': {
            'title': value.title,
            'at': value.at,
            'items': [
              for (final item in value.items)
                {'id': item.id, 'serverId': item.serverId, 'rawData': item.rawData},
            ],
          },
      },
    };
    _lastWrite = _lastWrite.then((_) async {
      try {
        await (await _file()).writeAsString(jsonEncode(envelope), flush: true);
      } catch (_) {}
    });
  }

  Future<void> _open(String signature) {
    if (_signature == signature) return _loading ?? Future.value();
    _signature = signature;
    _rows.clear();
    return _loading = _read(signature);
  }

  Future<void> _read(String signature) async {
    try {
      final file = await _file();
      if (!file.existsSync()) return;
      final stored = jsonDecode(await file.readAsString());
      if (stored is! Map || stored['signature'] != signature) return;
      final rows = stored['rows'];
      if (rows is! Map || _signature != signature) return;
      rows.forEach((key, value) {
        final index = int.tryParse(key.toString());
        if (index == null || value is! Map || value['at'] is! int) return;
        final items = [
          for (final raw in value['items'] as List? ?? const [])
            if (raw is Map && raw['rawData'] is Map)
              AggregatedItem(
                id: raw['id'].toString(),
                serverId: raw['serverId'].toString(),
                rawData: Map<String, dynamic>.from(raw['rawData'] as Map),
              ),
        ];
        if (items.isEmpty) return;
        _rows[index] = (
          title: value['title']?.toString() ?? '',
          items: items,
          at: value['at'] as int,
        );
      });
    } catch (_) {}
  }

  Future<File> _file() async {
    final dir = PlatformDetection.isAppleTV
        ? await getApplicationCacheDirectory()
        : await getApplicationSupportDirectory();
    return File('${dir.path}/$_fileName');
  }
}
