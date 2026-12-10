import 'dart:io';

import 'package:bodega/data/repository/add_app_repository_impl.dart';
import 'package:bodega/data/repository/bottle_files_repository_impl.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_file.dart';
import 'package:bodega/domain/entities/path_problem.dart';
import 'package:flutter_test/flutter_test.dart';

import '_home.dart';

void main() {
  late Directory home;
  late BottleFilesRepositoryImpl repository;
  late String drive;

  setUp(() {
    home = Directory.systemTemp.createTempSync('bodega-files');
    addTearDown(() => home.deleteSync(recursive: true));
    repository = BottleFilesRepositoryImpl(TestHome(home.path));
    drive = '${home.path}/bottles/games/prefix/drive_c';
    Directory(drive).createSync(recursive: true);
  });

  File touch(String relative) =>
      File('$drive/$relative')..createSync(recursive: true);

  test('a folder comes with its kinds, paths and program keys', () async {
    touch('Program Files/Game/Game.exe');
    touch('Program Files/Game/readme.txt');
    Directory('$drive/Program Files/Game/Data').createSync();
    Link('$drive/Program Files/Game/Saves').createSync(home.path);

    final folder = (await repository.folder(
      'games',
      r'c:\program files\game',
    )).getOrElse((error) => fail('$error'));

    expect(folder.windowsPath, r'C:\Program Files\Game');
    expect(folder.entries, [
      BottleFile(
        name: 'Data',
        kind: BottleFileKind.folder,
        path: '$drive/Program Files/Game/Data',
        windowsPath: r'C:\Program Files\Game\Data',
      ),
      BottleFile(
        name: 'Saves',
        kind: BottleFileKind.link,
        path: '$drive/Program Files/Game/Saves',
        windowsPath: r'C:\Program Files\Game\Saves',
      ),
      BottleFile(
        name: 'Game.exe',
        kind: BottleFileKind.exe,
        path: '$drive/Program Files/Game/Game.exe',
        windowsPath: r'C:\Program Files\Game\Game.exe',
        key: 'program files/game/game.exe',
      ),
    ]);
  });

  test("a program's key is the one the add flow gives it (BF10)", () async {
    touch('Program Files/Game/Game.exe');
    final file = (await repository.folder(
      'games',
      r'C:\Program Files\Game',
    )).getOrElse((error) => fail('$error')).entries.single;

    final added = await AddAppRepositoryImpl(TestHome(home.path))
        .addApp('games', 'Game', file.path);
    final keys = await repository.appKeys('games');

    expect(added.getOrElse((error) => fail('$error')), file.key);
    expect(keys.getOrElse((error) => fail('$error')), {file.key});
  });

  test('a search says how many it gives and whether there were more', () async {
    for (var i = 0; i <= 200; i++) {
      touch('Many/p$i.exe');
    }

    final search = (await repository.find(
      'games',
      'p',
      r'C:\',
    )).getOrElse((error) => fail('$error'));

    expect(search.files, hasLength(200));
    expect(search.capped, isTrue);
    expect(search.limit, 200);
    expect(search.files.first.key, startsWith('many/p'));
  });

  test('a folder that is not there, or behind a link, is a code', () async {
    Link('$drive/Documents').createSync(home.path);

    final gone = await repository.folder('games', r'C:\Gone');
    final linked = await repository.folder('games', r'C:\Documents\Sub');

    expect(
      gone.getLeft().toNullable(),
      isA<BadPathError>().having(
        (error) => error.problem,
        'problem',
        const PathProblem.missing(r'C:\Gone'),
      ),
    );
    expect(
      linked.getLeft().toNullable(),
      isA<UnexpectedLinkError>().having(
        (error) => error.path,
        'path',
        r'C:\Documents',
      ),
    );
  });
}
