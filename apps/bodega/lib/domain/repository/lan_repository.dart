import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/lan_room.dart';
import 'package:fpdart/fpdart.dart';

/// Rooms, to play LAN games with friends on other networks (LN1, LN4).
abstract class LanRepository {
  Future<Either<AppError, LanStatus>> status();

  /// False when the password prompt was cancelled or the copy failed.
  Future<Either<AppError, bool>> install();
  Future<Either<AppError, bool>> uninstall();

  /// Opens a room, or joins the one of [code], as [name], which is
  /// remembered. The stream ends with the room.
  Future<Either<AppError, Stream<LanRoomInfo>>> open(String name);
  Future<Either<AppError, Stream<LanRoomInfo>>> join(String code, String name);

  /// Leaves the room this computer is in, if any.
  Future<void> leave();
}
