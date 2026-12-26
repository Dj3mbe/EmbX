import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/aggregated_item.dart';

/// Keeps the first screen of the Collections page on the device, so the page
/// shows at once after a restart while the server answers.
///
/// Holds one list, the last written. Best effort: it never throws.
abstract final class FirstScreenStore {
  static Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/collections_first_screen.json');
  }

  static Future<List<AggregatedItem>> read(String key) async {
    try {
      final saved = jsonDecode(await (await _file()).readAsString()) as Map;
      if (saved['key'] != key) return const [];
      return [
        for (final item in saved['items'] as List)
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
      await (await _file()).writeAsString(
        jsonEncode({
          'key': key,
          'items': [
            for (final item in items)
              {
                'id': item.id,
                'serverId': item.serverId,
                'rawData': item.rawData,
              },
          ],
        }),
      );
    } catch (_) {}
  }
}
