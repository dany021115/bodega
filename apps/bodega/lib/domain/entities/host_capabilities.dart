import 'package:freezed_annotation/freezed_annotation.dart';

part 'host_capabilities.freezed.dart';

/// What the host supports, so the UI only offers what works here.
@freezed
abstract class HostCapabilities with _$HostCapabilities {
  const factory HostCapabilities({
    @Default(true) bool highRes,
    @Default(true) bool avx,
    @Default(true) bool dlss,
    @Default(true) bool d3dmetal,
    @Default(true) bool sdl,
    @Default(false) bool gpu,
    @Default(false) bool gameMode,
    @Default(['msync', 'none']) List<String> syncModes,

    /// Switch games, through an emulator the user installs or as the Mac
    /// apps users make of them: the Mac only, for now.
    @Default(true) bool switchGames,

    /// Android in a window, an optional download: Macs with Apple silicon
    /// (android-support AN1).
    @Default(false) bool androidGames,

    /// DXVK's async compiling: only the Mac's DXVK reads it (RE8).
    @Default(false) bool dxvkAsync,

    /// Retina modes that follow the display, for bottles of either engine:
    /// the Mac only (ER7).
    @Default(true) bool retina,

    /// The Native engine, Mach9, can exist here: a Mac with Apple silicon. An
    /// ARM64 Windows program runs only on it (AA1).
    @Default(true) bool nativeEngine,

    /// Rooms, and the bottles' "LAN games in the room" switch: the Mac and
    /// Linux (LN8).
    @Default(false) bool lanPlay,
  }) = _HostCapabilities;
}
