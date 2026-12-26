import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import '../models/aggregated_item.dart';

/// Keeps the first screen of each library's grid on the device, so the grid
/// shows at once after a restart while the server answers.
///
/// One small file per library and order, the least recently opened going
/// first. Best effort: it never throws.
abstract final class FirstScreenStore {
  static const _kept = 24;

  static Future<Directory> _folder() async {
    final dir = await getApplicationSupportDirectory();
    return Directory('${dir.path}/first_screens');
  }

  static File _fileIn(Directory folder, String key) =>
      File('${folder.path}/${sha1.convert(utf8.encode(key))}.json');

  static Future<List<AggregatedItem>> read(String key) async {
    try {
      final raw = await _fileIn(await _folder(), key).readAsString();
      // Off the UI isolate, as Home's saved rows are.
      final saved = await Isolate.run(() => jsonDecode(raw)) as List;
      return [
        for (final item in saved)
          AggregatedItem(
            id: item['id'] as String,
            serverId: item['serverId'] as String,
            rawData: (item['rawData'] as Map).cast<String, dynamic>(),
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> write(String key, List<AggregatedItem> items) async {
    try {
      final plain = [
        for (final item in items)
          {'id': item.id, 'serverId': item.serverId, 'rawData': item.rawData},
      ];
      final raw = await Isolate.run(() => jsonEncode(plain));
      final folder = await (await _folder()).create(recursive: true);
      final file = _fileIn(folder, key);
      if (!await file.exists()) await _makeRoom(folder);
      await file.writeAsString(raw);
    } catch (_) {}
  }

  static Future<void> _makeRoom(Directory folder) async {
    final files = [
      await for (final entry in folder.list())
        if (entry is File) (file: entry, opened: await entry.lastModified()),
    ]..sort((a, b) => a.opened.compareTo(b.opened));
    while (files.length >= _kept) {
      await files.removeAt(0).file.delete();
    }
  }
}
