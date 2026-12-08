import 'dart:io';

import 'package:bodega/data/repository/storage_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

import '_home.dart';

void main() {
  test('the size of the cache, and emptying it', () async {
    final dir = Directory.systemTemp.createTempSync('bodega');
    addTearDown(() => dir.deleteSync(recursive: true));
    final home = TestHome(dir.path);
    File('${home.path}/downloads/steam-setup.exe')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(1000, 1));
    final repository = StorageRepositoryImpl(home);

    final before = (await repository.load()).toNullable()!;
    expect(before.folder, home.path);
    expect(before.downloads, 1000);

    expect((await repository.clearDownloads()).isRight(), isTrue);
    expect((await repository.load()).toNullable()!.downloads, 0);
  });
}
