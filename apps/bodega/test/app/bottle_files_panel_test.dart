import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/add_app/add_app_bloc.dart';
import 'package:bodega/app/bloc/app_games/app_games_bloc.dart';
import 'package:bodega/app/bloc/bottle_detail/bottle_detail_bloc.dart';
import 'package:bodega/app/bloc/bottle_files/bottle_files_bloc.dart';
import 'package:bodega/app/bloc/catalog/catalog_bloc.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:bodega/app/bloc/gamepads/gamepads_bloc.dart';
import 'package:bodega/app/bloc/graphics/graphics_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/sections/sections_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/presentation/add_app/add_app_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/bottle_column.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:bodega/domain/entities/bottle_file.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockBottleDetail extends MockBloc<BottleDetailEvent, BottleDetailState>
    implements BottleDetailBloc {}

class _MockLibrary extends MockBloc<LibraryEvent, LibraryState>
    implements LibraryBloc {}

class _MockSetup extends MockBloc<SetupEvent, SetupState>
    implements SetupBloc {}

class _MockSections extends MockBloc<SectionsEvent, SectionsState>
    implements SectionsBloc {}

class _MockGraphics extends MockBloc<GraphicsEvent, GraphicsState>
    implements GraphicsBloc {}

class _MockGamepads extends MockBloc<GamepadsEvent, GamepadsState>
    implements GamepadsBloc {}

class _MockAppGames extends MockBloc<AppGamesEvent, AppGamesState>
    implements AppGamesBloc {}

class _MockDependencies extends MockBloc<DependenciesEvent, DependenciesState>
    implements DependenciesBloc {}

class _MockCatalog extends MockBloc<CatalogEvent, CatalogState>
    implements CatalogBloc {}

class _MockFiles extends MockBloc<BottleFilesEvent, BottleFilesState>
    implements BottleFilesBloc {}

class _MockAddApp extends MockBloc<AddAppEvent, AddAppState>
    implements AddAppBloc {}

const _game = BottleFile(
  name: 'Game.exe',
  kind: BottleFileKind.exe,
  path: '/h/bottles/games/prefix/drive_c/Program Files/Game/Game.exe',
  windowsPath: r'C:\Program Files\Game\Game.exe',
  key: 'program files/game/game.exe',
);

/// [bloc] with [state] and nothing after it.
B _quiet<B extends BlocBase<S>, S>(B bloc, S state) {
  whenListen(bloc, Stream<S>.empty(), initialState: state);
  return bloc;
}

void main() {
  final en = lookupAppL10n(const Locale('en'));
  late _MockFiles files;
  late _MockAddApp add;

  setUp(() {
    files = _quiet(
      _MockFiles(),
      const BottleFilesState(
        bottle: 'games',
        isLoading: false,
        folder: r'C:\Program Files\Game',
        entries: [_game],
      ),
    );
    add = _quiet(_MockAddApp(), const AddAppState(bottle: 'games'));
    getIt
      ..registerFactory<BottleFilesBloc>(() => files)
      ..registerFactory<AddAppBloc>(() => add);
  });

  tearDown(getIt.reset);

  /// The bottle's panel, with the app's blocs above the navigator, as
  /// `main.dart` and the bottle's page provide them.
  Future<void> pumpPanel(WidgetTester tester, {bool ready = true}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 3000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<BottleDetailBloc>.value(
            value: _quiet(_MockBottleDetail(), const BottleDetailState()),
          ),
          BlocProvider<LibraryBloc>.value(
            value: _quiet(_MockLibrary(), const LibraryState(isLoading: false)),
          ),
          BlocProvider<SetupBloc>.value(
            value: _quiet(_MockSetup(), const SetupState(isChecking: false)),
          ),
          BlocProvider<SectionsBloc>.value(
            value: _quiet(_MockSections(), const SectionsState()),
          ),
          BlocProvider<GraphicsBloc>.value(
            value: _quiet(_MockGraphics(), const GraphicsState()),
          ),
          BlocProvider<GamepadsBloc>.value(
            value: _quiet(
              _MockGamepads(),
              const GamepadsState(isLoading: false),
            ),
          ),
          BlocProvider<AppGamesBloc>.value(
            value: _quiet(
              _MockAppGames(),
              const AppGamesState(isLoading: false),
            ),
          ),
          BlocProvider<DependenciesBloc>.value(
            value: _quiet(_MockDependencies(), const DependenciesState()),
          ),
          BlocProvider<CatalogBloc>.value(
            value: _quiet(_MockCatalog(), const CatalogState(isLoading: false)),
          ),
        ],
        child: wrapApp(
          Scaffold(
            body: SingleChildScrollView(
              child: BottleColumn(
                detail: BottleDetail(
                  name: 'games',
                  ready: ready,
                  backend: 'auto',
                  sync: 'msync',
                ),
                isBusy: false,
                isOpen: false,
                hints: const [],
              ),
            ),
          ),
        ),
      ),
    );
  }

  ButtonStyleButton browse(WidgetTester tester) => tester.widget(
    find.ancestor(
      of: find.text(en.bottleFilesBrowse),
      matching: find.bySubtype<ButtonStyleButton>(),
    ),
  );

  testWidgets('"Browse files" sits with "C: drive", which stays, and works '
      'when the bottle is ready (BF6)', (tester) async {
    await pumpPanel(tester);
    expect(find.text(en.bottleDriveC), findsOneWidget);
    expect(browse(tester).onPressed, isNotNull);

    await pumpPanel(tester, ready: false);
    expect(browse(tester).onPressed, isNull);
  });

  testWidgets('"Add to bottle" goes on to the add-app dialog with the program '
      'chosen (BF9)', (tester) async {
    await pumpPanel(tester);

    await tester.tap(find.text(en.bottleFilesBrowse));
    await tester.pumpAndSettle();
    verify(() => files.add(const BottleFilesEvent.load('games')));
    expect(find.text(en.bottleFilesSubtitle), findsOneWidget);

    await tester.tap(find.text(en.bottleFilesAdd));
    await tester.pumpAndSettle();

    expect(find.byType(AddAppDialog), findsOneWidget);
    expect(find.text(en.bottleFilesSubtitle), findsNothing);
    verify(() => add.add(const AddAppEvent.load('games')));
    verify(() => add.add(AddAppEvent.exeChosen(_game.path)));
  });
}
