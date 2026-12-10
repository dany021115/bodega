import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/bottle_files/bottle_files_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/presentation/bottle_files/bottle_files_dialog.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/widgets/copy_details_button.dart';
import 'package:bodega/app/shared/widgets/gradient_button.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/bottle_file.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';
import '../support/semantics.dart';

class _MockFiles extends MockBloc<BottleFilesEvent, BottleFilesState>
    implements BottleFilesBloc {}

class _MockLibrary extends MockBloc<LibraryEvent, LibraryState>
    implements LibraryBloc {}

const _drive = '/h/bottles/games/prefix/drive_c';

BottleFile _entry(String windowsPath, BottleFileKind kind) => BottleFile(
  name: windowsPath.split(r'\').last,
  kind: kind,
  path: '$_drive/${windowsPath.substring(3).replaceAll(r'\', '/')}',
  windowsPath: windowsPath,
  key: kind == BottleFileKind.exe
      ? windowsPath.substring(3).replaceAll(r'\', '/').toLowerCase()
      : '',
);

final _data = _entry(r'C:\Program Files\Game\Data', BottleFileKind.folder);
final _saves = _entry(r'C:\Program Files\Game\Saves', BottleFileKind.link);
final _game = _entry(r'C:\Program Files\Game\Game.exe', BottleFileKind.exe);
final _setup = _entry(r'C:\Program Files\Game\setup.exe', BottleFileKind.exe);

/// `C:\Program Files\Game`, with Setup already one of the bottle's apps.
final _folder = BottleFilesState(
  bottle: 'games',
  isLoading: false,
  folder: r'C:\Program Files\Game',
  entries: [_data, _saves, _game, _setup],
  appKeys: {_setup.key},
);

void main() {
  final en = lookupAppL10n(const Locale('en'));
  late _MockFiles files;
  late _MockLibrary library;

  setUpAll(() {
    registerFallbackValue(const BottleFilesEvent.up());
    registerFallbackValue(const LibraryEvent.load());
  });

  setUp(() {
    files = _MockFiles();
    library = _MockLibrary();
    whenListen(
      library,
      const Stream<LibraryState>.empty(),
      initialState: const LibraryState(),
    );
    getIt.registerFactory<BottleFilesBloc>(() => files);
  });

  tearDown(getIt.reset);

  /// What the dialog returned once closed, and whether it closed.
  late BottleFile? returned;
  late bool closed;

  /// Opens the browser as the app does, showing [state].
  Future<void> open(
    WidgetTester tester,
    BottleFilesState state, {
    BottleFilesMode mode = BottleFilesMode.browse,
    Locale locale = const Locale('en'),
  }) async {
    whenListen(
      files,
      const Stream<BottleFilesState>.empty(),
      initialState: state,
    );
    returned = null;
    closed = false;
    await tester.pumpWidget(
      BlocProvider<LibraryBloc>.value(
        value: library,
        child: wrapApp(
          locale: locale,
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  returned = await showBottleFilesDialog(
                    context,
                    bottle: 'games',
                    mode: mode,
                  );
                  closed = true;
                },
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }

  /// The main button of [name]'s row, whatever it says.
  GradientButton mainButton(WidgetTester tester, String name) =>
      tester.widget<GradientButton>(
        find.descendant(
          of: find.ancestor(of: find.text(name), matching: find.byType(Row)),
          matching: find.byType(GradientButton),
        ),
      );

  group('from the bottle panel (BF9)', () {
    testWidgets('"Add to bottle" closes it and gives the program', (
      tester,
    ) async {
      await open(tester, _folder);

      expect(mainButton(tester, 'Game.exe').label, en.bottleFilesAdd);
      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Game.exe'),
            matching: find.byType(Row),
          ),
          matching: find.text(en.bottleFilesAdd),
        ),
      );
      await tester.pumpAndSettle();

      expect(closed, isTrue);
      expect(returned, _game);
    });

    testWidgets('"Open" runs it once, as "Run .exe" does, and closes', (
      tester,
    ) async {
      await open(tester, _folder);

      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Game.exe'),
            matching: find.byType(Row),
          ),
          matching: find.text(en.commonOpen),
        ),
      );
      await tester.pumpAndSettle();

      verify(() => library.add(LibraryEvent.run('games', _game.path)));
      expect(closed, isTrue);
      expect(returned, isNull);
    });

    testWidgets('a program already in the bottle is marked, and cannot be '
        'added again (BF10)', (tester) async {
      await open(tester, _folder);

      expect(find.text(en.bottleFilesInBottle), findsOneWidget);
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('setup.exe'),
            matching: find.byType(Row),
          ),
          matching: find.text(en.bottleFilesInBottle),
        ),
        findsOneWidget,
      );
      expect(mainButton(tester, 'setup.exe').onPressed, isNull);
      expect(mainButton(tester, 'Game.exe').onPressed, isNotNull);
    });
  });

  group('from the add-app dialog (BF11)', () {
    testWidgets('a program has only "Choose", which gives it back', (
      tester,
    ) async {
      await open(tester, _folder, mode: BottleFilesMode.pick);

      expect(find.text(en.bottleFilesAdd), findsNothing);
      expect(find.text(en.commonOpen), findsNothing);
      expect(mainButton(tester, 'Game.exe').label, en.bottleFilesChoose);
      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.text('Game.exe'),
            matching: find.byType(Row),
          ),
          matching: find.text(en.bottleFilesChoose),
        ),
      );
      await tester.pumpAndSettle();

      expect(returned, _game);
    });

    testWidgets('one already in the bottle is marked but can be chosen', (
      tester,
    ) async {
      await open(tester, _folder, mode: BottleFilesMode.pick);

      expect(find.text(en.bottleFilesInBottle), findsOneWidget);
      expect(mainButton(tester, 'setup.exe').onPressed, isNotNull);
    });
  });

  group('folders and links (BF3, BF7)', () {
    testWidgets('a folder that cannot be listed shows the error, with its '
        'details to copy, over the folder shown', (tester) async {
      const error = AppError.unexpectedLink(
        r'C:\users\q\Documents',
        detail: r'a link in C:\users\q\Documents leads outside the bottle',
      );
      await open(tester, _folder.copyWith(error: error));

      expect(find.text(error.localized(en)), findsOneWidget);
      expect(find.byType(CopyDetailsButton), findsOneWidget);
      expect(find.text('Game.exe'), findsOneWidget);
    });

    testWidgets('a folder opens with a click', (tester) async {
      await open(tester, _folder);

      await tester.tap(find.text('Data'));
      await tester.pump();

      verify(() => files.add(BottleFilesEvent.open(_data.windowsPath)));
    });

    testWidgets('a link says it is a folder of the computer, and does '
        'nothing', (tester) async {
      await open(tester, _folder);

      expect(find.text(en.bottleFilesLinkNote), findsOneWidget);
      await tester.tap(find.text('Saves'));
      await tester.pump();

      verifyNever(() => files.add(any(that: isA<BottleFilesOpenEvent>())));
      final saves = tester.getSemantics(find.text('Saves'));
      expect(saves.getSemanticsData().flagsCollection.isButton, isFalse);
      expect(saves.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    });

    testWidgets('each part of the breadcrumb opens its folder', (tester) async {
      await open(tester, _folder);

      await tester.tap(find.widgetWithText(TextButton, 'C:'));
      await tester.tap(find.widgetWithText(TextButton, 'Program Files'));
      await tester.pump();

      verify(() => files.add(const BottleFilesEvent.open(r'C:\')));
      verify(() => files.add(const BottleFilesEvent.open(r'C:\Program Files')));
    });

    testWidgets('up is named, and opens the folder above', (tester) async {
      await open(tester, _folder);

      final up = find.widgetWithIcon(IconButton, Icons.arrow_upward_rounded);
      expect(tester.widget<IconButton>(up).tooltip, en.bottleFilesUp);
      expect(
        tester
            .widget<Icon>(find.byIcon(Icons.arrow_upward_rounded))
            .semanticLabel,
        en.bottleFilesUp,
      );
      await tester.tap(up);
      await tester.pump();
      verify(() => files.add(const BottleFilesEvent.up()));
    });

    testWidgets(r'up is off at C:\', (tester) async {
      await open(
        tester,
        const BottleFilesState(bottle: 'games', isLoading: false),
      );

      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.arrow_upward_rounded),
            )
            .onPressed,
        isNull,
      );
    });
  });

  group('search (BF8)', () {
    testWidgets('Enter searches what the field holds', (tester) async {
      await open(tester, _folder);

      await tester.enterText(find.byType(TextField), 'game');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      verify(() => files.add(const BottleFilesEvent.search('game')));
    });

    testWidgets('typing alone does not search, emptying the field ends it', (
      tester,
    ) async {
      await open(tester, _folder);

      await tester.enterText(find.byType(TextField), 'ga');
      await tester.pump();
      verifyNever(() => files.add(any(that: isA<BottleFilesSearchEvent>())));

      await tester.enterText(find.byType(TextField), '');
      await tester.pump();
      verify(() => files.add(const BottleFilesEvent.search('')));
    });

    testWidgets('each result shows its folder, and a capped search says so', (
      tester,
    ) async {
      final deep = _entry(
        r'C:\Program Files\Game\bin\game.exe',
        BottleFileKind.exe,
      );
      await open(
        tester,
        _folder.copyWith(
          query: 'game',
          results: BottleFileSearch(files: [_game, deep], capped: true),
        ),
      );

      expect(find.text(r'C:\Program Files\Game'), findsOneWidget);
      expect(find.text(r'C:\Program Files\Game\bin'), findsOneWidget);
      expect(find.text(en.bottleFilesCapped(200)), findsOneWidget);
      // The folder's own list is not shown under a search.
      expect(find.text('Data'), findsNothing);
    });

    testWidgets('a search that found nothing says so', (tester) async {
      await open(
        tester,
        _folder.copyWith(query: 'zzz', results: const BottleFileSearch()),
      );

      expect(
        find.text(en.bottleFilesNoResults(r'C:\Program Files\Game', 'zzz')),
        findsOneWidget,
      );
    });
  });

  /// The dialog itself, without its route, as `add_app_dialog_test` does.
  Future<void> pumpDialog(
    WidgetTester tester,
    BottleFilesState state, {
    required BottleFilesMode mode,
    required Locale locale,
  }) async {
    whenListen(
      files,
      const Stream<BottleFilesState>.empty(),
      initialState: state,
    );
    await tester.pumpWidget(
      wrapApp(
        locale: locale,
        BlocProvider<BottleFilesBloc>.value(
          value: files,
          child: Scaffold(body: BottleFilesDialog(mode: mode)),
        ),
      ),
    );
    await tester.pump();
  }

  for (final locale in const [Locale('en'), Locale('es')]) {
    testWidgets('fits the smallest window with long names, every control '
        'named (${locale.languageCode})', (tester) async {
      tester.view.physicalSize = const Size(720, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      final long = 'A program with a name far too long for the row ' * 3;
      const deep =
          r'C:\Program Files (x86)\A publisher with a long name\A game with a '
          r'long name\binaries\win64\shipping';

      await pumpDialog(
        tester,
        _folder.copyWith(
          bottle: 'A bottle with a name that is far too long for the header',
          folder: deep,
          entries: [
            _data,
            _saves,
            _game.copyWith(name: '$long.exe'),
            _setup.copyWith(name: '$long setup.exe'),
          ],
        ),
        mode: BottleFilesMode.browse,
        locale: locale,
      );
      expect(tester.takeException(), isNull);
      expectNamedTapTargets(tester, 'browse ${locale.languageCode}');

      await pumpDialog(
        tester,
        _folder.copyWith(
          folder: deep,
          query: 'game',
          results: BottleFileSearch(
            files: [
              _game.copyWith(name: '$long.exe', windowsPath: '$deep\\x.exe'),
            ],
            capped: true,
          ),
        ),
        mode: BottleFilesMode.pick,
        locale: locale,
      );
      expect(tester.takeException(), isNull);
      expectNamedTapTargets(tester, 'pick ${locale.languageCode}');
      semantics.dispose();
    });
  }
}
