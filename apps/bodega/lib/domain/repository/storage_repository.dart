import 'package:bodega/domain/entities/app_error.dart';
import 'package:fpdart/fpdart.dart';

abstract class StorageRepository {
  /// The data folder, and the bytes its download cache takes (M15).
  Future<Either<AppError, ({String folder, int downloads})>> load();

  Future<Either<AppError, Unit>> clearDownloads();
}
