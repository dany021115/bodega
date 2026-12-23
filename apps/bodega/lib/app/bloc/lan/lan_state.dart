part of 'lan_bloc.dart';

/// Where this computer is with rooms (LN9).
enum LanPhase { none, opening, joining, open, joined }

@freezed
abstract class LanRoomState with _$LanRoomState {
  const LanRoomState._();

  const factory LanRoomState({
    /// False until the first check.
    @Default(false) bool checked,
    @Default(false) bool installed,

    /// On Linux without a password prompt, the command to run (LN1).
    String? manualInstall,

    /// On Windows: Bodega's installer installs the helper, and the page
    /// speaks of no bottles (windows-rooms WR7).
    @Default(false) bool reinstall,

    /// Installing or uninstalling.
    @Default(false) bool busy,

    /// The last install was cancelled, or failed.
    @Default(false) bool installFailed,
    @Default('') String name,
    @Default(LanPhase.none) LanPhase phase,

    /// The room while opening, joining or in it.
    LanRoomInfo? room,

    /// Why the last room couldn't open, or ended; [detail] is the helper's
    /// text.
    LanError? error,
    String? detail,
    AppError? failure,
  }) = _LanRoomState;

  /// In a room, as its creator or a member: what launches see (LN8).
  bool get inRoom => phase == LanPhase.open || phase == LanPhase.joined;
}
