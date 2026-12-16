import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/lan/lan_bloc.dart';
import 'package:bodega/domain/entities/lan_room.dart';
import 'package:bodega/domain/repository/lan_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class _MockLan extends Mock implements LanRepository {}

void main() {
  late _MockLan repository;
  late StreamController<LanRoomInfo> room;
  var installed = false;

  setUp(() {
    repository = _MockLan();
    room = StreamController<LanRoomInfo>();
    installed = false;
    when(repository.status).thenAnswer(
      (_) async => right(LanStatus(installed: installed, name: 'Ana')),
    );
    when(() => repository.open(any()))
        .thenAnswer((_) async => right(room.stream));
    when(() => repository.join(any(), any()))
        .thenAnswer((_) async => right(room.stream));
    when(repository.leave).thenAnswer((_) async => room.close());
  });

  const ready = LanRoomState(checked: true, installed: true, name: 'Ana');
  const players = [
    LanPlayer(name: 'Ana', address: '10.78.42.1', path: LanPath.host),
    LanPlayer(name: 'Beto', address: '10.78.42.2', path: LanPath.relay),
  ];

  blocTest<LanBloc, LanRoomState>(
    'LN1 check: not installed, and the name last used',
    build: () => LanBloc(repository),
    act: (bloc) => bloc.add(const LanEvent.check()),
    expect: () => [const LanRoomState(checked: true, name: 'Ana')],
  );

  blocTest<LanBloc, LanRoomState>(
    'LN1 install: checked again once done',
    build: () => LanBloc(repository),
    setUp: () => when(repository.install).thenAnswer((_) async {
      installed = true;
      return right(true);
    }),
    act: (bloc) => bloc.add(const LanEvent.install()),
    expect: () => [const LanRoomState(busy: true), const LanRoomState(), ready],
  );

  blocTest<LanBloc, LanRoomState>(
    'LN1 a cancelled prompt says it was not installed',
    build: () => LanBloc(repository),
    setUp: () => when(repository.install).thenAnswer((_) async => right(false)),
    act: (bloc) => bloc.add(const LanEvent.install()),
    expect: () => [
      const LanRoomState(busy: true),
      const LanRoomState(installFailed: true),
      const LanRoomState(checked: true, name: 'Ana', installFailed: true),
    ],
  );

  blocTest<LanBloc, LanRoomState>(
    'LN9 open: opening, then open with its code and players, then left',
    build: () => LanBloc(repository),
    seed: () => ready,
    act: (bloc) async {
      bloc.add(const LanEvent.open('Ana'));
      await Future<void>.delayed(Duration.zero);
      room.add(
        const LanRoomInfo(code: 'abc', address: '10.78.42.1', players: players),
      );
      await Future<void>.delayed(Duration.zero);
      bloc.add(const LanEvent.leave());
    },
    expect: () => [
      ready.copyWith(phase: LanPhase.opening),
      ready.copyWith(
        phase: LanPhase.open,
        room: const LanRoomInfo(
          code: 'abc',
          address: '10.78.42.1',
          players: players,
        ),
      ),
      ready,
    ],
    verify: (_) => verify(() => repository.open('Ana')).called(1),
  );

  blocTest<LanBloc, LanRoomState>(
    'LN9 join: a wrong code ends it, and says so',
    build: () => LanBloc(repository),
    seed: () => ready,
    act: (bloc) async {
      bloc.add(const LanEvent.join('abc', 'Ana'));
      await Future<void>.delayed(Duration.zero);
      room.add(
        const LanRoomInfo(
          error: LanError.wrongCode,
          detail: 'wrong-code',
          ended: true,
        ),
      );
      await room.close();
    },
    expect: () => [
      ready.copyWith(phase: LanPhase.joining),
      ready.copyWith(error: LanError.wrongCode, detail: 'wrong-code'),
    ],
  );

  blocTest<LanBloc, LanRoomState>(
    'LN9 a member sees the room closed',
    build: () => LanBloc(repository),
    seed: () => ready,
    act: (bloc) async {
      bloc.add(const LanEvent.join('abc', 'Ana'));
      await Future<void>.delayed(Duration.zero);
      room.add(const LanRoomInfo(address: '10.78.42.2', players: players));
      await Future<void>.delayed(Duration.zero);
      room.add(
        const LanRoomInfo(
          address: '10.78.42.2',
          error: LanError.closed,
          detail: 'closed',
          ended: true,
        ),
      );
      await room.close();
    },
    expect: () => [
      ready.copyWith(phase: LanPhase.joining),
      ready.copyWith(
        phase: LanPhase.joined,
        room: const LanRoomInfo(address: '10.78.42.2', players: players),
      ),
      ready.copyWith(error: LanError.closed, detail: 'closed'),
    ],
  );

  blocTest<LanBloc, LanRoomState>(
    'LN1 an outdated helper asks to install again',
    build: () => LanBloc(repository),
    seed: () => ready,
    act: (bloc) async {
      bloc.add(const LanEvent.open('Ana'));
      await Future<void>.delayed(Duration.zero);
      room.add(
        const LanRoomInfo(
          error: LanError.notInstalled,
          detail: 'not-installed',
          ended: true,
        ),
      );
      await room.close();
    },
    expect: () => [
      ready.copyWith(phase: LanPhase.opening),
      ready.copyWith(
        installed: false,
        error: LanError.notInstalled,
        detail: 'not-installed',
      ),
    ],
  );
}
