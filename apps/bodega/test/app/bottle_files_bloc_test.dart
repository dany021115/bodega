import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/bottle_files/bottle_files_bloc.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_file.dart';
import 'package:bodega/domain/entities/path_problem.dart';
import 'package:bodega/domain/repository/bottle_files_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class _MockFiles extends Mock implements BottleFilesRepository {}

const _drive = '/h/bottles/games/prefix/drive_c';

BottleFile _folder(String windowsPath) => BottleFile(
  name: windowsPath.split(r'\').last,
  kind: BottleFileKind.folder,
  path: '$_drive/${windowsPath.substring(3).replaceAll(r'\', '/')}',
  windowsPath: windowsPath,
);

BottleFile _exe(String windowsPath) => _folder(windowsPath).copyWith(
  kind: BottleFileKind.exe,
  key: windowsPath.substring(3).replaceAll(r'\', '/').toLowerCase(),
);

final _root = BottleFolder(
  windowsPath: r'C:\',
  entries: [_folder(r'C:\Program Files'), _exe(r'C:\setup.exe')],
);
final _game = BottleFolder(
  windowsPath: r'C:\Program Files\Game',
  entries: [_exe(r'C:\Program Files\Game\game.exe')],
);

void main() {
  late _MockFiles files;

  setUp(() {
    files = _MockFiles();
    when(() => files.appKeys('games'))
        .thenAnswer((_) async => right({'program files/game/game.exe'}));
    when(() => files.folder('games', r'C:\'))
        .thenAnswer((_) async => right(_root));
    when(() => files.folder('games', any()))
        .thenAnswer((_) async => right(_root));
    when(() => files.folder('games', r'C:\Program Files\Game'))
        .thenAnswer((_) async => right(_game));
  });

  /// The bottle's browser, loaded at `C:\`.
  Future<BottleFilesBloc> loaded() async {
    final bloc = BottleFilesBloc(files)
      ..add(const BottleFilesEvent.load('games'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    return bloc;
  }

  group('load', () {
    test(r"shows C:\ and knows the bottle's apps", () async {
      final bloc = await loaded();

      expect(bloc.state.bottle, 'games');
      expect(bloc.state.folder, r'C:\');
      expect(bloc.state.entries, _root.entries);
      expect(bloc.state.isLoading, isFalse);
      expect(bloc.state.appKeys, {'program files/game/game.exe'});
    });

    test('without the apps\' keys it still lists the folder', () async {
      when(
        () => files.appKeys('games'),
      ).thenAnswer((_) async => left(const AppError.corruptData('apps.json')));

      final bloc = await loaded();

      expect(bloc.state.entries, _root.entries);
      expect(bloc.state.appKeys, isEmpty);
      expect(bloc.state.error, isNull);
    });
  });

  group('open (BF7)', () {
    blocTest<BottleFilesBloc, BottleFilesState>(
      'a folder takes the path as the disk spells it',
      build: () => BottleFilesBloc(files),
      seed: () => const BottleFilesState(bottle: 'games', isLoading: false),
      act: (bloc) =>
          bloc.add(const BottleFilesEvent.open(r'c:\program files\game')),
      setUp: () =>
          when(() => files.folder('games', r'c:\program files\game'))
              .thenAnswer((_) async => right(_game)),
      expect: () => [
        const BottleFilesState(bottle: 'games'),
        BottleFilesState(
          bottle: 'games',
          isLoading: false,
          folder: r'C:\Program Files\Game',
          entries: _game.entries,
        ),
      ],
    );

    blocTest<BottleFilesBloc, BottleFilesState>(
      'one that fails keeps the folder shown, under the error',
      build: () => BottleFilesBloc(files),
      seed: () => BottleFilesState(
        bottle: 'games',
        isLoading: false,
        entries: _root.entries,
      ),
      setUp: () => when(() => files.folder('games', r'C:\Gone')).thenAnswer(
        (_) async =>
            left(const AppError.badPath(PathProblem.missing(r'C:\Gone'))),
      ),
      act: (bloc) => bloc.add(const BottleFilesEvent.open(r'C:\Gone')),
      skip: 1,
      expect: () => [
        BottleFilesState(
          bottle: 'games',
          isLoading: false,
          entries: _root.entries,
          error: const AppError.badPath(PathProblem.missing(r'C:\Gone')),
        ),
      ],
    );

    blocTest<BottleFilesBloc, BottleFilesState>(
      'opening a folder ends the search',
      build: () => BottleFilesBloc(files),
      seed: () => const BottleFilesState(
        bottle: 'games',
        isLoading: false,
        query: 'game',
        results: BottleFileSearch(),
      ),
      act: (bloc) =>
          bloc.add(const BottleFilesEvent.open(r'C:\Program Files\Game')),
      verify: (bloc) {
        expect(bloc.state.query, isEmpty);
        expect(bloc.state.results, isNull);
        expect(bloc.state.folder, r'C:\Program Files\Game');
      },
    );
  });

  group('up and the breadcrumb (BF7)', () {
    test('the breadcrumb goes from C: to the folder', () {
      const state = BottleFilesState(folder: r'C:\Program Files\Game\bin');

      expect(state.crumbs, [
        r'C:\',
        r'C:\Program Files',
        r'C:\Program Files\Game',
        r'C:\Program Files\Game\bin',
      ]);
      expect(state.parent, r'C:\Program Files\Game');
      expect(const BottleFilesState().crumbs, [r'C:\']);
      expect(const BottleFilesState().parent, isNull);
    });

    blocTest<BottleFilesBloc, BottleFilesState>(
      'up opens the folder above',
      build: () => BottleFilesBloc(files),
      seed: () => const BottleFilesState(
        bottle: 'games',
        isLoading: false,
        folder: r'C:\Program Files\Game\bin',
      ),
      act: (bloc) => bloc.add(const BottleFilesEvent.up()),
      verify: (_) =>
          verify(() => files.folder('games', r'C:\Program Files\Game')),
    );

    blocTest<BottleFilesBloc, BottleFilesState>(
      r'at C:\ up does nothing',
      build: () => BottleFilesBloc(files),
      seed: () => const BottleFilesState(bottle: 'games', isLoading: false),
      act: (bloc) => bloc.add(const BottleFilesEvent.up()),
      expect: () => <BottleFilesState>[],
      verify: (_) => verifyNever(() => files.folder(any(), any())),
    );
  });

  group('search (BF8)', () {
    const found = BottleFileSearch(files: [], capped: true);

    blocTest<BottleFilesBloc, BottleFilesState>(
      'searches the folder shown for the text, trimmed',
      build: () => BottleFilesBloc(files),
      seed: () => const BottleFilesState(
        bottle: 'games',
        isLoading: false,
        folder: r'C:\Program Files',
      ),
      setUp: () =>
          when(() => files.find('games', 'game', r'C:\Program Files'))
              .thenAnswer((_) async => right(found)),
      act: (bloc) => bloc.add(const BottleFilesEvent.search('  game ')),
      expect: () => [
        const BottleFilesState(
          bottle: 'games',
          isLoading: false,
          folder: r'C:\Program Files',
          query: 'game',
          isSearching: true,
        ),
        const BottleFilesState(
          bottle: 'games',
          isLoading: false,
          folder: r'C:\Program Files',
          query: 'game',
          results: found,
        ),
      ],
    );

    blocTest<BottleFilesBloc, BottleFilesState>(
      'empty text ends the search without searching',
      build: () => BottleFilesBloc(files),
      seed: () => const BottleFilesState(
        bottle: 'games',
        isLoading: false,
        query: 'game',
        results: found,
      ),
      act: (bloc) => bloc.add(const BottleFilesEvent.search('   ')),
      expect: () => [const BottleFilesState(bottle: 'games', isLoading: false)],
      verify: (_) => verifyNever(() => files.find(any(), any(), any())),
    );

    test(
      'a search that answers after a folder was opened is dropped',
      () async {
        final slow = Completer<Either<AppError, BottleFileSearch>>();
        when(() => files.find('games', 'game', r'C:\'))
            .thenAnswer((_) => slow.future);
        final bloc = await loaded();

        bloc.add(const BottleFilesEvent.search('game'));
        await Future<void>.delayed(Duration.zero);
        bloc.add(const BottleFilesEvent.open(r'C:\Program Files\Game'));
        await Future<void>.delayed(Duration.zero);
        slow.complete(right(found));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.folder, r'C:\Program Files\Game');
        expect(bloc.state.results, isNull);
        expect(bloc.state.isSearching, isFalse);
        expect(bloc.state.query, isEmpty);
      },
    );

    test('a search that answers after the text changed is dropped', () async {
      final first = Completer<Either<AppError, BottleFileSearch>>();
      const second = BottleFileSearch(files: []);
      when(() => files.find('games', 'ga', r'C:\'))
          .thenAnswer((_) => first.future);
      when(() => files.find('games', 'game', r'C:\'))
          .thenAnswer((_) async => right(second));
      final bloc = await loaded();

      bloc.add(const BottleFilesEvent.search('ga'));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const BottleFilesEvent.search('game'));
      await Future<void>.delayed(Duration.zero);
      first.complete(right(found));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.query, 'game');
      expect(bloc.state.results, second);
    });
  });

  test('a program is in the bottle by its key, a folder never (BF10)', () {
    const state = BottleFilesState(appKeys: {'program files/game/game.exe'});

    expect(state.inBottle(_exe(r'C:\Program Files\Game\game.exe')), isTrue);
    expect(state.inBottle(_exe(r'C:\setup.exe')), isFalse);
    expect(state.inBottle(_folder(r'C:\Program Files')), isFalse);
  });

  test("a program's folder is its Windows path's parent", () {
    expect(_exe(r'C:\a.exe').windowsFolder, r'C:\');
    expect(
      _exe(r'C:\Program Files\Game\game.exe').windowsFolder,
      r'C:\Program Files\Game',
    );
  });
}
