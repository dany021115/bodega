import 'package:bodega/domain/entities/port_socket.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'bottle_ports.freezed.dart';

/// A process of a bottle and the sockets listed under it (AP4, AP5): its
/// program's file name as it runs (`Player.exe`), or `wineserver`.
@freezed
abstract class ProcessPorts with _$ProcessPorts {
  const ProcessPorts._();

  const factory ProcessPorts({
    required int pid,
    required String name,
    @Default([]) List<PortSocket> sockets,
  }) = _ProcessPorts;

  /// The wineserver: its sockets are the ones no Windows process holds
  /// itself, which is most of them on the Native engine (AP4).
  bool get server => name == 'wineserver';
}

/// One of this computer's addresses on the network, with its interface
/// (AP6): `en0`, or the room's, which comes first (LN10).
@freezed
abstract class LanAddress with _$LanAddress {
  const factory LanAddress({
    required String name,
    required String address,
    @Default(false) bool room,
  }) = _LanAddress;
}

/// What the ports dialog shows (AP9, AP11): the bottle's processes in pid
/// order and this computer's LAN addresses.
@freezed
abstract class BottlePorts with _$BottlePorts {
  const BottlePorts._();

  const factory BottlePorts({
    @Default([]) List<ProcessPorts> processes,
    @Default([]) List<LanAddress> lan,
  }) = _BottlePorts;

  /// The processes the dialog lists for the app whose exe is [exe] (AP9):
  /// the app's own first, matched by the exe's file name without case; then
  /// the others that hold a socket, in pid order. The app's own stay even
  /// without one.
  List<ProcessPorts> forApp(String exe) {
    final program = exe.split(RegExp(r'[\\/]')).last.toLowerCase();
    bool own(ProcessPorts process) => process.name.toLowerCase() == program;
    return [
      ...processes.where(own),
      ...processes.where((p) => !own(p) && p.sockets.isNotEmpty),
    ];
  }
}
