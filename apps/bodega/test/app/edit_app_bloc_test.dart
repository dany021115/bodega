import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/edit_app/edit_app_bloc.dart';
import 'package:bodega/domain/entities/app_changes.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/repository/bottle_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class _MockBottles extends Mock implements BottleRepository {}

/// Edited before: its arguments and variables hold what text cannot.
const _app = LibraryApp(
  bottle: 'games',
  key: 'g/setup.exe',
  id: 'custom',
  title: 'Mine',
  ownTitle: 'setup',
  args: ['-name="a b"', 'x'],
  editableArgs: ['-name="a b"', 'x'],
  ownArgs: ['-own', 'two words'],
  env: {'A': ' padded '},
  iconPath: '/b/icons/edit-1.png',
  customIcon: true,
);

void main() {
  late _MockBottles repository;
  late AppChanges? sent;

  setUpAll(() => registerFallbackValue(const AppChanges(title: '')));

  setUp(() {
    sent = null;
    repository = _MockBottles();
    when(() => repository.editApp(any(), any(), any()))
        .thenAnswer((call) async {
          expect(call.positionalArguments.take(2), ['games', 'g/setup.exe']);
          sent = call.positionalArguments[2] as AppChanges;
          return right(unit);
        });
  });

  EditAppBloc build() =>
      EditAppBloc(repository)..add(const EditAppEvent.start(_app));

  /// Adds [event], once what came before it is in the state.
  Future<void> then(EditAppBloc bloc, EditAppEvent event) async {
    await Future<void>.delayed(Duration.zero);
    bloc.add(event);
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> change(
    EditAppBloc bloc,
    EditAppState Function(EditAppState) edit,
  ) async {
    await Future<void>.delayed(Duration.zero);
    await then(bloc, EditAppEvent.changed(edit(bloc.state)));
  }

  blocTest<EditAppBloc, EditAppState>(
    'starts with what the app has',
    build: build,
    verify: (bloc) {
      expect(bloc.state.title, 'Mine');
      expect(bloc.state.env, 'A= padded ');
      expect(bloc.state.icon, isNull);
      expect(bloc.state.resetIcon, isFalse);
    },
  );

  blocTest<EditAppBloc, EditAppState>(
    'AE8 what is left alone is saved as it was',
    build: build,
    act: (bloc) async {
      await change(bloc, (s) => s.copyWith(title: 'Black Ops 2'));
      await then(bloc, const EditAppEvent.submit());
    },
    verify: (bloc) {
      expect(
        sent,
        const AppChanges(
          title: 'Black Ops 2',
          args: ['-name="a b"', 'x'],
          env: {'A': ' padded '},
        ),
      );
      expect(bloc.state.saved, isTrue);
    },
  );

  blocTest<EditAppBloc, EditAppState>(
    'sends what was written',
    build: build,
    act: (bloc) async {
      await change(
        bloc,
        (s) => s.copyWith(
          args: '-w "two words"',
          env: 'DXVK_HUD=fps\n\nB=x=y',
          icon: '/me/a.png',
        ),
      );
      await then(bloc, const EditAppEvent.submit());
    },
    verify: (_) => expect(
      sent,
      const AppChanges(
        title: 'Mine',
        args: ['-w', 'two words'],
        env: {'DXVK_HUD': 'fps', 'B': 'x=y'},
        icon: '/me/a.png',
      ),
    ),
  );

  blocTest<EditAppBloc, EditAppState>(
    'restoring fills the form with what the app came with, and saves nothing',
    build: build,
    act: (bloc) => then(bloc, const EditAppEvent.reset()),
    verify: (bloc) {
      expect(bloc.state.title, 'setup');
      expect(bloc.state.args, '-own "two words"');
      expect(bloc.state.env, '');
      expect(bloc.state.resetIcon, isTrue);
      expect(sent, isNull);
    },
  );

  blocTest<EditAppBloc, EditAppState>(
    'restoring and saving sends what the app came with',
    build: build,
    act: (bloc) async {
      await then(bloc, const EditAppEvent.reset());
      await then(bloc, const EditAppEvent.submit());
    },
    verify: (_) => expect(
      sent,
      const AppChanges(
        title: 'setup',
        args: ['-own', 'two words'],
        resetIcon: true,
      ),
    ),
  );

  blocTest<EditAppBloc, EditAppState>(
    'AE9 a bad line of variables saves nothing',
    build: build,
    act: (bloc) async {
      await change(bloc, (s) => s.copyWith(env: 'A=1\nbad'));
      await then(bloc, const EditAppEvent.submit());
    },
    verify: (bloc) {
      expect(bloc.state.error, const AppError.badEnvLine(2, 'bad'));
      expect(bloc.state.saved, isFalse);
      expect(sent, isNull);
    },
  );

  blocTest<EditAppBloc, EditAppState>(
    'AE9 a refused picture shows, and the form stays',
    build: () {
      when(
        () => repository.editApp(any(), any(), any()),
      ).thenAnswer((_) async => left(const AppError.badPicture('/me/a.txt')));
      return build();
    },
    act: (bloc) async {
      await change(bloc, (s) => s.copyWith(title: 'New', icon: '/me/a.txt'));
      await then(bloc, const EditAppEvent.submit());
    },
    verify: (bloc) {
      expect(bloc.state.error, const AppError.badPicture('/me/a.txt'));
      expect(bloc.state.saved, isFalse);
      expect(bloc.state.isSaving, isFalse);
      expect(bloc.state.title, 'New');
    },
  );
}
