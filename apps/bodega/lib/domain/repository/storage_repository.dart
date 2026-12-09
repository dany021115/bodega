import 'package:bodega/domain/entities/app_error.dart';
import 'package:fpdart/fpdart.dart';

abstract class StorageRepository {
  /// The data folder in use, and the bytes its download cache takes (M15).
  /// [next] is the one Bodega will use once reopened, when that differs, and
  /// [custom] says that a choice other than the default is saved (M16).
  Future<
    Either<
      AppError,
      ({String folder, int downloads, String? next, bool custom})
    >
  >
  load();

  /// Saves [folder] as the data folder, or the default one for null (M16).
  Future<Either<AppError, Unit>> chooseFolder(String? folder);

  Future<Either<AppError, Unit>> clearDownloads();
}
