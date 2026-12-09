import 'dart:io';

import 'package:bodega/data/service/engine_home.dart';
import 'package:bodega/data/service/repository_call.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/repository/storage_repository.dart';
import 'package:engine/engine.dart' as engine;
import 'package:flutter/foundation.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: StorageRepository)
class StorageRepositoryImpl implements StorageRepository {
  final EngineHome _home;

  StorageRepositoryImpl(this._home);

  @visibleForTesting
  Map<String, String> env = Platform.environment;

  @override
  Future<
    Either<
      AppError,
      ({String folder, int downloads, String? next, bool custom})
    >
  >
  load() => repositoryCall(() {
    final folder = _home.path;
    final chosen = engine.chosenHome(env);
    final target = chosen ?? engine.hostPlatform.defaultHome(env);
    final same =
        env['BODEGA_HOME'] != null ||
        (Directory(target).existsSync() &&
            Directory(target).resolveSymbolicLinksSync() == folder);
    return (
      folder: folder,
      downloads: engine.downloadsSize(folder),
      next: same ? null : target,
      custom: chosen != null,
    );
  });

  @override
  Future<Either<AppError, Unit>> chooseFolder(String? folder) =>
      repositoryCall(() {
        engine.chooseHome(env, folder);
        return unit;
      });

  @override
  Future<Either<AppError, Unit>> clearDownloads() => repositoryCall(() {
    engine.clearDownloads(_home.path);
    return unit;
  });
}
