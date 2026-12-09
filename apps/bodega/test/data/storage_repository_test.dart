import 'dart:io';

import 'package:bodega/data/repository/storage_repository_impl.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:engine/engine.dart' show bodegaHome;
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

  test('choosing a folder, and going back', () async {
    final dir = Directory.systemTemp.createTempSync('bodega');
    addTearDown(() => dir.deleteSync(recursive: true));
    final env = {'HOME': '${dir.path}/user'};
    // The folder this session runs on: the host's default.
    final home = TestHome(bodegaHome(env));
    final other = Directory('${dir.path}/disk')..createSync();
    final repository = StorageRepositoryImpl(home)..env = env;

    expect((await repository.chooseFolder(other.path)).isRight(), isTrue);
    final chosen = (await repository.load()).toNullable()!;
    expect(chosen.folder, home.path);
    expect(chosen.next, other.resolveSymbolicLinksSync());
    expect(chosen.custom, isTrue);

    expect((await repository.chooseFolder(null)).isRight(), isTrue);
    final back = (await repository.load()).toNullable()!;
    expect(back.next, isNull);
    expect(back.custom, isFalse);

    File('${other.path}/photo').createSync();
    Directory('${other.path}/bottles').deleteSync();
    expect(
      (await repository.chooseFolder(other.path)).getLeft().toNullable(),
      isA<BadDataFolderError>(),
    );
  });
}
