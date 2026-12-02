import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/app_games/app_games_bloc.dart';
import 'package:bodega/app/bloc/bottle_detail/bottle_detail_bloc.dart';
import 'package:bodega/app/bloc/edit_app/edit_app_bloc.dart';
import 'package:bodega/domain/entities/app_changes.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/entities/native_move_step.dart';
import 'package:bodega/domain/repository/bottle_repository.dart';
import 'package:bodega/domain/repository/game_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class _MockBottles extends Mock implements BottleRepository {}

class _MockGames extends Mock implements GameRepository {}

const _detail = BottleDetail(
  name: 'b',
  ready: true,
  backend: 'auto',
  sync: 'msync',
  env: {'A': '1'},
  hiddenApps: [HiddenApp(key: 'steam:9', title: 'Game')],
);

const _app = LibraryApp(
  bottle: 'b',
  key: 'k',
  id: 'custom',
  title: 'Game',
  exe: r'C:\game.exe',
  backend: 'dxmt',
  backendChoices: ['wine', 'dxmt', 'd3dmetal'],
);

void main() {
  late _MockBottles bottles;
  late _MockGames games;

  setUpAll(() {
    registerFallbackValue((NativeMoveStep _) {});
    registerFallbackValue(const AppChanges(title: ''));
  });

  setUp(() {
    bottles = _MockBottles();
    games = _MockGames();
    when(() => bottles.detail('b')).thenAnswer((_) async => right(_detail));
    when(() => bottles.setOptions('b', env: any(named: 'env')))
        .thenAnswer((_) async => right(unit));
    when(() => bottles.showApp('b', any()))
        .thenAnswer((_) async => right(unit));
    when(() => bottles.editApp('b', 'k', any()))
        .thenAnswer((_) async => right(unit));
  });

  Future<void> loaded(BottleDetailBloc bloc) async {
    bloc.add(const BottleDetailEvent.load('b'));
    await bloc.stream.first;
  }

  group('EA1 the bottle\'s variables', () {
    blocTest<BottleDetailBloc, BottleDetailState>(
      'saved as a map, and an empty text removes them',
      build: () => BottleDetailBloc(bottles),
      act: (bloc) async {
        await loaded(bloc);
        bloc.add(const BottleDetailEvent.setEnv('A=3\n\nB=x=y'));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const BottleDetailEvent.setEnv(''));
      },
      wait: const Duration(milliseconds: 20),
      verify: (_) {
        verify(() => bottles.setOptions('b', env: {'A': '3', 'B': 'x=y'}))
            .called(1);
        verify(() => bottles.setOptions('b', env: {})).called(1);
      },
    );

    blocTest<BottleDetailBloc, BottleDetailState>(
      'a bad line is an error, and nothing is saved',
      build: () => BottleDetailBloc(bottles),
      act: (bloc) async {
        await loaded(bloc);
        bloc.add(const BottleDetailEvent.setEnv('bad line'));
      },
      wait: const Duration(milliseconds: 10),
      verify: (bloc) {
        expect(bloc.state.error, const AppError.badEnvLine(1, 'bad line'));
        verifyNever(() => bottles.setOptions('b', env: any(named: 'env')));
      },
    );
  });

  blocTest<BottleDetailBloc, BottleDetailState>(
    'EA5 restore brings back a removed app and reloads',
    build: () => BottleDetailBloc(bottles),
    act: (bloc) async {
      await loaded(bloc);
      bloc.add(const BottleDetailEvent.showApp('steam:9'));
    },
    wait: const Duration(milliseconds: 10),
    verify: (_) {
      verify(() => bottles.showApp('b', 'steam:9')).called(1);
      verify(() => bottles.detail('b')).called(2);
    },
  );

  group('EA2 a program\'s backend', () {
    blocTest<EditAppBloc, EditAppState>(
      'starts from its exception, and sends a changed one',
      build: () => EditAppBloc(bottles),
      act: (bloc) async {
        bloc.add(const EditAppEvent.start(_app));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.backend, 'dxmt');
        bloc
          ..add(EditAppEvent.changed(bloc.state.copyWith(backend: 'd3dmetal')))
          ..add(const EditAppEvent.submit());
      },
      wait: const Duration(milliseconds: 10),
      verify: (_) {
        final changes =
            verify(() => bottles.editApp('b', 'k', captureAny()))
                    .captured
                    .single
                as AppChanges;
        expect(changes.backend, 'd3dmetal');
      },
    );

    blocTest<EditAppBloc, EditAppState>(
      'an untouched picker sends nothing; no exception starts as automatic',
      build: () => EditAppBloc(bottles),
      act: (bloc) async {
        bloc.add(const EditAppEvent.start(_app));
        await Future<void>.delayed(Duration.zero);
        bloc.add(const EditAppEvent.submit());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(EditAppEvent.start(_app.copyWith(backend: null)));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.backend, 'auto');
      },
      wait: const Duration(milliseconds: 10),
      verify: (_) {
        final changes =
            verify(() => bottles.editApp('b', 'k', captureAny()))
                    .captured
                    .single
                as AppChanges;
        expect(changes.backend, isNull);
      },
    );
  });

  blocTest<AppGamesBloc, AppGamesState>(
    'EA4 taking the optional fix saves it and reloads',
    setUp: () {
      when(() => games.appGames('b')).thenAnswer((_) async => right([]));
      when(() => games.setOptIn('b', 'steam:220', true))
          .thenAnswer((_) async => right(unit));
    },
    build: () => AppGamesBloc(games),
    act: (bloc) async {
      bloc.add(const AppGamesEvent.load('b'));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const AppGamesEvent.setOptIn('steam:220', true));
    },
    wait: const Duration(milliseconds: 10),
    verify: (_) {
      verify(() => games.setOptIn('b', 'steam:220', true)).called(1);
      verify(() => games.appGames('b')).called(2);
    },
  );
}
