import 'dart:isolate';

import 'package:bodega/data/service/engine_home.dart';
import 'package:bodega/data/service/repository_call.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_file.dart';
import 'package:bodega/domain/repository/bottle_files_repository.dart';
import 'package:engine/engine.dart' as engine;
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: BottleFilesRepository)
class BottleFilesRepositoryImpl implements BottleFilesRepository {
  final EngineHome _home;

  BottleFilesRepositoryImpl(this._home);

  @override
  Future<Either<AppError, BottleFolder>> folder(
    String bottle,
    String windowsPath,
  ) {
    final home = _home.path;
    // A folder can hold thousands of entries: off the UI's isolate.
    return repositoryCall(
      () => Isolate.run(() {
        final folder = engine.bottleFolder(home, bottle, windowsPath);
        return BottleFolder(
          windowsPath: folder.windowsPath,
          entries: [for (final entry in folder.entries) _fileOf(entry)],
        );
      }),
    );
  }

  @override
  Future<Either<AppError, BottleFileSearch>> find(
    String bottle,
    String text,
    String windowsPath,
  ) {
    final home = _home.path;
    // A search walks the whole folder, a game's thousands of files included.
    return repositoryCall(
      () => Isolate.run(() {
        final search = engine.findBottleExes(
          home,
          bottle,
          text,
          windowsPath: windowsPath,
        );
        return BottleFileSearch(
          files: [for (final file in search.files) _fileOf(file)],
          capped: search.capped,
          limit: engine.bottleFilesLimit,
        );
      }),
    );
  }

  @override
  Future<Either<AppError, Set<String>>> appKeys(String bottle) {
    final home = _home.path;
    return repositoryCall(
      () => Isolate.run(
        () => {for (final app in engine.bottleApps(home, bottle)) app.key},
      ),
    );
  }
}

/// [file] for the app. A program's key is the one the add flow gives it, by
/// its path under C: (BF10).
BottleFile _fileOf(engine.BottleFile file) => BottleFile(
  name: file.name,
  kind: switch (file.kind) {
    engine.BottleFileKind.folder => BottleFileKind.folder,
    engine.BottleFileKind.exe => BottleFileKind.exe,
    engine.BottleFileKind.link => BottleFileKind.link,
  },
  path: file.path,
  windowsPath: file.windowsPath,
  key: file.kind == engine.BottleFileKind.exe
      ? engine.appKey(file.windowsPath)
      : '',
);
