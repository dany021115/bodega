import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/app_games/app_games_bloc.dart';
import 'package:bodega/app/bloc/bottle_detail/bottle_detail_bloc.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/gamepads/gamepads_bloc.dart';
import 'package:bodega/app/bloc/graphics/graphics_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/sections/sections_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/bloc/view_mode/view_mode_bloc.dart';
import 'package:bodega/app/presentation/bottles/bottle_detail_page.dart';
import 'package:bodega/app/presentation/bottles/widgets/bottle_column.dart';
import 'package:bodega/app/presentation/bottles/widgets/bottle_empty_apps.dart';
import 'package:bodega/app/shared/widgets/app_card.dart';
import 'package:bodega/app/shared/widgets/app_row.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:bodega/domain/entities/exe_graphics.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/pump.dart';

class _MockBottleDetail extends MockBloc<BottleDetailEvent, BottleDetailState>
    implements BottleDetailBloc {}

class _MockLibrary extends MockBloc<LibraryEvent, LibraryState>
    implements LibraryBloc {}

class _MockBottles extends MockBloc<BottlesEvent, BottlesState>
    implements BottlesBloc {}

class _MockSections extends MockBloc<SectionsEvent, SectionsState>
    implements SectionsBloc {}

class _MockGamepads extends MockBloc<GamepadsEvent, GamepadsState>
    implements GamepadsBloc {}

class _MockSetup extends MockBloc<SetupEvent, SetupState>
    implements SetupBloc {}

class _MockGraphics extends MockBloc<GraphicsEvent, GraphicsState>
    implements GraphicsBloc {}

class _MockViewMode extends MockBloc<ViewModeEvent, ViewModeState>
    implements ViewModeBloc {}

const _longName =
    'A-bottle-with-a-very-long-name-to-test-the-limits-of-the-panel';

LibraryApp _app(int index, {bool inLibrary = true}) => LibraryApp(
  bottle: _longName,
  key: 'app$index.exe',
  id: 'custom-$index',
  title: 'An application with a title that is rather long, number $index',
  inLibrary: inLibrary,
);

BottleDetail _detail({bool ready = true, int apps = 8}) => BottleDetail(
  name: _longName,
  ready: ready,
  backend: 'dxvk',
  sync: 'msync',
  apps: [for (var i = 0; i < apps; i++) _app(i, inLibrary: i.isEven)],
  installedBackends: const ['dxvk', 'vkd3d'],
);

class _MockAppGames extends MockBloc<AppGamesEvent, AppGamesState>
    implements AppGamesBloc {}

/// The bottle's Games section with nothing to show.
_MockAppGames _quietAppGames() {
  final bloc = _MockAppGames();
  whenListen(
    bloc,
    const Stream<AppGamesState>.empty(),
    initialState: const AppGamesState(isLoading: false),
  );
  return bloc;
}

class _MockDependencies extends MockBloc<DependenciesEvent, DependenciesState>
    implements DependenciesBloc {}

/// No runtimes read and no job: the dependencies stay quiet.
_MockDependencies _quietDependencies() {
  final bloc = _MockDependencies();
  whenListen(
    bloc,
    const Stream<DependenciesState>.empty(),
    initialState: const DependenciesState(),
  );
  return bloc;
}

