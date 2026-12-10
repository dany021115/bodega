import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/add_app/add_app_bloc.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/catalog/catalog_bloc.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/presentation/add_app/add_app_dialog.dart';
import 'package:bodega/app/shared/widgets/program_drop.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/bottle.dart';
import 'package:bodega/domain/entities/runtime_kind.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockAddApp extends MockBloc<AddAppEvent, AddAppState>
    implements AddAppBloc {}

class _MockBottles extends MockBloc<BottlesEvent, BottlesState>
    implements BottlesBloc {}

class _MockCatalog extends MockBloc<CatalogEvent, CatalogState>
    implements CatalogBloc {}

class _MockSetup extends MockBloc<SetupEvent, SetupState>
    implements SetupBloc {}

class _MockDependencies extends MockBloc<DependenciesEvent, DependenciesState>
    implements DependenciesBloc {}

class _MockLibrary extends MockBloc<LibraryEvent, LibraryState>
    implements LibraryBloc {}

LibraryBloc _library() {
  final library = _MockLibrary();
  whenListen(
    library,
    const Stream<LibraryState>.empty(),
    initialState: const LibraryState(),
  );
  return library;
}

const _steam = Bottle(name: 'steam', ready: true);
const _games = Bottle(name: 'games', ready: true, runtime: RuntimeKind.mach9);
const _broken = Bottle(name: 'broken', ready: false);

/// What the plugin's native side sends, so the test runs its Dart side too.
Future<void> _native(WidgetTester tester, String method, Object? args) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'desktop_drop',
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
      (_) {},
    );

Future<void> _drag(WidgetTester tester) async {
  await _native(tester, 'entered', <double>[100, 100]);
  await tester.pump();
}

Future<void> _drop(
  WidgetTester tester,
  List<String> paths, {
  bool folder = false,
}) async {
  await _drag(tester);
  await _native(tester, 'performOperation_macos', [
    for (final path in paths) {'path': path, 'isDirectory': folder},
  ]);
  await tester.pumpAndSettle();
}

