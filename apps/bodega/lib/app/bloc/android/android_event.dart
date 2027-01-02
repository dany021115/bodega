part of 'android_bloc.dart';

@freezed
sealed class AndroidEvent with _$AndroidEvent {
  /// Reads what is here. The page adds it when it shows and every few seconds.
  const factory AndroidEvent.load() = AndroidLoadEvent;

  /// Installs what is missing or old, and [google] Play after it (AN12).
  const factory AndroidEvent.install({@Default(false) bool google}) =
      AndroidInstallEvent;
  const factory AndroidEvent.cancel() = AndroidCancelEvent;

  /// Reads how it shows now. The page adds it each second while it shows.
  const factory AndroidEvent.look() = AndroidLookEvent;

  /// Goes to a place of [AndroidLive.place], starting Android if needed.
  const factory AndroidEvent.choose(String place, {String? language}) =
      AndroidChooseEvent;
  const factory AndroidEvent.tell(AndroidOrder order, {String? package}) =
      AndroidTellEvent;
  const factory AndroidEvent.screenshot() = AndroidScreenshotEvent;

  /// Reads the settings, or saves [settings] first (AN17).
  const factory AndroidEvent.settings([AndroidSettings? settings]) =
      AndroidSettingsEvent;

  /// Shows it in a window of its own.
  const factory AndroidEvent.open({String? package, String? language}) =
      AndroidOpenEvent;
  const factory AndroidEvent.stop() = AndroidStopEvent;

  /// Installs the picked or dropped files, one after another (AN5).
  const factory AndroidEvent.addApps(List<String> paths) = AndroidAddAppsEvent;
  const factory AndroidEvent.setGoogle(bool on) = AndroidSetGoogleEvent;
  const factory AndroidEvent.remove({required bool everything}) =
      AndroidRemoveEvent;
}
