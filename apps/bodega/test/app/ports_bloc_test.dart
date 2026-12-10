import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/ports/ports_bloc.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_ports.dart';
import 'package:bodega/domain/entities/port_socket.dart';
import 'package:bodega/domain/repository/ports_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class _MockPorts extends Mock implements PortsRepository {}

const _listen = PortSocket(
  protocol: PortProtocol.tcp,
  address: '*',
  port: 51557,
  state: TcpState.listen,
);
const _udp = PortSocket(protocol: PortProtocol.udp, address: '*', port: 5000);

/// In pid order, as the engine gives them.
const _ports = BottlePorts(
  processes: [
    ProcessPorts(pid: 30001, name: 'wineserver', sockets: [_udp]),
    ProcessPorts(pid: 30020, name: 'services.exe'),
    ProcessPorts(pid: 30039, name: 'Player.exe', sockets: [_listen]),
    ProcessPorts(pid: 30040, name: 'Player.exe'),
  ],
  lan: [LanAddress(name: 'en0', address: '192.168.1.20')],
);

void main() {
  late _MockPorts repository;
  final every = PortsBloc.refreshEvery;

  setUp(() {
    repository = _MockPorts();
    when(() => repository.ports(any())).thenAnswer((_) async => right(_ports));
    // Long enough that no tick comes in a test that does not wait for one.
    PortsBloc.refreshEvery = const Duration(hours: 1);
  });
  tearDown(() => PortsBloc.refreshEvery = every);

  blocTest<PortsBloc, PortsState>(
    "AP9 reads the bottle's ports, the app's own processes first",
    build: () => PortsBloc(repository),
    // Another path and case than the process's name: the file name counts.
    act: (bloc) =>
        bloc.add(const PortsEvent.start('Media', r'Z:\Volumes\X\player.EXE')),
    expect: () => [
      const PortsState(bottle: 'Media', exe: r'Z:\Volumes\X\player.EXE'),
      const PortsState(
        bottle: 'Media',
        exe: r'Z:\Volumes\X\player.EXE',
        isLoading: false,
        ports: _ports,
      ),
    ],
    verify: (bloc) {
      verify(() => repository.ports('Media')).called(1);
      // Both of the app's own, even the one without a socket; then the
      // others that hold one; services.exe holds none.
      expect(bloc.state.processes.map((p) => p.pid), [30039, 30040, 30001]);
    },
  );

  blocTest<PortsBloc, PortsState>(
    'AP9 an app that matches no process: the others keep pid order',
    build: () => PortsBloc(repository),
    act: (bloc) => bloc.add(
      const PortsEvent.start('Steam', r'C:\Program Files (x86)\Steam\x.exe'),
    ),
    skip: 1,
    verify: (bloc) =>
        expect(bloc.state.processes.map((p) => p.pid), [30001, 30039]),
  );

  test('AP12 reads again every refreshEvery, and never after close', () async {
    PortsBloc.refreshEvery = const Duration(milliseconds: 20);
    final bloc = PortsBloc(repository)
      ..add(const PortsEvent.start('Media', 'Player.exe'));
    await Future<void>.delayed(const Duration(milliseconds: 110));
    final whileOpen = verify(() => repository.ports('Media')).callCount;
    expect(whileOpen, greaterThanOrEqualTo(3));
    await bloc.close();
    await Future<void>.delayed(const Duration(milliseconds: 110));
    verifyNever(() => repository.ports(any()));
  });

  test('AP12 a tick while a read is on its way is skipped', () async {
    final slow = Completer<Either<AppError, BottlePorts>>();
    when(() => repository.ports(any())).thenAnswer((_) => slow.future);
    final bloc = PortsBloc(repository)
      ..add(const PortsEvent.start('Media', 'Player.exe'))
      ..add(const PortsEvent.refresh())
      ..add(const PortsEvent.refresh());
    await Future<void>.delayed(Duration.zero);
    verify(() => repository.ports('Media')).called(1);
    slow.complete(right(_ports));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.ports, _ports);
    // Once it is back, the next tick reads again.
    bloc.add(const PortsEvent.refresh());
    await Future<void>.delayed(Duration.zero);
    verify(() => repository.ports('Media')).called(1);
    await bloc.close();
  });

  blocTest<PortsBloc, PortsState>(
    'AP12 once the app stops, no more reads',
    build: () => PortsBloc(repository),
    act: (bloc) async {
      bloc.add(const PortsEvent.start('Media', 'Player.exe'));
      await Future<void>.delayed(Duration.zero);
      bloc
        ..add(const PortsEvent.stop())
        ..add(const PortsEvent.refresh());
    },
    skip: 2,
    expect: () => [
      const PortsState(
        bottle: 'Media',
        exe: 'Player.exe',
        isLoading: false,
        ports: _ports,
        stopped: true,
      ),
    ],
    verify: (_) => verify(() => repository.ports('Media')).called(1),
  );

  blocTest<PortsBloc, PortsState>(
    'a failed read keeps what was shown, with its code',
    build: () => PortsBloc(repository),
    act: (bloc) async {
      bloc.add(const PortsEvent.start('Media', 'Player.exe'));
      await Future<void>.delayed(Duration.zero);
      when(
        () => repository.ports(any()),
      ).thenAnswer((_) async => left(const AppError.unknown(detail: 'lsof')));
      bloc.add(const PortsEvent.refresh());
    },
    skip: 2,
    expect: () => [
      const PortsState(
        bottle: 'Media',
        exe: 'Player.exe',
        isLoading: false,
        ports: _ports,
        error: AppError.unknown(detail: 'lsof'),
      ),
    ],
  );
}
