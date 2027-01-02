import 'package:bodega/domain/entities/android_live.dart';
import 'package:bodega/domain/entities/android_settings.dart';
import 'package:bodega/domain/entities/android_status.dart';
import 'package:bodega/domain/entities/android_step.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:fpdart/fpdart.dart';

/// How a step goes: null while its fraction cannot be told.
typedef AndroidProgress = void Function(AndroidStep step, double? fraction);

/// Android in a window (android-support design §4): an engine of ours and
/// Android's image, both downloaded when the user asks.
abstract class AndroidRepository {
  Future<Either<AppError, AndroidStatus>> status();

  /// Installs what is missing or old. With [google], Google Play too, which
  /// asks for more disk. Cancelled, it is [AppError.cancelled], and the next
  /// try goes on where the download stopped (AN2).
  Future<Either<AppError, Unit>> install(
    AndroidProgress onProgress, {
    bool google = false,
  });

  /// Stops the download that runs, or a Google Play install that has not
  /// changed Android yet.
  void cancel();

  /// How it shows now, off when it does not run (AN19).
  Future<Either<AppError, AndroidLive>> live();

  /// Goes to [place], of [AndroidLive.place], in Bodega's window, starting what
  /// does not run. It ends when the place shows.
  Future<Either<AppError, Unit>> choose(String place, {String? language});
  Future<Either<AppError, Unit>> tell(AndroidOrder order, {String? package});

  /// Saves the picture and gives its path.
  Future<Either<AppError, String>> screenshot();
  Future<Either<AppError, AndroidSettings>> settings();
  Future<Either<AppError, AndroidSettings>> configure(AndroidSettings settings);

  /// Shows Android in a window of its own, in [language], with the app
  /// [package] if any, and starts what does not run (AN3).
  Future<Either<AppError, Unit>> open({String? package, String? language});
  Future<Either<AppError, Unit>> stop();
  Future<Either<AppError, Unit>> installApp(
    String path,
    AndroidProgress onProgress,
  );
  Future<Either<AppError, Unit>> setGoogle(bool on, AndroidProgress onProgress);

  /// The engine alone, which keeps the games, or [everything] (AN9).
  Future<Either<AppError, Unit>> remove({required bool everything});
}
