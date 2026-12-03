part of 'switch_bloc.dart';

@freezed
sealed class SwitchEvent with _$SwitchEvent {
  /// Reads the status, the games and the runs, and follows each run.
  const factory SwitchEvent.load() = SwitchLoadEvent;

  /// Adds game files and native games picked on the page.
  const factory SwitchEvent.addFiles(List<String> paths) = SwitchAddFilesEvent;

  /// Adds the games a folder holds.
  const factory SwitchEvent.addFolder(String folder) = SwitchAddFolderEvent;

  /// Takes a game out of the list. Its file stays where it is.
  const factory SwitchEvent.remove(String path) = SwitchRemoveEvent;

  /// Keeps [app] as the emulator while the Applications folders hold none.
  const factory SwitchEvent.chooseEmulator(String app) =
      SwitchChooseEmulatorEvent;

  /// Whether games open full screen, from their next launch.
  const factory SwitchEvent.setFullscreen(bool value) =
      SwitchSetFullscreenEvent;

  /// Whether games open without the emulator's window (EA3).
  const factory SwitchEvent.setHeadless(bool value) = SwitchSetHeadlessEvent;

  /// Copies the keys the user picked where the emulator reads them.
  const factory SwitchEvent.installKeys(List<String> paths) =
      SwitchInstallKeysEvent;

  /// Opens the emulator's own installer on the firmware the user picked.
  const factory SwitchEvent.installFirmware(String path) =
      SwitchInstallFirmwareEvent;

  /// Looks again for what is missing, at the least cost, and quietly: the
  /// page adds it every few seconds (switch-setup SS7).
  const factory SwitchEvent.poll() = SwitchPollEvent;
  const factory SwitchEvent.open(String path) = SwitchOpenEvent;
  const factory SwitchEvent.stop(String path) = SwitchStopEvent;

  /// A followed run of [path] ended with [code], or null when that cannot be
  /// told. The bloc adds it itself.
  const factory SwitchEvent.ended(String path, int? code) = SwitchEndedEvent;
}
