import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:embx/data/database/offline_database_location.dart';

void main() {
  late Directory base;

  setUp(() => base = Directory.systemTemp.createTempSync('app_folder_test'));
  tearDown(() => base.deleteSync(recursive: true));

  test('a new install gets an EmbX folder', () async {
    final dir = await appFolderUnder(base.path);
    expect(dir.path, '${base.path}/EmbX');
    expect(dir.existsSync(), isFalse, reason: 'the caller creates it');
  });

  test('an install from before the rename keeps its Moonfin folder', () async {
    final old = Directory('${base.path}/Moonfin/images')..createSync(recursive: true);
    File('${old.path}/poster.jpg').writeAsStringSync('x');

    final dir = await appFolderUnder(base.path);

    expect(dir.path, '${base.path}/Moonfin');
    expect(File('${dir.path}/images/poster.jpg').existsSync(), isTrue);
    expect(Directory('${base.path}/EmbX').existsSync(), isFalse);
  });

  test('a card that is gone gives a path and no error', () async {
    final missing = '${base.path}/no-card';
    expect((await appFolderUnder(missing)).path, '$missing/EmbX');
  });
}
