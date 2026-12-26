import 'dart:io';

import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/services/first_screen_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.path);

  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory folder;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('embx_first_screens');
    PathProviderPlatform.instance = _FakePathProvider(folder.path);
  });
  tearDown(() => folder.deleteSync(recursive: true));

  List<AggregatedItem> titles(String id) => [
    AggregatedItem(id: id, serverId: 's', rawData: {'Id': id, 'Name': 'A film'}),
  ];

  test('each library keeps its own', () async {
    await FirstScreenStore.write('films', titles('film'));
    await FirstScreenStore.write('shows', titles('show'));

    final films = await FirstScreenStore.read('films');
    expect(films.single.id, 'film');
    expect(films.single.name, 'A film');
    expect((await FirstScreenStore.read('shows')).single.id, 'show');
    expect(await FirstScreenStore.read('music'), isEmpty);
  });

  test('the one opened longest ago makes room', () async {
    final files = Directory('${folder.path}/first_screens');
    for (var i = 0; i < 24; i++) {
      await FirstScreenStore.write('library $i', titles('$i'));
    }
    final now = DateTime.now();
    for (final file in files.listSync().cast<File>()) {
      final old = file.readAsStringSync().contains('"id":"7"');
      file.setLastModifiedSync(now.subtract(Duration(hours: old ? 2 : 1)));
    }
    await FirstScreenStore.write('one more', titles('new'));

    expect(files.listSync(), hasLength(24));
    expect(await FirstScreenStore.read('library 7'), isEmpty);
    expect(await FirstScreenStore.read('library 8'), isNotEmpty);
    expect(await FirstScreenStore.read('one more'), isNotEmpty);
  });
}
