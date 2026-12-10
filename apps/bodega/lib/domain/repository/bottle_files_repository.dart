import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_file.dart';
import 'package:fpdart/fpdart.dart';

/// A bottle's C: drive, to find what was installed in it (BF1–BF4).
abstract class BottleFilesRepository {
  /// The folder [windowsPath] of [bottle]'s C: drive (BF2).
  Future<Either<AppError, BottleFolder>> folder(
    String bottle,
    String windowsPath,
  );

  /// The programs under the folder [windowsPath] whose name holds [text]
  /// (BF4).
  Future<Either<AppError, BottleFileSearch>> find(
    String bottle,
    String text,
    String windowsPath,
  );

  /// The keys of [bottle]'s apps, registered or found through a shortcut
  /// (BF10).
  Future<Either<AppError, Set<String>>> appKeys(String bottle);
}
