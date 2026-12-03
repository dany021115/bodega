import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/edit_app/edit_app_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/presentation/library/widgets/edit_app_dialog.dart';
import 'package:bodega/app/shared/text/backend_text.dart';
import 'package:bodega/app/shared/widgets/app_icon.dart';
import 'package:bodega/domain/entities/app_changes.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/repository/bottle_repository.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockBottles extends Mock implements BottleRepository {}

class _MockLibrary extends MockBloc<LibraryEvent, LibraryState>
    implements LibraryBloc {}

const _app = LibraryApp(
  bottle: 'games',
  key: 'g/setup.exe',
  id: 'custom',
  title: 'Mine',
  ownTitle: 'setup',
  editableArgs: ['-a'],
  ownArgs: ['-own'],
  env: {'A': '1'},
  iconPath: '/nowhere/edit-1.png',
  customIcon: true,
);

void main() {
  final en = lookupAppL10n(const Locale('en'));
  late _MockBottles repository;
  late _MockLibrary library;
  late EditAppBloc bloc;

  setUpAll(() {
    registerFallbackValue(const AppChanges(title: ''));
    registerFallbackValue(const LibraryEvent.load());
  });

  setUp(() {
    repository = _MockBottles();
    library = _MockLibrary();
    when(() => repository.editApp(any(), any(), any()))
        .thenAnswer((_) async => right(unit));
  });

  Future<void> pump(
    WidgetTester tester, {
    double width = 1100,
    LibraryApp app = _app,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 700);
    addTearDown(tester.view.reset);
    bloc = EditAppBloc(repository)..add(EditAppEvent.start(app));
    await tester.pumpWidget(
      wrapApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => MultiBlocProvider(
                providers: [
                  BlocProvider<LibraryBloc>.value(value: library),
                  BlocProvider<EditAppBloc>.value(value: bloc),
                ],
                child: const EditAppDialog(),
              ),
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }

  Finder field(String name) => find.byKey(ValueKey('edit $name'));
  String text(WidgetTester tester, String name) =>
      tester.widget<TextField>(field(name)).controller!.text;

  testWidgets('shows what the app has, and fits a narrow window', (
    tester,
  ) async {
    await pump(tester, width: 420);
    expect(tester.takeException(), isNull);
    expect(text(tester, 'name'), 'Mine');
    expect(text(tester, 'args'), '-a');
    expect(text(tester, 'env'), 'A=1');
    // PW3: what Graphics is, under its picker.
    expect(find.text(en.graphicsExplained), findsOneWidget);
  });

  // F-26: "-windowed" looked like a saved value.
  testWidgets('empty arguments show an example, lighter than a value', (
    tester,
  ) async {
    await pump(tester, app: _app.copyWith(args: const []));
    final en = lookupAppL10n(const Locale('en'));
    final hint = tester.widget<Text>(find.text(en.editAppArgsHint));
    final value = tester.widget<TextField>(
      find.byKey(const ValueKey('edit name')),
    );
    expect(hint.style!.color!.a, lessThan(0.5));
    expect(
      value.style!.color ?? const Color(0xFFFFFFFF),
      isNot(hint.style!.color),
    );
  });

  testWidgets('saves what was typed, reloads the library and closes', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(field('name'), 'Black Ops 2');
    await tester.enterText(field('args'), '-w 1');
    await tester.enterText(field('env'), 'B=2');
    await tester.tap(find.text(en.commonSave));
    await tester.pumpAndSettle();
    verify(
      () => repository.editApp(
        'games',
        'g/setup.exe',
        const AppChanges(
          title: 'Black Ops 2',
          args: ['-w', '1'],
          env: {'B': '2'},
        ),
      ),
    ).called(1);
    verify(() => library.add(const LibraryEvent.load())).called(1);
    expect(find.byType(EditAppDialog), findsNothing);
  });

  testWidgets('cancel saves nothing', (tester) async {
    await pump(tester);
    await tester.enterText(field('name'), 'Other');
    await tester.tap(find.text(en.commonCancel));
    await tester.pumpAndSettle();
    verifyNever(() => repository.editApp(any(), any(), any()));
    verifyNever(() => library.add(any()));
    expect(find.byType(EditAppDialog), findsNothing);
  });

  testWidgets('restore defaults fills the fields', (tester) async {
    await pump(tester);
    await tester.tap(find.text(en.editAppRestore));
    await tester.pumpAndSettle();
    expect(text(tester, 'name'), 'setup');
    expect(text(tester, 'args'), '-own');
    expect(text(tester, 'env'), '');
    expect(tester.widget<AppIcon>(find.byType(AppIcon)).iconPath, isNull);
    verifyNever(() => repository.editApp(any(), any(), any()));
  });

  testWidgets('its own icon can come back only if another was chosen', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text(en.editAppOwnPicture));
    await tester.pumpAndSettle();
    expect(find.text(en.editAppOwnPicture), findsNothing);
    expect(tester.widget<AppIcon>(find.byType(AppIcon)).iconPath, isNull);
    await tester.tap(find.text(en.commonSave));
    await tester.pumpAndSettle();
    final changes =
        verify(() => repository.editApp(any(), any(), captureAny()))
                .captured
                .single
            as AppChanges;
    expect(changes.resetIcon, isTrue);
    expect(changes.icon, isNull);
  });

  testWidgets('AE9 an error stays in the dialog', (tester) async {
    when(() => repository.editApp(any(), any(), any()))
        .thenAnswer((_) async => left(const AppError.badPicture('/me/a.txt')));
    await pump(tester);
    await tester.tap(find.text(en.commonSave));
    await tester.pumpAndSettle();
    expect(find.byType(EditAppDialog), findsOneWidget);
    expect(find.text(en.errBadPicture('/me/a.txt')), findsOneWidget);
    verifyNever(() => library.add(any()));
  });

  testWidgets(
    'EA2 Graphics shows the exception and offers the installed ones',
    (tester) async {
      await pump(
        tester,
        app: _app.copyWith(
          backend: 'dxmt',
          backendChoices: const ['wine', 'dxmt', 'd3dmetal'],
        ),
      );
      expect(find.text(en.editAppBackend), findsWidgets);
      // PW4: each code with its plain name.
      final dxmt = backendLabelText(en, 'dxmt');
      expect(dxmt, 'dxmt · DirectX 10–11 on Metal');
      expect(find.text(dxmt), findsOneWidget);
      await tester.tap(find.text(dxmt));
      await tester.pumpAndSettle();
      for (final item in ['Automatic', 'wine', 'd3dmetal']) {
        expect(
          find.text(backendLabelText(en, item)),
          findsWidgets,
          reason: item,
        );
      }
      await tester.tap(find.text(backendLabelText(en, 'd3dmetal')).last);
      await tester.pumpAndSettle();
      expect(bloc.state.backend, 'd3dmetal');
      expect(find.text(en.editAppBackendSteamShared), findsNothing);
    },
  );

  testWidgets('EA2 a Steam game says every Steam game shares it', (
    tester,
  ) async {
    await pump(tester, app: _app.copyWith(key: 'steam:9'));
    expect(find.text(en.editAppBackendSteamShared), findsOneWidget);
  });
}
