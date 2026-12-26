import 'dart:convert';
import 'dart:io';

import 'package:embx_design/embx_design.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'storage_path_service.dart';

/// Keeps saved themes apart from the server themes that plugin sync rewrites.
class ThemeStoreService {
  ThemeStoreService(this._storagePaths);

  final StoragePathService _storagePaths;

  // Saved themes live in preferences because tvOS clears the offline root on
  // updates, and the root moves when the download location changes.
  static const _prefsKey = 'theme_store_saved_themes';

  Map<String, dynamic> _readSaved(SharedPreferences prefs) {
    try {
      final decoded = jsonDecode(prefs.getString(_prefsKey) ?? '{}');
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return {};
  }

  /// Moves themes that older builds saved as files into [saved] and deletes
  /// the files once that's written.
  Future<void> _migrateLegacyFiles(
    SharedPreferences prefs,
    Map<String, dynamic> saved,
  ) async {
    try {
      final root = await _storagePaths.getThemeCacheDir();
      final dir = Directory('${root.path}/_store');
      if (!await dir.exists()) return;
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.json'));
      for (final file in files) {
        try {
          final decoded = jsonDecode(await file.readAsString());
          if (decoded is! Map) continue;
          final json = Map<String, dynamic>.from(decoded);
          saved.putIfAbsent(ThemeSpec.fromJson(json).id, () => json);
        } catch (_) {}
      }
      if (await prefs.setString(_prefsKey, jsonEncode(saved))) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }

  /// Loads saved store themes and registers them. Call once at startup,
  /// before the active theme is resolved.
  Future<void> loadAndRegister() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = _readSaved(prefs);
      await _migrateLegacyFiles(prefs, saved);
      final dead = <String>[];
      for (final MapEntry(:key, :value) in saved.entries) {
        try {
          ThemeRegistry.registerStoreTheme(
            ThemeSpec.fromJson(Map<String, dynamic>.from(value as Map)),
          );
        } catch (_) {
          dead.add(key);
        }
      }
      if (dead.isNotEmpty) {
        saved.removeWhere((key, _) => dead.contains(key));
        await prefs.setString(_prefsKey, jsonEncode(saved));
      }
    } catch (_) {}
  }

  /// Registers first, so a reserved id throws before anything is written.
  Future<void> saveStoreTheme(ThemeSpec spec) async {
    ThemeRegistry.registerStoreTheme(spec);
    final prefs = await SharedPreferences.getInstance();
    final saved = _readSaved(prefs)..[spec.id] = spec.toStoredJson();
    await prefs.setString(_prefsKey, jsonEncode(saved));
  }

  Future<void> deleteStoreTheme(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = _readSaved(prefs)..remove(id);
    await prefs.setString(_prefsKey, jsonEncode(saved));
    ThemeRegistry.removeStoreTheme(id);
  }

  Set<String> savedStoreThemeIds() =>
      ThemeRegistry.storeThemes.map((s) => s.id).toSet();
}
