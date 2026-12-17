import 'dart:io';

import 'package:bodega/data/repository/ports_repository_impl.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/port_socket.dart';
import 'package:engine/engine.dart' as engine;
import 'package:flutter_test/flutter_test.dart';

import '_home.dart';

void main() {
  test('each engine TCP state maps to the domain one of its name', () {
    for (final state in engine.TcpState.values) {
      expect(tcpStateOf(state).name, state.name);
    }
    expect(TcpState.values, hasLength(engine.TcpState.values.length));
  });

  test('a socket keeps its ends, its family and its state', () {
    expect(
      portSocketOf((
        id: '0x1',
        protocol: engine.NetProtocol.tcp,
        ipv6: true,
        address: '::1',
        port: 8080,
        remoteAddress: '::1',
        remotePort: 50000,
        state: engine.TcpState.established,
      )),
      const PortSocket(
        protocol: PortProtocol.tcp,
        ipv6: true,
        address: '::1',
        port: 8080,
        remoteAddress: '::1',
        remotePort: 50000,
        state: TcpState.established,
      ),
    );
    expect(
      portSocketOf((
        id: '0x2',
        protocol: engine.NetProtocol.udp,
        ipv6: false,
        address: '*',
        port: 48912,
        remoteAddress: null,
        remotePort: null,
        state: null,
      )),
      const PortSocket(protocol: PortProtocol.udp, address: '*', port: 48912),
    );
  });

  group('against a real home', () {
    late Directory home;
    late PortsRepositoryImpl repository;

    setUp(() {
      home = Directory.systemTemp.createTempSync('bodega-ports');
      repository = PortsRepositoryImpl(TestHome(home.path));
    });
    tearDown(() => home.deleteSync(recursive: true));

    test("a bottle with nothing running: no process, and this computer's "
        'LAN addresses', () async {
      Directory('${home.path}/bottles/quiet/prefix').createSync(
        recursive: true,
      );
      final ports = (await repository.ports(
        'quiet',
      )).getOrElse((error) => fail('$error'));
      expect(ports.processes, isEmpty);
      final lan = await engine.lanAddresses(home.path);
      expect([for (final a in ports.lan) (a.name, a.address)], [
        for (final a in lan) (a.name, a.address),
      ]);
      expect(ports.lan.map((a) => a.address), isNot(contains('127.0.0.1')));
    });

    test('a bottle that is not there is a code', () async {
      final result = await repository.ports('gone');
      expect(
        result.getLeft().toNullable(),
        isA<AppError>().having(
          (error) => error.mapOrNull(bottleNotFound: (e) => e.bottle),
          'bottle',
          'gone',
        ),
      );
    });
  });
}