void main() {
  final en = lookupAppL10n(const Locale('en'));
  late _MockAddApp addApp;
  late _MockBottles bottles;
  late _MockDependencies dependencies;

  setUpAll(() => registerFallbackValue(const AddAppEvent.submit()));

  setUp(() {
    addApp = _MockAddApp();
    whenListen(
      addApp,
      const Stream<AddAppState>.empty(),
      initialState: const AddAppState(bottle: 'steam'),
    );
    getIt.registerFactory<AddAppBloc>(() => addApp);
    bottles = _MockBottles();
    dependencies = _MockDependencies();
  });

  tearDown(getIt.reset);

  Future<void> pump(WidgetTester tester, List<Bottle> list) async {
    whenListen(
      bottles,
      const Stream<BottlesState>.empty(),
      initialState: BottlesState(isLoading: false, bottles: list),
    );
    final catalog = _MockCatalog();
    whenListen(
      catalog,
      const Stream<CatalogState>.empty(),
      initialState: const CatalogState(isLoading: false),
    );
    final setup = _MockSetup();
    whenListen(
      setup,
      const Stream<SetupState>.empty(),
      initialState: const SetupState(),
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<BottlesBloc>.value(value: bottles),
          BlocProvider<CatalogBloc>.value(value: catalog),
          BlocProvider<SetupBloc>.value(value: setup),
          BlocProvider<DependenciesBloc>.value(value: dependencies),
          BlocProvider<LibraryBloc>(create: (_) => _library()),
        ],
        child: wrapApp(
          const ProgramDrop(child: Scaffold(body: SizedBox.expand())),
        ),
      ),
    );
  }

  void chosen(String exe) {
    verify(() => addApp.add(AddAppEvent.exeChosen(exe))).called(1);
    verify(() => addApp.add(const AddAppEvent.installerToggled(true)))
        .called(1);
  }

  testWidgets('with one bottle it opens the add dialog, as an installer', (
    tester,
  ) async {
    await pump(tester, [_steam, _broken]);
    await _drop(tester, ['/Users/me/Downloads/Setup.EXE']);

    expect(find.byType(AddAppDialog), findsOneWidget);
    verify(() => addApp.add(const AddAppEvent.load('steam'))).called(1);
    chosen('/Users/me/Downloads/Setup.EXE');
  });

  testWidgets('with several bottles it asks which one, ready ones only', (
    tester,
  ) async {
    await pump(tester, [_steam, _games, _broken]);
    await _drop(tester, ['/tmp/readme.txt', '/tmp/setup.exe']);

    expect(find.text(en.dropChooseBottle('setup.exe')), findsOneWidget);
    expect(find.text('broken'), findsNothing);
    // VoiceOver: a button, not static text.
    expect(
      tester.getSemantics(find.text('games')),
      isSemantics(label: 'games', isButton: true, hasTapAction: true),
    );
    expect(find.byType(AddAppDialog), findsNothing);

    await tester.tap(find.text('games'));
    await tester.pumpAndSettle();

    verify(() => addApp.add(const AddAppEvent.load('games'))).called(1);
    chosen('/tmp/setup.exe');
    expect(
      tester.widget<AddAppDialog>(find.byType(AddAppDialog)).native,
      isTrue,
    );
  });

  testWidgets('what it adds is offered its dependencies', (tester) async {
    final states = StreamController<AddAppState>.broadcast();
    addTearDown(states.close);
    whenListen(
      addApp,
      states.stream,
      initialState: const AddAppState(bottle: 'steam'),
    );
    await pump(tester, [_steam]);
    await _drop(tester, ['/tmp/setup.exe']);

    states.add(
      const AddAppState(
        bottle: 'steam',
        step: AddAppStep.done,
        title: 'Game',
        addedKey: 'game.exe',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    verify(
      () =>
          dependencies.add(const DependenciesEvent.offer('steam', 'game.exe')),
    ).called(1);
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  testWidgets('cancelling the question adds nothing', (tester) async {
    await pump(tester, [_steam, _games]);
    await _drop(tester, ['/tmp/setup.exe']);
    await tester.tap(find.text(en.commonCancel));
    await tester.pumpAndSettle();

    expect(find.byType(AddAppDialog), findsNothing);
    verifyNever(() => addApp.add(any()));
  });

  testWidgets('what is not a program is said so', (tester) async {
    await pump(tester, [_steam]);
    await _drop(tester, ['/tmp/photo.png']);

    expect(find.text(en.dropNotAProgram), findsOneWidget);
    expect(find.byType(AddAppDialog), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  testWidgets('a folder named like a program is not one', (tester) async {
    await pump(tester, [_steam]);
    await _drop(tester, ['/tmp/folder.exe'], folder: true);

    expect(find.text(en.dropNotAProgram), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  testWidgets('without a ready bottle it says to create one', (tester) async {
    await pump(tester, [_broken]);
    await _drop(tester, ['/tmp/setup.exe']);

    expect(find.text(en.dropNoBottle), findsOneWidget);
    expect(find.byType(AddAppDialog), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  testWidgets('while dragging it says what a drop does', (tester) async {
    await pump(tester, [_steam]);
    expect(find.text(en.dropHint), findsNothing);

    await _drag(tester);
    expect(find.text(en.dropHint), findsOneWidget);

    await _native(tester, 'exited', null);
    await tester.pump();
    expect(find.text(en.dropHint), findsNothing);
  });

  testWidgets('over a dialog a drop does nothing', (tester) async {
    await pump(tester, [_steam, _games]);
    await _drop(tester, ['/tmp/setup.exe']);

    await _drag(tester);
    expect(find.text(en.dropHint), findsNothing);
    await _native(tester, 'performOperation_macos', [
      {'path': '/tmp/other.exe', 'isDirectory': false},
    ]);
    await tester.pumpAndSettle();

    expect(find.text(en.dropChooseBottle('setup.exe')), findsOneWidget);
    expect(find.text(en.dropChooseBottle('other.exe')), findsNothing);
  });
}
