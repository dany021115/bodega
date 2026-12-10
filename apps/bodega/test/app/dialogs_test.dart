import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/add_app/add_app_bloc.dart';
import 'package:bodega/app/bloc/catalog/catalog_bloc.dart';
import 'package:bodega/app/bloc/edit_app/edit_app_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/run_options/run_options_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/presentation/add_app/add_app_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/bottle_env_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/rename_bottle_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/report_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/run_options_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/windows_user_dialog.dart';
import 'package:bodega/app/presentation/library/widgets/edit_app_dialog.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/app_changes.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/repository/bottle_repository.dart';
import 'package:bodega/domain/repository/library_repository.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockAddApp extends MockBloc<AddAppEvent, AddAppState>
    implements AddAppBloc {}

class _MockCatalog extends MockBloc<CatalogEvent, CatalogState>
    implements CatalogBloc {}

class _MockLibrary extends MockBloc<LibraryEvent, LibraryState>
    implements LibraryBloc {}

class _MockSetup extends MockBloc<SetupEvent, SetupState>
    implements SetupBloc {}

class _MockBottles extends Mock implements BottleRepository {}

class _MockLibraryRepository extends Mock implements LibraryRepository {}

const _app = LibraryApp(
  bottle: 'games',
  key: 'g/setup.exe',
  id: 'custom',
  title: 'Mine',
  ownTitle: 'setup',
);

void main() {
  final en = lookupAppL10n(const Locale('en'));
  late _MockBottles bottles;
  late _MockAddApp addApp;
  late _MockLibraryRepository launches;

  setUpAll(() => registerFallbackValue(const AppChanges(title: '')));

  setUp(() {
    bottles = _MockBottles();
    launches = _MockLibraryRepository();
    addApp = _MockAddApp();
    getIt
      ..registerFactory<EditAppBloc>(() => EditAppBloc(bottles))
      ..registerFactory<RunOptionsBloc>(() => RunOptionsBloc(launches))
      ..registerFactory<AddAppBloc>(() => addApp);
  });

  tearDown(getIt.reset);

  /// An installer's spinner never settles: a dialog's own animation ends well
  /// within a second.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  /// Opens a dialog as the app does, and gives what it returned once closed.
  Future<List<Object?>> open(
    WidgetTester tester,
    Future<Object?> Function(BuildContext context) show,
  ) async {
    final results = <Object?>[];
    final library = _MockLibrary();
    whenListen(
      library,
      const Stream<LibraryState>.empty(),
      initialState: const LibraryState(),
    );
    final setup = _MockSetup();
    whenListen(
      setup,
      const Stream<SetupState>.empty(),
      initialState: const SetupState(),
    );
    final catalog = _MockCatalog();
    whenListen(
      catalog,
      const Stream<CatalogState>.empty(),
      initialState: const CatalogState(isLoading: false),
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<LibraryBloc>.value(value: library),
          BlocProvider<SetupBloc>.value(value: setup),
          BlocProvider<CatalogBloc>.value(value: catalog),
        ],
        child: wrapApp(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async => results.add(await show(context)),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await settle(tester);
    return results;
  }

  Future<void> escape(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
  }

  group('a dialog with typed text (KA10)', () {
    final dialogs = <String, Future<Object?> Function(BuildContext)>{
      'Edit app': (context) async {
        await showEditApp(context, _app);
        return null;
      },
      'Run with options': (context) async {
        await showRunOptions(
          context,
          bottle: 'games',
          backends: const ['wine'],
          program: 'C:/g.exe',
        );
        return null;
      },
      'Bottle variables': (context) =>
          showBottleEnvDialog(context, const {'A': '1'}),
      'Report': (context) => showReportDialog(context, 'Blur'),
      'Rename bottle': (context) => showRenameBottleDialog(context, 'games'),
      'Duplicate bottle': (context) =>
          showDuplicateBottleDialog(context, 'games'),
      'Windows user': (context) => showWindowsUserDialog(
        context,
        current: 'me',
        macUser: 'quasar',
        problem: (_) => null,
      ),
    };

    for (final MapEntry(key: name, value: show) in dialogs.entries) {
      Future<String> type(WidgetTester tester) async {
        final field = find.byType(TextField).first;
        final text = '${tester.widget<TextField>(field).controller!.text}x';
        await tester.enterText(field, text);
        await settle(tester);
        return text;
      }

      testWidgets('$name asks before dropping what was typed', (tester) async {
        final results = await open(tester, show);
        final typed = await type(tester);
        await escape(tester);
        expect(find.text(en.discardTitle), findsOneWidget);

        await tester.tap(find.text(en.discardKeep));
        await settle(tester);
        expect(results, isEmpty);
        expect(
          tester
              .widget<TextField>(find.byType(TextField).first)
              .controller!
              .text,
          typed,
        );

        // A click outside asks the same; Escape on the question keeps editing.
        await tester.tapAt(const Offset(5, 5));
        await settle(tester);
        expect(find.text(en.discardTitle), findsOneWidget);
        await escape(tester);
        expect(find.text(en.discardTitle), findsNothing);
        expect(results, isEmpty);

        await escape(tester);
        await tester.tap(find.text(en.discardConfirm));
        await settle(tester);
        expect(results, [null]);
        expect(find.byType(AlertDialog), findsNothing);
        verifyZeroInteractions(bottles);
        verifyZeroInteractions(launches);
      });

      testWidgets('$name closes at once with nothing changed', (tester) async {
        final results = await open(tester, show);
        await escape(tester);
        expect(find.text(en.discardTitle), findsNothing);
        expect(results, [null]);

        // Typed and typed back is nothing changed.
        final again = await open(tester, show);
        final field = find.byType(TextField).first;
        final before = tester.widget<TextField>(field).controller!.text;
        await type(tester);
        await tester.enterText(field, before);
        await settle(tester);
        await escape(tester);
        expect(find.text(en.discardTitle), findsNothing);
        expect(again, [null]);
      });

      testWidgets('$name: Cancel never asks', (tester) async {
        final results = await open(tester, show);
        await type(tester);
        await tester.tap(find.text(en.commonCancel));
        await settle(tester);
        expect(find.text(en.discardTitle), findsNothing);
        expect(results, [null]);
        verifyZeroInteractions(bottles);
        verifyZeroInteractions(launches);
      });
    }
  });

  group('Add app (KA8)', () {
    Future<List<Object?>> openAddApp(WidgetTester tester, AddAppStep step) {
      whenListen(
        addApp,
        const Stream<AddAppState>.empty(),
        initialState: AddAppState(bottle: 'games', step: step),
      );
      return open(
        tester,
        (context) => showAddAppDialog(context, bottle: 'games', native: false),
      );
    }

    for (final MapEntry(key: how, value: close) in {
      'Escape': escape,
      'a click outside': (WidgetTester tester) async {
        await tester.tapAt(const Offset(5, 5));
        await settle(tester);
      },
    }.entries) {
      testWidgets('$how closes it with nothing installing', (tester) async {
        final results = await openAddApp(tester, AddAppStep.form);
        expect(find.byType(AddAppDialog), findsOneWidget);
        await close(tester);
        expect(find.byType(AddAppDialog), findsNothing);
        expect(results, [null]);
      });

      testWidgets('$how leaves it open while an installer runs', (
        tester,
      ) async {
        final results = await openAddApp(tester, AddAppStep.installing);
        await close(tester);
        expect(find.byType(AddAppDialog), findsOneWidget);
        expect(results, isEmpty);
      });
    }
  });
}