void main() {
  late _MockBottleDetail bottle;
  late _MockLibrary library;
  late _MockBottles bottles;
  late _MockGamepads gamepads;
  late _MockSections sections;
  late _MockSetup setup;
  late _MockViewMode viewMode;
  late _MockGraphics graphics;

  void showBottle(BottleDetail detail, {bool isBusy = false}) {
    whenListen(
      bottle,
      const Stream<BottleDetailState>.empty(),
      initialState: BottleDetailState(
        isLoading: false,
        isBusy: isBusy,
        detail: detail,
      ),
    );
  }

  setUp(() {
    bottle = _MockBottleDetail();
    library = _MockLibrary();
    bottles = _MockBottles();
    sections = _MockSections();
    setup = _MockSetup();
    gamepads = _MockGamepads();
    viewMode = _MockViewMode();
    graphics = _MockGraphics();
    when(() => graphics.state).thenReturn(const GraphicsState());

    when(() => bottles.state).thenReturn(const BottlesState());
    when(() => sections.state).thenReturn(const SectionsState());
    when(() => setup.state).thenReturn(const SetupState(isChecking: false));
    when(() => gamepads.state)
        .thenReturn(const GamepadsState(isLoading: false));
    when(() => library.state).thenReturn(const LibraryState(isLoading: false));
    when(() => viewMode.state).thenReturn(const ViewModeState());
    showBottle(_detail());
  });

  Future<void> pump(
    WidgetTester tester,
    double width, {
    bool grid = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 900);
    addTearDown(tester.view.resetPhysicalSize);
    when(() => viewMode.state).thenReturn(ViewModeState(isGrid: grid));

    await tester.pumpWidget(
      wrapApp(
        MultiBlocProvider(
          providers: [
            BlocProvider<BottleDetailBloc>.value(value: bottle),
            BlocProvider<LibraryBloc>.value(value: library),
            BlocProvider<BottlesBloc>.value(value: bottles),
            BlocProvider<GamepadsBloc>.value(value: gamepads),
            BlocProvider<SectionsBloc>.value(value: sections),
            BlocProvider<SetupBloc>.value(value: setup),
            BlocProvider<AppGamesBloc>.value(value: _quietAppGames()),
            BlocProvider<DependenciesBloc>.value(value: _quietDependencies()),
            BlocProvider<ViewModeBloc>.value(value: viewMode),
            BlocProvider<GraphicsBloc>.value(value: graphics),
          ],
          child: const BottleDetailView(name: _longName),
        ),
      ),
    );
    await tester.pump();
  }

  for (final width in [720.0, 900.0, 1200.0]) {
    testWidgets('8 apps with long names fit in grid at $width px', (
      tester,
    ) async {
      await pump(tester, width);
      expect(tester.takeException(), isNull);
      expect(find.byType(AppCard), findsNWidgets(8));
    });

    testWidgets('8 apps with long names fit in list at $width px', (
      tester,
    ) async {
      await pump(tester, width, grid: false);
      expect(tester.takeException(), isNull);
      expect(find.byType(AppRow), findsNWidgets(8));
    });

    testWidgets('an empty bottle fits at $width px', (tester) async {
      showBottle(_detail(apps: 0));
      await pump(tester, width);
      expect(tester.takeException(), isNull);
      expect(find.text('This bottle is empty'), findsOneWidget);
      expect(find.byType(BottleEmptyApps), findsOneWidget);
    });
  }

  for (final width in [720.0, 1200.0]) {
    testWidgets('AD10 the panel hides and shows at $width px', (tester) async {
      await pump(tester, width);
      expect(find.byType(BottleColumn), findsOneWidget);
      await tester.tap(find.byTooltip("Hide the bottle's settings"));
      verify(() => sections.add(const SectionsEvent.toggle('panel'))).called(1);

      when(() => sections.state)
          .thenReturn(const SectionsState(collapsed: {'panel'}));
      await pump(tester, width);
      await tester.pumpWidget(const SizedBox());
      await pump(tester, width);
      expect(tester.takeException(), isNull);
      expect(find.byType(BottleColumn), findsNothing);
      expect(find.byType(AppCard), findsWidgets);
      await tester.tap(find.byTooltip("Show the bottle's settings"));
      verify(() => sections.add(const SectionsEvent.toggle('panel'))).called(1);
    });
  }

  testWidgets('AD10 a folded section does not hide the panel', (tester) async {
    when(() => sections.state)
        .thenReturn(const SectionsState(collapsed: {'settings', 'games'}));
    await pump(tester, 1200);
    expect(find.byType(BottleColumn), findsOneWidget);
  });

  for (final backend in ['d3dmetal', 'auto']) {
    testWidgets(
      'graphics label, and the warning only for a misfit ($backend)',
      (tester) async {
        const blur = LibraryApp(
          bottle: _longName,
          key: 'blur.exe',
          id: 'blur',
          title: 'Blur',
          exe: r'C:\Blur\Blur.exe',
        );
        showBottle(
          BottleDetail(
            name: _longName,
            ready: true,
            backend: backend,
            sync: 'msync',
            apps: const [blur],
            installedBackends: const ['d3dmetal'],
          ),
        );
        when(() => graphics.state).thenReturn(
          GraphicsState(
            byKey: {
              GraphicsState.keyOf(_longName, blur.exe): const ExeGraphics(
                bits: 32,
                directx: 'DX9',
                misfits: ['d3dmetal'],
              ),
            },
          ),
        );
        await pump(tester, 1200);

        expect(find.text('DX9 · 32 bits'), findsOneWidget);
        expect(
          find.text(
            "d3dmetal won't work for Blur (DX9 · 32 bits). Use Automatic.",
          ),
          backend == 'auto' ? findsNothing : findsOneWidget,
        );
      },
    );
  }

  testWidgets('the panel goes below the apps when the window is narrow', (
    tester,
  ) async {
    await pump(tester, 720);
    // Below the apps the list builds its children lazily: scroll there first.
    await tester.scrollUntilVisible(
      find.text('Settings'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    final title = tester.getTopLeft(find.text('Settings')).dx;
    expect(title, lessThan(720 / 2));
  });

  testWidgets('the panel sits at the right of the apps when there is room', (
    tester,
  ) async {
    await pump(tester, 1200);
    final left = tester.getTopLeft(find.text('Settings')).dx;
    // It opens at a third of the page (AD13).
    expect(left, greaterThan(1200 * 2 / 3));
  });

  testWidgets('the library toggle sets the app and reloads the library', (
    tester,
  ) async {
    await pump(tester, 1200);
    // The first app is in the library: its chip offers to take it out.
    await tester.tap(find.text('In library').first);
    await tester.pump();

    verify(
      () => bottle.add(const BottleDetailEvent.setInLibrary('app0.exe', false)),
    ).called(1);
    verify(() => library.add(const LibraryEvent.load())).called(1);
  });

  testWidgets('the menu of an app hides it from the bottle', (tester) async {
    await pump(tester, 1200);
    await tester.tap(find.byTooltip('${_app(1).title} options').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from bottle'));
    await tester.pumpAndSettle();

    verify(() => bottle.add(const BottleDetailEvent.hideApp('app1.exe')))
        .called(1);
    verify(() => library.add(const LibraryEvent.load())).called(1);
  });

  group('the rows of editable-settings', () {
    Future<void> settled(WidgetTester tester) async {
      await pump(tester, 1200);
      await tester.pumpAndSettle();
    }

    testWidgets('EA1 the Variables row counts them', (tester) async {
      showBottle(_detail().copyWith(env: {'A': '1', 'B': '2'}));
      await settled(tester);
      expect(find.text('Variables'), findsOneWidget);
      expect(find.text('2 variables'), findsOneWidget);
    });

    testWidgets('EA1 with no variables the row says None', (tester) async {
      showBottle(_detail());
      await settled(tester);
      expect(find.text('None'), findsOneWidget);
    });

    testWidgets('EA5 removed apps: a row with their count', (tester) async {
      showBottle(
        _detail().copyWith(
          hiddenApps: const [HiddenApp(key: 'steam:9', title: 'Game')],
        ),
      );
      await settled(tester);
      expect(find.text('1 removed app'), findsOneWidget);
    });

    testWidgets('EA5 with no removed apps there is no row', (tester) async {
      showBottle(_detail());
      await settled(tester);
      expect(find.textContaining('removed app'), findsNothing);
    });
  });
}
