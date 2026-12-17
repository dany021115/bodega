import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/entities/retina_mode.dart';
import 'package:bodega/domain/entities/runtime_kind.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'bottle_detail.freezed.dart';

@freezed
abstract class ProgramBackend with _$ProgramBackend {
  const factory ProgramBackend({required String exe, required String backend}) =
      _ProgramBackend;
}

/// An app Bodega found in the bottle that the user hid (ES6).
@freezed
abstract class HiddenApp with _$HiddenApp {
  const factory HiddenApp({required String key, required String title}) =
      _HiddenApp;
}

@freezed
abstract class BottleLogEntry with _$BottleLogEntry {
  const factory BottleLogEntry({
    required String path,
    required String name,
    required DateTime modified,
    int? exitCode,
  }) = _BottleLogEntry;
}

@freezed
abstract class BottleDetail with _$BottleDetail {
  const factory BottleDetail({
    required String name,
    required bool ready,
    required String backend,
    required String sync,
    @Default(false) bool highRes,

    /// A Native engine bottle's retina mode (PA1); Rosetta's is [highRes].
    @Default(RetinaMode.auto) RetinaMode retina,

    /// The Native engine is installed, so a Rosetta bottle can move to it
    /// (PA8).
    @Default(false) bool nativeInstalled,
    @Default(false) bool dlss,

    /// A Native engine bottle's Mach9 runs DLSS (0.8.0 or later).
    @Default(false) bool mach9Dlss,

    /// The game's LAN broadcasts also reach the room (LN8).
    @Default(false) bool lanPlay,

    /// D3DMetal's Metal 4 path for a Rosetta bottle (ER8).
    @Default(false) bool metal4,
    @Default(true) bool avx,

    /// DXVK compiles shaders in the background (RE8).
    @Default(false) bool dxvkAsync,
    @Default('auto') String gpu,
    @Default(false) bool gamemode,
    @Default('win10') String windows,

    /// The Windows user its games see; empty for [macUser] (U1).
    @Default('') String user,

    /// The host's user name, which Wine takes when [user] is empty.
    @Default('') String macUser,

    /// Where `C:` is, to show it in the file manager.
    @Default('') String driveC,
    @Default([]) List<LibraryApp> apps,
    @Default([]) List<ProgramBackend> exceptions,

    /// The bottle's own variables, which every launch in it gets (EA1).
    @Default({}) Map<String, String> env,

    /// The apps Bodega found that the user hid (EA5).
    @Default([]) List<HiddenApp> hiddenApps,
    @Default([]) List<BottleLogEntry> logs,
    @Default([]) List<String> installedBackends,

    /// The Wine it runs on: its prefix's (D2).
    @Default(RuntimeKind.bodega) RuntimeKind runtime,

    /// A native bottle without Wine Mono (MB7).
    @Default(false) bool monoMissing,
  }) = _BottleDetail;
}
