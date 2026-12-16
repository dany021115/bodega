import 'package:bodega/domain/entities/app_changes.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:bodega/domain/entities/bottle_step.dart';
import 'package:bodega/domain/entities/native_move_step.dart';
import 'package:bodega/domain/entities/native_option.dart';
import 'package:bodega/domain/entities/retina_mode.dart';
import 'package:bodega/domain/entities/runtime_kind.dart';
import 'package:bodega/domain/entities/user_name_problem.dart';
import 'package:fpdart/fpdart.dart';

abstract class BottleRepository {
  Future<Either<AppError, List<Bottle>>> list();

  Future<Either<AppError, BottleDetail>> detail(String name);

  /// The bottle's backend or, with [exe], that program's exception. `auto` on
  /// a program removes its exception.
  Future<Either<AppError, Unit>> setBackend(
    String name,
    String backend, {
    String? exe,
  });

  /// Closes what is open in the bottle.
  Future<Either<AppError, Unit>> setSync(String name, String sync);

  /// Closes what is open in the bottle.
  Future<Either<AppError, Unit>> setHighRes(String name, bool value);

  /// A Native engine bottle's retina mode (PA1): its next launch puts it in
  /// place, so nothing closes.
  Future<Either<AppError, Unit>> setRetina(String name, RetinaMode mode);

  /// U4: the Windows user of [name]'s games; null for the host's. Stops the
  /// bottle and takes its profile folder along.
  Future<Either<AppError, Unit>> setUser(String name, String? user);

  /// U3: why [user] cannot be a Windows user name, or null if it can.
  UserNameProblem? userProblem(String user);

  Future<Either<AppError, Unit>> setWindowsVersion(String name, String version);

  Future<Either<AppError, Unit>> setOptions(
    String name, {
    bool? dlss,
    bool? lanPlay,
    bool? metal4,
    bool? avx,
    bool? dxvkAsync,
    String? gpu,
    bool? gamemode,

    /// The bottle's own variables, all of them; empty removes them (EA1).
    Map<String, String>? env,
  });

  Future<Either<AppError, Unit>> delete(String name);

  /// An empty bottle on [runtime] with [windows] and [backend], both applied
  /// after it is made; a native bottle then gets Wine Mono, last (MB5), so a
  /// Mono failure leaves the bottle made and set.
  Future<Either<AppError, Unit>> create(
    String name, {
    String windows = 'win11',
    String backend = 'auto',
    RuntimeKind runtime = RuntimeKind.bodega,
    void Function(BottleStep step)? onStep,
  });

  /// MB7: installs Wine Mono into the native bottle [name].
  Future<Either<AppError, Unit>> installMono(String name);

  Future<Either<AppError, Unit>> renameBottle(String name, String newName);

  /// Copies the bottle as a new one (M13). An open bottle is refused, unless
  /// [stop] says it may be closed first.
  Future<Either<AppError, Unit>> duplicateBottle(
    String name,
    String newName, {
    bool stop = false,
  });

  /// Saves the bottle as the archive [file] (M14). An open bottle is refused,
  /// unless [stop] says it may be closed first.
  Future<Either<AppError, Unit>> exportBottle(
    String name,
    String file, {
    bool stop = false,
  });

  /// Makes a bottle of the archive [file], and returns its name (M14).
  Future<Either<AppError, String>> importBottle(String file);

  /// Shows or hides an application in the library, without touching its bottle.
  Future<Either<AppError, Unit>> setInLibrary(
    String name,
    String key,
    bool value,
  );

  /// Shows or hides the performance HUD on every launch of an application.
  Future<Either<AppError, Unit>> setHud(String name, String key, bool value);

  /// Moves the bottle [name] to the engine [to] under the same name, and
  /// deletes the old one once that is done (PA8, EM3). Gives the runtimes
  /// (`<id> <arch>`) to install again.
  Future<Either<AppError, List<String>>> moveTo(
    String name,
    RuntimeKind to,
    void Function(NativeMoveStep step) onStep,
  );

  /// Turns one Native engine option of an application on or off (PA2).
  Future<Either<AppError, Unit>> setNativeOption(
    String name,
    String key,
    NativeOption option,
    bool on,
  );

  /// Leaves the application [key] as [changes] says (AE7).
  Future<Either<AppError, Unit>> editApp(
    String name,
    String key,
    AppChanges changes,
  );

  /// Takes the application out of the bottle's list.
  Future<Either<AppError, Unit>> hideApp(String name, String key);

  /// Brings back [key], an app Bodega found that the user hid (EA5).
  Future<Either<AppError, Unit>> showApp(String name, String key);

  /// The last 2,000 lines of a log.
  Future<Either<AppError, List<String>>> logLines(String path);
}
