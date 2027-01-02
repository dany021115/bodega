import 'package:bodega/domain/entities/android_app.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'android_live.freezed.dart';

enum AndroidPower { off, starting, running, failed }

/// What the user can ask of a running Android, besides going to a place.
enum AndroidOrder {
  close,
  uninstall,
  recent,
  rotate,

  /// Opens the screenshots' folder.
  folder,

  /// Ends the apps in the background.
  trim,

  /// The user goes to another section of Bodega, and comes back.
  leave,
  back,

  /// Its own window goes away, and Android is in Bodega's again.
  hide,
  restart,
}

/// Android as Bodega's window shows it (android-support AN16, AN19).
@freezed
abstract class AndroidLive with _$AndroidLive {
  const AndroidLive._();

  /// Bodega's home, and Android's own.
  static const home = 'home';
  static const whole = 'android';

  const factory AndroidLive({
    @Default(AndroidPower.off) AndroidPower power,

    /// Why it failed, as the engine words it.
    @Default('') String detail,

    /// [home], [whole], or the package of a tab.
    @Default(AndroidLive.home) String place,
    @Default([]) List<AndroidApp> tabs,

    /// How Android turned its picture, in quarters.
    @Default(0) int turn,

    /// Where its picture is read from, once there is one.
    String? screen,

    /// It shows in its own window, not in Bodega's.
    @Default(false) bool window,

    /// Where the shown game keeps its controls (AN6); null for the rest.
    String? controls,

    /// Android's keyboard is up: keys are text, not controls.
    @Default(false) bool writing,
  }) = _AndroidLive;

  bool get atHome => place == home;
}
