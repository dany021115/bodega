import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle.dart';
import 'package:bodega/domain/repository/bottle_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepository extends Mock implements BottleRepository {}

const _steam = Bottle(name: 'steam', ready: true);
const _copy = Bottle(name: 'steam-copy', ready: true);

void main() {
  late _MockRepository repository;

  setUp(() => repository = _MockRepository());

  blocTest<BottlesBloc, BottlesState>(
    'a copy shows it is running, then the new bottle in the list',
    build: () {
      when(() => repository.duplicateBottle('steam', 'steam-copy', stop: false))
          .thenAnswer((_) async => right(unit));
      when(() => repository.list())
          .thenAnswer((_) async => right([_steam, _copy]));
      return BottlesBloc(repository);
    },
    act: (bloc) =>
        bloc.add(const BottlesEvent.duplicate('steam', 'steam-copy')),
    expect: () => [
      isA<BottlesState>().having((s) => s.duplicating, 'duplicating', 'steam'),
      isA<BottlesState>()
          .having((s) => s.duplicating, 'duplicating', isNull)
          .having((s) => s.duplicated, 'duplicated', 'steam-copy')
          .having((s) => s.duplicateId, 'id', 1)
          .having((s) => s.bottles, 'bottles', [_steam, _copy]),
    ],
  );

  blocTest<BottlesBloc, BottlesState>(
    'a copy that is allowed to close the bottle says so to the repository',
    build: () {
      when(() => repository.duplicateBottle('steam', 'steam-copy', stop: true))
          .thenAnswer((_) async => right(unit));
      when(() => repository.list()).thenAnswer((_) async => right([_steam]));
      return BottlesBloc(repository);
    },
    act: (bloc) => bloc.add(
      const BottlesEvent.duplicate('steam', 'steam-copy', stop: true),
    ),
    verify: (_) => verify(
      () => repository.duplicateBottle('steam', 'steam-copy', stop: true),
    ).called(1),
  );

  blocTest<BottlesBloc, BottlesState>(
    'a failed copy says why, and the list stays as it was',
    build: () {
      when(() => repository.duplicateBottle('steam', 'steam-copy', stop: false))
          .thenAnswer((_) async => left(const AppError.bottleOpen('steam')));
      return BottlesBloc(repository);
    },
    act: (bloc) =>
        bloc.add(const BottlesEvent.duplicate('steam', 'steam-copy')),
    verify: (bloc) {
      expect(bloc.state.duplicateError, const AppError.bottleOpen('steam'));
      expect(bloc.state.duplicated, isNull);
      expect(bloc.state.duplicating, isNull);
      expect(bloc.state.duplicateId, 1);
      verifyNever(() => repository.list());
    },
  );

  test('a second copy while one runs is left alone', () async {
    final done = Completer<Either<AppError, Unit>>();
    when(() => repository.duplicateBottle('steam', 'a', stop: false))
        .thenAnswer((_) => done.future);
    when(() => repository.list()).thenAnswer((_) async => right([_steam]));
    final bloc = BottlesBloc(repository)
      ..add(const BottlesEvent.duplicate('steam', 'a'))
      ..add(const BottlesEvent.duplicate('steam', 'b'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.duplicating, 'steam');
    verifyNever(() => repository.duplicateBottle('steam', 'b', stop: false));
    done.complete(right(unit));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.duplicated, 'a');
    await bloc.close();
  });
}
