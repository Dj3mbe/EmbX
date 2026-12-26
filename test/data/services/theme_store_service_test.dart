import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:embx/data/services/storage_path_service.dart';
import 'package:embx/data/services/theme_store_service.dart';
import 'package:embx_design/embx_design.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeStoragePathService extends StoragePathService {
  final Directory dir;
  _FakeStoragePathService(this.dir);

  @override
  Future<Directory> getThemeCacheDir() async => dir;
}

Map<String, dynamic> _json(String id) =>
    ThemeRegistry.resolveById(ThemeRegistry.embxId).toJson()
      ..['id'] = id
      ..['displayName'] = id;

ThemeSpec _spec(String id) => ThemeSpec.fromJson(_json(id));

Future<Map<String, dynamic>> _saved() async {
  final prefs = await SharedPreferences.getInstance();
  return Map<String, dynamic>.from(
    jsonDecode(prefs.getString('theme_store_saved_themes') ?? '{}') as Map,
  );
}

void main() {
  late Directory themeDir;
  late ThemeStoreService service;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    themeDir = Directory.systemTemp.createTempSync('theme_store_test');
    service = ThemeStoreService(_FakeStoragePathService(themeDir));
  });

  tearDown(() {
    for (final spec in ThemeRegistry.storeThemes) {
      ThemeRegistry.removeStoreTheme(spec.id);
    }
    themeDir.deleteSync(recursive: true);
  });

  test('a saved theme survives losing the theme folder', () async {
    await service.saveStoreTheme(_spec('store_a'));
    ThemeRegistry.removeStoreTheme('store_a');
    themeDir.deleteSync(recursive: true);
    themeDir.createSync();

    await service.loadAndRegister();

    expect(service.savedStoreThemeIds(), {'store_a'});
  });

  test('themes saved as files by older builds move into preferences', () async {
    final legacy = Directory('${themeDir.path}/_store')..createSync();
    File(
      '${legacy.path}/store_b.json',
    ).writeAsStringSync(jsonEncode(_spec('store_b').toJson()));

    await service.loadAndRegister();

    expect(service.savedStoreThemeIds(), {'store_b'});
    expect(legacy.existsSync(), isFalse);

    ThemeRegistry.removeStoreTheme('store_b');
    await service.loadAndRegister();
    expect(service.savedStoreThemeIds(), {'store_b'});
  });

  test('a deleted theme stays deleted after a restart', () async {
    await service.saveStoreTheme(_spec('store_c'));
    await service.deleteStoreTheme('store_c');

    await service.loadAndRegister();

    expect(service.savedStoreThemeIds(), isEmpty);
  });

  test("a saved theme keeps keys this client doesn't read", () async {
    final json = _json('store_raw')
      ..['schemaVersion'] = 2
      ..['someFutureField'] = {'nested': true};
    await service.saveStoreTheme(ThemeSpec.fromJson(json));

    expect((await _saved())['store_raw']['someFutureField'], {'nested': true});
  });

  test('a reserved id is refused before anything is written', () async {
    final reserved = ThemeSpec.fromJson(_json(ThemeRegistry.glassId));

    await expectLater(service.saveStoreTheme(reserved), throwsArgumentError);
    expect(await _saved(), isEmpty);
  });

  test('dead entries are dropped on load', () async {
    await service.saveStoreTheme(_spec('store_ok'));
    final prefs = await SharedPreferences.getInstance();
    final saved = await _saved();
    saved['broken'] = {'id': 'broken'};
    saved['glass'] = _json('glass');
    await prefs.setString('theme_store_saved_themes', jsonEncode(saved));
    ThemeRegistry.removeStoreTheme('store_ok');

    await service.loadAndRegister();

    expect(service.savedStoreThemeIds(), {'store_ok'});
    expect((await _saved()).keys, ['store_ok']);
  });
}
