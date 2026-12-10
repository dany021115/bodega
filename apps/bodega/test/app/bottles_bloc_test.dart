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

  group('export and import', () {
    blocTest<BottlesBloc, BottlesState>(
      'an export shows it is running, then which file it made',
      build: () {
        when(
          () =>
              repository.exportBottle('steam', '/d/steam.tar.gz', stop: false),
        ).thenAnswer((_) async => right(unit));
        return BottlesBloc(repository);
      },
      act: (bloc) =>
          bloc.add(const BottlesEvent.export('steam', '/d/steam.tar.gz')),
      expect: () => [
        isA<BottlesState>().having((s) => s.exporting, 'exporting', 'steam'),
        isA<BottlesState>()
            .having((s) => s.exporting, 'exporting', isNull)
            .having((s) => s.exported, 'exported', (
              bottle: 'steam',
              file: 'steam.tar.gz',
            ))
            .having((s) => s.transferId, 'id', 1),
      ],
    );

    blocTest<BottlesBloc, BottlesState>(
      'an export that is allowed to close the bottle says so',
      build: () {
        when(() => repository.exportBottle('steam', '/d/s.tar.gz', stop: true))
            .thenAnswer((_) async => right(unit));
        return BottlesBloc(repository);
      },
      act: (bloc) => bloc.add(
        const BottlesEvent.export('steam', '/d/s.tar.gz', stop: true),
      ),
      verify: (_) => verify(
        () => repository.exportBottle('steam', '/d/s.tar.gz', stop: true),
      ).called(1),
    );

    blocTest<BottlesBloc, BottlesState>(
      'a failed export says why and made no file',
      build: () {
        when(() => repository.exportBottle('steam', '/d/s.tar.gz', stop: false))
            .thenAnswer((_) async => left(const AppError.bottleOpen('steam')));
        return BottlesBloc(repository);
      },
      act: (bloc) =>
          bloc.add(const BottlesEvent.export('steam', '/d/s.tar.gz')),
      verify: (bloc) {
        expect(bloc.state.transferError, const AppError.bottleOpen('steam'));
        expect(bloc.state.exported, isNull);
        expect(bloc.state.exporting, isNull);
        expect(bloc.state.transferId, 1);
      },
    );

    blocTest<BottlesBloc, BottlesState>(
      'an import shows it is running, then the new bottle in the list',
      build: () {
        when(() => repository.importBottle('/d/steam.tar.gz'))
            .thenAnswer((_) async => right('steam-2'));
        when(() => repository.list()).thenAnswer(
          (_) async =>
              right([_steam, const Bottle(name: 'steam-2', ready: true)]),
        );
        return BottlesBloc(repository);
      },
      act: (bloc) => bloc.add(const BottlesEvent.import('/d/steam.tar.gz')),
      expect: () => [
        isA<BottlesState>().having((s) => s.importing, 'importing', isTrue),
        isA<BottlesState>()
            .having((s) => s.importing, 'importing', isFalse)
            .having((s) => s.imported, 'imported', 'steam-2')
            .having((s) => s.bottles.length, 'bottles', 2)
            .having((s) => s.transferId, 'id', 1),
      ],
    );

    blocTest<BottlesBloc, BottlesState>(
      'a file that is not a bottle says so, and the list stays',
      build: () {
        when(() => repository.importBottle('/d/x.tar.gz')).thenAnswer(
          (_) async => left(const AppError.badBottleArchive('/d/x.tar.gz')),
        );
        return BottlesBloc(repository);
      },
      act: (bloc) => bloc.add(const BottlesEvent.import('/d/x.tar.gz')),
      verify: (bloc) {
        expect(
          bloc.state.transferError,
          const AppError.badBottleArchive('/d/x.tar.gz'),
        );
        expect(bloc.state.imported, isNull);
        expect(bloc.state.importing, isFalse);
        verifyNever(() => repository.list());
      },
    );

    test('one job at a time, whichever kinds they are', () async {
      final done = Completer<Either<AppError, Unit>>();
      when(() => repository.duplicateBottle('steam', 'a', stop: false))
          .thenAnswer((_) => done.future);
      when(() => repository.list()).thenAnswer((_) async => right([_steam]));
      final bloc = BottlesBloc(repository)
        ..add(const BottlesEvent.duplicate('steam', 'a'))
        ..add(const BottlesEvent.export('steam', '/d/s.tar.gz'))
        ..add(const BottlesEvent.import('/d/s.tar.gz'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.working, isTrue);
      verifyNever(
        () => repository.exportBottle(any(), any(), stop: any(named: 'stop')),
      );
      verifyNever(() => repository.importBottle(any()));
      done.complete(right(unit));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.working, isFalse);
      await bloc.close();
    });
  });
}
