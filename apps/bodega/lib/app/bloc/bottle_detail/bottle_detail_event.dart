part of 'bottle_detail_bloc.dart';

@freezed
sealed class BottleDetailEvent with _$BottleDetailEvent {
  const factory BottleDetailEvent.load(String name) = BottleDetailLoadEvent;
  const factory BottleDetailEvent.setBackend(String backend) =
      BottleDetailSetBackendEvent;
  const factory BottleDetailEvent.setSync(String sync) =
      BottleDetailSetSyncEvent;

  /// Moves the bottle to the engine [to] (PA8, EM3).
  const factory BottleDetailEvent.moveTo(RuntimeKind to) =
      BottleDetailMoveToEvent;

  /// A Native engine bottle's retina mode (PA1).
  const factory BottleDetailEvent.setRetina(RetinaMode mode) =
      BottleDetailSetRetinaEvent;
  const factory BottleDetailEvent.setHighRes(bool value) =
      BottleDetailSetHighResEvent;
  const factory BottleDetailEvent.setWindows(String version) =
      BottleDetailSetWindowsEvent;
  const factory BottleDetailEvent.setDlss(bool value) =
      BottleDetailSetDlssEvent;
  const factory BottleDetailEvent.setMetal4(bool value) =
      BottleDetailSetMetal4Event;
  const factory BottleDetailEvent.setAvx(bool value) = BottleDetailSetAvxEvent;
  const factory BottleDetailEvent.setDxvkAsync(bool value) =
      BottleDetailSetDxvkAsyncEvent;

  /// U4: null goes back to the host's user name.
  const factory BottleDetailEvent.setUser(String? user) =
      BottleDetailSetUserEvent;
  const factory BottleDetailEvent.setGpu(String gpu) = BottleDetailSetGpuEvent;
  const factory BottleDetailEvent.setGamemode(bool value) =
      BottleDetailSetGamemodeEvent;
  const factory BottleDetailEvent.removeException(String exe) =
      BottleDetailRemoveExceptionEvent;
  const factory BottleDetailEvent.hideApp(String key) =
      BottleDetailHideAppEvent;

  /// Brings back a found app the user hid (EA5).
  const factory BottleDetailEvent.showApp(String key) =
      BottleDetailShowAppEvent;

  /// The bottle's own variables, as `NAME=value` lines (EA1).
  const factory BottleDetailEvent.setEnv(String text) = BottleDetailSetEnvEvent;
  const factory BottleDetailEvent.delete() = BottleDetailDeleteEvent;
  const factory BottleDetailEvent.rename(String newName) =
      BottleDetailRenameEvent;
  const factory BottleDetailEvent.duplicate(String newName) =
      BottleDetailDuplicateEvent;
  const factory BottleDetailEvent.setInLibrary(String key, bool value) =
      BottleDetailSetInLibraryEvent;
  const factory BottleDetailEvent.setHud(String key, bool value) =
      BottleDetailSetHudEvent;
  const factory BottleDetailEvent.openLog(String path) =
      BottleDetailOpenLogEvent;

  /// MB7: installs Wine Mono into the native bottle.
  const factory BottleDetailEvent.installMono() = BottleDetailInstallMonoEvent;
}
