import 'package:freezed_annotation/freezed_annotation.dart';

part 'lan_room.freezed.dart';

/// How a player reaches whoever opened the room (LN9).
enum LanPath { host, direct, relay, unknown }

/// A player in a room (LN9).
@freezed
abstract class LanPlayer with _$LanPlayer {
  const factory LanPlayer({
    required String name,
    required String address,
    required LanPath path,
  }) = _LanPlayer;
}

/// Why a room couldn't open, or ended (LN9); [other] carries the helper's
/// own text.
enum LanError {
  notInstalled,
  busy,
  badCode,
  wrongCode,
  full,
  closed,
  relay,
  overlap,
  connect,
  lost,
  other,
}

/// What the helper has said of the room so far (LN4).
@freezed
abstract class LanRoomInfo with _$LanRoomInfo {
  const factory LanRoomInfo({
    /// Whoever opened the room only.
    String? code,

    /// This computer's address in the room, once it is in.
    String? address,
    @Default([]) List<LanPlayer> players,
    LanError? error,

    /// The helper's text for [LanError.other].
    String? detail,

    /// The helper is gone: the room is over for this computer.
    @Default(false) bool ended,
  }) = _LanRoomInfo;
}

/// Whether the helper is installed (LN1), and on Linux without a password
/// prompt, the command the user runs.
@freezed
abstract class LanStatus with _$LanStatus {
  const factory LanStatus({
    required bool installed,
    String? manualInstall,

    /// Only Bodega's installer installs it: on Windows (windows-rooms WR7).
    @Default(false) bool reinstall,

    /// The name last used, remembered (LN9).
    @Default('') String name,
  }) = _LanStatus;
}
