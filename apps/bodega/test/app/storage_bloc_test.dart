import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/storage/storage_bloc.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/repository/storage_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class _MockStorage extends Mock implements StorageRepository {}

void main() {
  late _MockStorage repository;
  var cache = 0;

  setUp(() {
    repository = _MockStorage();
    cache = 2000000;
    when(repository.load).thenAnswer(
      (_) async =>
          right((folder: '/data', downloads: cache, next: null, custom: false)),
    );
  });

  const loaded = StorageState(folder: '/data', downloads: 2000000);

  blocTest<StorageBloc, StorageState>(
    'reads the folder and the cache size',
    build: () => StorageBloc(repository),
    act: (bloc) => bloc.add(const StorageEvent.load()),
    expect: () => [loaded],
  );

  blocTest<StorageBloc, StorageState>(
    'emptying leaves it at zero',
    build: () => StorageBloc(repository),
    setUp: () => when(repository.clearDownloads).thenAnswer((_) async {
      cache = 0;
      return right(unit);
    }),
    seed: () => loaded,
    act: (bloc) => bloc.add(const StorageEvent.clearDownloads()),
    expect: () => [const StorageState(folder: '/data')],
  );

  blocTest<StorageBloc, StorageState>(
    'a failure is shown and the size stays',
    build: () => StorageBloc(repository),
    setUp: () =>
        when(repository.clearDownloads)
            .thenAnswer((_) async => left(const AppError.unknown())),
    seed: () => loaded,
    act: (bloc) => bloc.add(const StorageEvent.clearDownloads()),
    expect: () => [loaded.copyWith(error: const AppError.unknown())],
  );

  blocTest<StorageBloc, StorageState>(
    'a chosen folder is the next one',
    build: () => StorageBloc(repository),
    setUp: () => when(() => repository.chooseFolder('/disk')).thenAnswer((
      _,
    ) async {
      when(repository.load).thenAnswer(
        (_) async => right((
          folder: '/data',
          downloads: cache,
          next: '/disk',
          custom: true,
        )),
      );
      return right(unit);
    }),
    seed: () => loaded,
    act: (bloc) => bloc.add(const StorageEvent.chooseFolder('/disk')),
    expect: () => [loaded.copyWith(next: '/disk', custom: true)],
  );
}
