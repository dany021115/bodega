import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/backends/backends_bloc.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/catalog/catalog_bloc.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:bodega/app/bloc/install/install_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/switch/switch_bloc.dart';
import 'package:bodega/app/bloc/update/update_bloc.dart';
import 'package:bodega/app/shared/widgets/shell_body.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockBackends extends MockBloc<BackendsEvent, BackendsState>
    implements BackendsBloc {}

class _MockUpdate extends MockBloc<UpdateEvent, UpdateState>
    implements UpdateBloc {}

class _MockLibrary extends MockBloc<LibraryEvent, LibraryState>
    implements LibraryBloc {}

class _MockInstall extends MockBloc<InstallEvent, InstallState>
    implements InstallBloc {}

class _MockSwitch extends MockBloc<SwitchEvent, SwitchState>
    implements SwitchBloc {}

class _MockBottles extends MockBloc<BottlesEvent, BottlesState>
    implements BottlesBloc {}

class _MockCatalog extends MockBloc<CatalogEvent, CatalogState>
    implements CatalogBloc {}

class _MockDependencies extends MockBloc<DependenciesEvent, DependenciesState>
    implements DependenciesBloc {}

/// The state arrives and asks for the toast; the next frame adds it to the
/// toasts' list, and it slides in.
Future<void> _showToast(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

/// It closes by itself after 5 s: no timer outlives the test.
Future<void> _closeToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
}

void main() {
  late StreamController<BottlesState> bottleStates;
  late _MockLibrary library;

  setUp(() {
    bottleStates = StreamController<BottlesState>.broadcast();
    library = _MockLibrary();
    whenListen(
      library,
      const Stream<LibraryState>.empty(),
      initialState: const LibraryState(),
    );
  });

  tearDown(() => bottleStates.close());

  Future<void> pump(WidgetTester tester) async {
    T quiet<T extends Bloc<Object?, S>, S>(T bloc, S state) {
      whenListen(bloc, Stream<S>.empty(), initialState: state);
      return bloc;
    }

    final bottles = _MockBottles();
    whenListen(
      bottles,
      bottleStates.stream,
      initialState: const BottlesState(isLoading: false),
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<LibraryBloc>.value(value: library),
          BlocProvider<UpdateBloc>.value(
            value: quiet(_MockUpdate(), const UpdateState()),
          ),
          BlocProvider<BackendsBloc>.value(
            value: quiet(_MockBackends(), const BackendsState()),
          ),
          BlocProvider<SwitchBloc>.value(
            value: quiet(_MockSwitch(), const SwitchState()),
          ),
          BlocProvider<BottlesBloc>.value(value: bottles),
          BlocProvider<CatalogBloc>.value(
            value: quiet(_MockCatalog(), const CatalogState()),
          ),
          BlocProvider<InstallBloc>.value(
            value: quiet(_MockInstall(), const InstallState()),
          ),
          BlocProvider<DependenciesBloc>.value(
            value: quiet(_MockDependencies(), const DependenciesState()),
          ),
        ],
        child: wrapApp(const ShellBody(child: SizedBox.expand())),
      ),
    );
  }

  // The copy belongs to the app, not to the page it was asked from: whatever
  // page is showing when it ends tells the result.
  testWidgets('a copy that ends says so, and the library is read again', (
    tester,
  ) async {
    await pump(tester);
    bottleStates.add(
      const BottlesState(
        isLoading: false,
        duplicated: 'steam-copy',
        duplicateId: 1,
      ),
    );
    await _showToast(tester);

    expect(find.text('Bottle steam-copy duplicated.'), findsOneWidget);
    verify(() => library.add(const LibraryEvent.load())).called(1);
    await _closeToast(tester);
  });

  testWidgets('a copy that fails tells why', (tester) async {
    await pump(tester);
    bottleStates.add(
      const BottlesState(
        isLoading: false,
        duplicateError: AppError.bottleOpen('steam'),
        duplicateId: 1,
      ),
    );
    await _showToast(tester);

    expect(
      find.text('The bottle steam is open. Stop it, then try again.'),
      findsOneWidget,
    );
    await _closeToast(tester);
  });

  testWidgets('an export that ends names the file', (tester) async {
    await pump(tester);
    bottleStates.add(
      const BottlesState(
        isLoading: false,
        exported: (bottle: 'steam', file: 'steam.tar.gz'),
        transferId: 1,
      ),
    );
    await _showToast(tester);

    expect(find.text('Bottle steam exported as steam.tar.gz.'), findsOneWidget);
    await _closeToast(tester);
  });

  testWidgets('an import that ends says so, and the library is read again', (
    tester,
  ) async {
    await pump(tester);
    bottleStates.add(
      const BottlesState(isLoading: false, imported: 'steam-2', transferId: 1),
    );
    await _showToast(tester);

    expect(find.text('Bottle steam-2 imported.'), findsOneWidget);
    verify(() => library.add(const LibraryEvent.load())).called(1);
    await _closeToast(tester);
  });

  testWidgets('a file that is not a bottle tells so', (tester) async {
    await pump(tester);
    bottleStates.add(
      const BottlesState(
        isLoading: false,
        transferError: AppError.badBottleArchive('/d/x.tar.gz'),
        transferId: 1,
      ),
    );
    await _showToast(tester);

    expect(
      find.text('x.tar.gz is not a bottle that Bodega can import safely.'),
      findsOneWidget,
    );
    await _closeToast(tester);
  });
}
