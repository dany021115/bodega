import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/add_app/add_app_bloc.dart';
import 'package:bodega/app/bloc/bottle_files/bottle_files_bloc.dart';
import 'package:bodega/app/bloc/catalog/catalog_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/presentation/add_app/add_app_dialog.dart';
import 'package:bodega/app/shared/widgets/gradient_button.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/bottle_file.dart';
import 'package:bodega/domain/repository/add_app_repository.dart';
import 'package:bodega/domain/repository/bottle_repository.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockAddApp extends MockBloc<AddAppEvent, AddAppState>
    implements AddAppBloc {}

class _MockFiles extends MockBloc<BottleFilesEvent, BottleFilesState>
    implements BottleFilesBloc {}

class _MockCatalog extends MockBloc<CatalogEvent, CatalogState>
    implements CatalogBloc {}

class _MockSetup extends MockBloc<SetupEvent, SetupState>
    implements SetupBloc {}

class _MockAddAppRepository extends Mock implements AddAppRepository {}

class _MockBottles extends Mock implements BottleRepository {}

const _game = BottleFile(
  name: 'Game.exe',
  kind: BottleFileKind.exe,
  path: '/h/bottles/games/prefix/drive_c/Program Files/Game/Game.exe',
  windowsPath: r'C:\Program Files\Game\Game.exe',
  key: 'program files/game/game.exe',
);

void main() {
  final en = lookupAppL10n(const Locale('en'));
  late _MockFiles files;
  late _MockCatalog catalog;
  late _MockSetup setup;

  setUpAll(() => registerFallbackValue(const AddAppEvent.submit()));

  setUp(() {
    files = _MockFiles();
    whenListen(
      files,
      const Stream<BottleFilesState>.empty(),
      initialState: const BottleFilesState(
        bottle: 'games',
        isLoading: false,
        folder: r'C:\Program Files\Game',
        entries: [_game],
        // Chosen all the same: the add flow says when it is already there.
        appKeys: {'program files/game/game.exe'},
      ),
    );
    getIt.registerFactory<BottleFilesBloc>(() => files);
    catalog = _MockCatalog();
    whenListen(
      catalog,
      const Stream<CatalogState>.empty(),
      initialState: const CatalogState(isLoading: false),
    );
    setup = _MockSetup();
    whenListen(
      setup,
      const Stream<SetupState>.empty(),
      initialState: const SetupState(),
    );
  });

  tearDown(getIt.reset);

  /// The app's blocs above the navigator, as `main.dart` provides them.
  Widget app(Widget home) => MultiBlocProvider(
    providers: [
      BlocProvider<CatalogBloc>.value(value: catalog),
      BlocProvider<SetupBloc>.value(value: setup),
    ],
    child: wrapApp(home),
  );

  Future<_MockAddApp> pumpAdd(WidgetTester tester, AddAppState state) async {
    final add = _MockAddApp();
    whenListen(add, const Stream<AddAppState>.empty(), initialState: state);
    await tester.pumpWidget(
      app(
        BlocProvider<AddAppBloc>.value(
          value: add,
          child: const Scaffold(body: AddAppDialog(native: false)),
        ),
      ),
    );
    return add;
  }

  /// "Choose" on Game.exe in the bottle's browser.
  Future<void> chooseGame(WidgetTester tester) async {
    await tester.pumpAndSettle();
    expect(find.text(en.bottleFilesPickSubtitle), findsOneWidget);
    await tester.tap(find.text(en.bottleFilesChoose));
    await tester.pumpAndSettle();
  }

  testWidgets('"Choose from the bottle…" feeds the dialog what the file picker '
      'would (BF11)', (tester) async {
    final add = await pumpAdd(tester, const AddAppState(bottle: 'games'));

    expect(find.text(en.addAppChooseExe), findsOneWidget);
    await tester.tap(find.text(en.bottleFilesChooseFromBottle));
    await chooseGame(tester);

    verify(() => files.add(const BottleFilesEvent.load('games')));
    verify(() => add.add(AddAppEvent.exeChosen(_game.path)));
    verifyNever(() => add.add(any(that: isA<AddAppInstalledChosenEvent>())));
  });

  testWidgets('after an installer, "Choose the program…" opens the bottle, and '
      '"Choose .exe" stays (BF11)', (tester) async {
    final add = await pumpAdd(
      tester,
      const AddAppState(bottle: 'games', step: AddAppStep.pickInstalled),
    );

    expect(find.text(en.addAppChooseExe), findsOneWidget);
    await tester.tap(find.text(en.addAppChooseProgram));
    await chooseGame(tester);

    verify(() => add.add(AddAppEvent.installedChosen(_game.path)));
    verifyNever(() => add.add(any(that: isA<AddAppExeChosenEvent>())));
  });

  testWidgets('opened with a program from the bottle, it comes chosen, titled '
      'after it and still editable (BF9)', (tester) async {
    final repository = _MockAddAppRepository();
    when(() => repository.isArm64Program(any())).thenReturn(false);
    getIt.registerFactory<AddAppBloc>(
      () => AddAppBloc(repository, _MockBottles()),
    );
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showAddAppDialog(
                context,
                bottle: 'games',
                native: false,
                exe: _game.path,
              ),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.text('Game.exe'), findsOneWidget);
    final title = tester.widget<TextField>(
      find.widgetWithText(TextField, en.addAppTitleField),
    );
    expect(title.controller!.text, 'Game');
    // Ready to add, as with a picked file: a program and a title.
    expect(
      tester
          .widget<GradientButton>(
            find.widgetWithText(GradientButton, en.addAppAdd),
          )
          .onPressed,
      isNotNull,
    );
  });
}
