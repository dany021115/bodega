import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/bottle_detail/bottle_detail_bloc.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:bodega/domain/entities/native_move_step.dart';
import 'package:bodega/domain/entities/retina_mode.dart';
import 'package:bodega/domain/entities/runtime_kind.dart';
import 'package:bodega/domain/entities/wine_tool.dart';
import 'package:bodega/domain/repository/bottle_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class _MockBottles extends Mock implements BottleRepository {}

const _detail = BottleDetail(
  name: 'steam',
  ready: true,
  backend: 'auto',
  sync: 'msync',
);

void main() {
  setUpAll(() => registerFallbackValue((NativeMoveStep _) {}));
  late _MockBottles repository;

  setUp(() {
    repository = _MockBottles();
    when(() => repository.detail('steam'))
        .thenAnswer((_) async => right(_detail));
  });

  BottleDetailBloc build() => BottleDetailBloc(repository);
  const load = BottleDetailEvent.load('steam');

  blocTest<BottleDetailBloc, BottleDetailState>(
    'loads',
    build: build,
    act: (bloc) => bloc.add(load),
    expect: () => const [BottleDetailState(isLoading: false, detail: _detail)],
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'changing backend and msync saves them and reloads',
    build: () {
      when(() => repository.setBackend('steam', 'dxmt'))
          .thenAnswer((_) async => right(unit));
      when(() => repository.setSync('steam', 'none'))
          .thenAnswer((_) async => right(unit));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc
        ..add(const BottleDetailEvent.setBackend('dxmt'))
        ..add(const BottleDetailEvent.setSync('none'));
    },
    wait: const Duration(milliseconds: 10),
    verify: (bloc) {
      verify(() => repository.setBackend('steam', 'dxmt')).called(1);
      verify(() => repository.setSync('steam', 'none')).called(1);
      verify(() => repository.detail('steam')).called(3);
      expect(bloc.state.isBusy, isFalse);
    },
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'removing an exception sets that program to auto',
    build: () {
      when(() => repository.setBackend('steam', 'auto', exe: 'steam.exe'))
          .thenAnswer((_) async => right(unit));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc.add(const BottleDetailEvent.removeException('steam.exe'));
    },
    wait: const Duration(milliseconds: 10),
    verify: (_) =>
        verify(() => repository.setBackend('steam', 'auto', exe: 'steam.exe'))
            .called(1),
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'hiding an application reloads the bottle',
    build: () {
      when(() => repository.hideApp('steam', 'steam:9'))
          .thenAnswer((_) async => right(unit));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc.add(const BottleDetailEvent.hideApp('steam:9'));
    },
    wait: const Duration(milliseconds: 10),
    verify: (_) {
      verify(() => repository.hideApp('steam', 'steam:9')).called(1);
      verify(() => repository.detail('steam')).called(2);
    },
  );

  for (final to in RuntimeKind.values) {
    blocTest<BottleDetailBloc, BottleDetailState>(
      'PA8, EM3 a move to ${to.name} shows its steps, counts once and '
      'reloads',
      build: () {
        when(() => repository.moveTo('steam', to, any()))
            .thenAnswer((call) async {
              final onStep =
                  call.positionalArguments[2] as void Function(NativeMoveStep);
              NativeMoveStep.values.forEach(onStep);
              return right(const ['vcrun2008 x86']);
            });
        return build();
      },
      act: (bloc) async {
        bloc.add(load);
        await bloc.stream.first;
        bloc.add(BottleDetailEvent.moveTo(to));
      },
      wait: const Duration(milliseconds: 20),
      verify: (bloc) {
        expect(bloc.state.moveStep, isNull);
        expect(bloc.state.moveTarget, to);
        expect(bloc.state.moves, 1);
        expect(bloc.state.reinstall, ['vcrun2008 x86']);
        verify(() => repository.detail('steam')).called(2);
      },
    );

    blocTest<BottleDetailBloc, BottleDetailState>(
      'PA8, EM3 a failed move to ${to.name} says why and counts nothing',
      build: () {
        when(() => repository.moveTo('steam', to, any()))
            .thenAnswer((_) async => left(const AppError.bottleOpen('steam')));
        return build();
      },
      act: (bloc) async {
        bloc.add(load);
        await bloc.stream.first;
        bloc.add(BottleDetailEvent.moveTo(to));
      },
      wait: const Duration(milliseconds: 20),
      verify: (bloc) {
        expect(bloc.state.moves, 0);
        expect(bloc.state.error, const AppError.bottleOpen('steam'));
      },
    );
  }

  blocTest<BottleDetailBloc, BottleDetailState>(
    'each setting goes to the repository and reloads',
    build: () {
      when(() => repository.setHighRes('steam', true))
          .thenAnswer((_) async => right(unit));
      when(() => repository.setWindowsVersion('steam', 'win7'))
          .thenAnswer((_) async => right(unit));
      when(() => repository.setOptions('steam', dlss: true))
          .thenAnswer((_) async => right(unit));
      when(() => repository.setOptions('steam', metal4: true))
          .thenAnswer((_) async => right(unit));
      when(() => repository.setOptions('steam', avx: false))
          .thenAnswer((_) async => right(unit));
      when(() => repository.setOptions('steam', dxvkAsync: true))
          .thenAnswer((_) async => right(unit));
      when(() => repository.setUser('steam', 'Dany'))
          .thenAnswer((_) async => right(unit));
      when(() => repository.setRetina('steam', RetinaMode.off))
          .thenAnswer((_) async => right(unit));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc
        ..add(const BottleDetailEvent.setHighRes(true))
        ..add(const BottleDetailEvent.setWindows('win7'))
        ..add(const BottleDetailEvent.setDlss(true))
        ..add(const BottleDetailEvent.setMetal4(true))
        ..add(const BottleDetailEvent.setAvx(false))
        ..add(const BottleDetailEvent.setDxvkAsync(true))
        ..add(const BottleDetailEvent.setUser('Dany'))
        ..add(const BottleDetailEvent.setRetina(RetinaMode.off));
    },
    wait: const Duration(milliseconds: 20),
    verify: (bloc) {
      verify(() => repository.setHighRes('steam', true)).called(1);
      verify(() => repository.setWindowsVersion('steam', 'win7')).called(1);
      verify(() => repository.setOptions('steam', dlss: true)).called(1);
      verify(() => repository.setOptions('steam', metal4: true)).called(1);
      verify(() => repository.setOptions('steam', avx: false)).called(1);
      verify(() => repository.setOptions('steam', dxvkAsync: true)).called(1);
      verify(() => repository.setUser('steam', 'Dany')).called(1);
      verify(() => repository.setRetina('steam', RetinaMode.off)).called(1);
      verify(() => repository.detail('steam')).called(9);
      expect(bloc.state.isBusy, isFalse);
    },
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'gpu and gamemode go to the repository and reload',
    build: () {
      when(() => repository.setOptions('steam', gpu: 'discrete'))
          .thenAnswer((_) async => right(unit));
      when(() => repository.setOptions('steam', gamemode: true))
          .thenAnswer((_) async => right(unit));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc
        ..add(const BottleDetailEvent.setGpu('discrete'))
        ..add(const BottleDetailEvent.setGamemode(true));
    },
    wait: const Duration(milliseconds: 20),
    verify: (bloc) {
      verify(() => repository.setOptions('steam', gpu: 'discrete')).called(1);
      verify(() => repository.setOptions('steam', gamemode: true)).called(1);
      verify(() => repository.detail('steam')).called(3);
      expect(bloc.state.isBusy, isFalse);
    },
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'a failed setting is shown and the bottle stays',
    build: () {
      when(() => repository.setWindowsVersion('steam', 'win7')).thenAnswer(
        (_) async => left(
          const AppError.wineToolFailed(WineTool.winecfg, 1, '/l/windows.log'),
        ),
      );
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc.add(const BottleDetailEvent.setWindows('win7'));
    },
    wait: const Duration(milliseconds: 10),
    verify: (bloc) {
      expect(
        bloc.state.error,
        const AppError.wineToolFailed(WineTool.winecfg, 1, '/l/windows.log'),
      );
      expect(bloc.state.detail, _detail);
    },
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'deleting tells the page to go back to the list',
    build: () {
      when(() => repository.delete('steam'))
          .thenAnswer((_) async => right(unit));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc.add(const BottleDetailEvent.delete());
    },
    wait: const Duration(milliseconds: 10),
    verify: (bloc) => expect(bloc.state.deleted, isTrue),
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'an engine error stays in the state, with the bottle still shown',
    build: () {
      when(
        () => repository.delete('steam'),
      ).thenAnswer((_) async => left(const AppError.bottleNotFound('steam')));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc.add(const BottleDetailEvent.delete());
    },
    wait: const Duration(milliseconds: 10),
    verify: (bloc) {
      expect(bloc.state.error, const AppError.bottleNotFound('steam'));
      expect(bloc.state.deleted, isFalse);
      expect(bloc.state.isBusy, isFalse);
      expect(bloc.state.detail, _detail);
    },
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'opens a log',
    build: () {
      when(() => repository.logLines('/l/a.log'))
          .thenAnswer((_) async => right(const ['one', 'two']));
      return build();
    },
    act: (bloc) => bloc.add(const BottleDetailEvent.openLog('/l/a.log')),
    verify: (bloc) {
      expect(bloc.state.logPath, '/l/a.log');
      expect(bloc.state.logLines, ['one', 'two']);
    },
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'renaming reloads the bottle under its new name',
    build: () {
      when(() => repository.renameBottle('steam', 'games'))
          .thenAnswer((_) async => right(unit));
      when(() => repository.detail('games'))
          .thenAnswer((_) async => right(_detail.copyWith(name: 'games')));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc.add(const BottleDetailEvent.rename('games'));
    },
    wait: const Duration(milliseconds: 10),
    verify: (bloc) {
      verify(() => repository.renameBottle('steam', 'games')).called(1);
      expect(bloc.state.detail?.name, 'games');
      expect(bloc.state.renamedTo, 'games');
      expect(bloc.state.isBusy, isFalse);
    },
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'duplicating says the new bottle and keeps this one open on screen',
    build: () {
      when(() => repository.duplicateBottle('steam', 'steam-copy'))
          .thenAnswer((_) async => right(unit));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc.add(const BottleDetailEvent.duplicate('steam-copy'));
    },
    wait: const Duration(milliseconds: 10),
    verify: (bloc) {
      verify(() => repository.duplicateBottle('steam', 'steam-copy')).called(1);
      expect(bloc.state.duplicatedTo, 'steam-copy');
      expect(bloc.state.detail, _detail);
      expect(bloc.state.isBusy, isFalse);
    },
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'a failed duplicate says why and the bottle stays as it was',
    build: () {
      when(() => repository.duplicateBottle('steam', 'games'))
          .thenAnswer((_) async => left(const AppError.bottleExists('games')));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc.add(const BottleDetailEvent.duplicate('games'));
    },
    wait: const Duration(milliseconds: 10),
    verify: (bloc) {
      expect(bloc.state.error, const AppError.bottleExists('games'));
      expect(bloc.state.duplicatedTo, isNull);
      expect(bloc.state.detail, _detail);
      expect(bloc.state.isBusy, isFalse);
    },
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'a failed rename keeps the name and says why',
    build: () {
      when(() => repository.renameBottle('steam', 'games'))
          .thenAnswer((_) async => left(const AppError.bottleExists('games')));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc.add(const BottleDetailEvent.rename('games'));
    },
    wait: const Duration(milliseconds: 10),
    verify: (bloc) {
      expect(bloc.state.error, const AppError.bottleExists('games'));
      expect(bloc.state.renamedTo, isNull);
      expect(bloc.state.detail, _detail);
    },
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'the HUD of an application is saved and the detail reloads',
    build: () {
      when(() => repository.setHud('steam', 'a/a.exe', true))
          .thenAnswer((_) async => right(unit));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc.add(const BottleDetailEvent.setHud('a/a.exe', true));
    },
    wait: const Duration(milliseconds: 10),
    verify: (_) {
      verify(() => repository.setHud('steam', 'a/a.exe', true)).called(1);
      verify(() => repository.detail('steam')).called(2);
    },
  );

  blocTest<BottleDetailBloc, BottleDetailState>(
    'hiding an application from the library saves it and reloads',
    build: () {
      when(() => repository.setInLibrary('steam', 'a/a.exe', false))
          .thenAnswer((_) async => right(unit));
      return build();
    },
    act: (bloc) async {
      bloc.add(load);
      await bloc.stream.first;
      bloc.add(const BottleDetailEvent.setInLibrary('a/a.exe', false));
    },
    wait: const Duration(milliseconds: 10),
    verify: (_) {
      verify(() => repository.setInLibrary('steam', 'a/a.exe', false))
          .called(1);
      verify(() => repository.detail('steam')).called(2);
    },
  );

  group('Wine Mono (MA7)', () {
    blocTest<BottleDetailBloc, BottleDetailState>(
      'installing it reloads the bottle',
      build: () {
        when(() => repository.installMono('steam'))
            .thenAnswer((_) async => right(unit));
        return build();
      },
      act: (bloc) async {
        bloc.add(load);
        await bloc.stream.first;
        bloc.add(const BottleDetailEvent.installMono());
      },
      wait: const Duration(milliseconds: 10),
      verify: (bloc) {
        verify(() => repository.installMono('steam')).called(1);
        verify(() => repository.detail('steam')).called(2);
        expect(bloc.state.installingMono, isFalse);
        expect(bloc.state.isBusy, isFalse);
        expect(bloc.state.error, isNull);
      },
    );

    blocTest<BottleDetailBloc, BottleDetailState>(
      'a failure is kept, and the bottle is not reloaded',
      build: () {
        when(() => repository.installMono('steam')).thenAnswer(
          (_) async => left(
            const AppError.wineToolFailed(WineTool.mono, 1603, '/l/m.log'),
          ),
        );
        return build();
      },
      act: (bloc) async {
        bloc.add(load);
        await bloc.stream.first;
        bloc.add(const BottleDetailEvent.installMono());
      },
      wait: const Duration(milliseconds: 10),
      verify: (bloc) {
        verify(() => repository.detail('steam')).called(1);
        expect(bloc.state.installingMono, isFalse);
        expect(
          bloc.state.error,
          const AppError.wineToolFailed(WineTool.mono, 1603, '/l/m.log'),
        );
      },
    );
  });
}
