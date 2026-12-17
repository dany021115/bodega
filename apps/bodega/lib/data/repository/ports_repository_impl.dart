import 'dart:isolate';

import 'package:bodega/data/service/engine_home.dart';
import 'package:bodega/data/service/repository_call.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_ports.dart';
import 'package:bodega/domain/entities/port_socket.dart';
import 'package:bodega/domain/repository/ports_repository.dart';
import 'package:engine/engine.dart' as engine;
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: PortsRepository)
class PortsRepositoryImpl implements PortsRepository {
  final EngineHome _home;

  PortsRepositoryImpl(this._home);

  /// Off the UI isolate: on the Mac, finding a bottle's processes reads every
  /// open file of every Wine process (AP12).
  @override
  Future<Either<AppError, BottlePorts>> ports(String bottle) {
    final home = _home.path;
    return repositoryCall(() async {
      final processes = await Isolate.run(
        () => engine.bottlePorts(home, bottle),
      );
      final lan = await engine.lanAddresses(home);
      return BottlePorts(
        processes: [
          for (final process in processes)
            ProcessPorts(
              pid: process.pid,
              name: process.name,
              sockets: [for (final s in process.sockets) portSocketOf(s)],
            ),
        ],
        lan: [
          for (final address in lan)
            LanAddress(
              name: address.name,
              address: address.address,
              room: address.room,
            ),
        ],
      );
    });
  }
}

/// The engine's [socket] as its domain twin.
PortSocket portSocketOf(engine.NetSocket socket) => PortSocket(
  protocol: switch (socket.protocol) {
    engine.NetProtocol.tcp => PortProtocol.tcp,
    engine.NetProtocol.udp => PortProtocol.udp,
  },
  ipv6: socket.ipv6,
  address: socket.address,
  port: socket.port,
  remoteAddress: socket.remoteAddress,
  remotePort: socket.remotePort,
  state: switch (socket.state) {
    null => null,
    final state => tcpStateOf(state),
  },
);

/// One case per state and no default, so a state the engine adds fails the
/// build here until the domain has it (E12).
TcpState tcpStateOf(engine.TcpState state) => switch (state) {
  engine.TcpState.listen => TcpState.listen,
  engine.TcpState.established => TcpState.established,
  engine.TcpState.synSent => TcpState.synSent,
  engine.TcpState.synReceived => TcpState.synReceived,
  engine.TcpState.finWait1 => TcpState.finWait1,
  engine.TcpState.finWait2 => TcpState.finWait2,
  engine.TcpState.closeWait => TcpState.closeWait,
  engine.TcpState.closing => TcpState.closing,
  engine.TcpState.lastAck => TcpState.lastAck,
  engine.TcpState.timeWait => TcpState.timeWait,
  engine.TcpState.closed => TcpState.closed,
  engine.TcpState.other => TcpState.other,
};
