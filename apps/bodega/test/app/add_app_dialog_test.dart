import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/add_app/add_app_bloc.dart';
import 'package:bodega/app/bloc/catalog/catalog_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/presentation/add_app/add_app_dialog.dart';
import 'package:bodega/device/theme/theme.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/catalog_app.dart';
import 'package:bodega/domain/entities/host_capabilities.dart';
import 'package:bodega/domain/entities/path_problem.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump.dart';

class _MockAddApp extends MockBloc<AddAppEvent, AddAppState>
    implements AddAppBloc {}

class _MockCatalog extends MockBloc<CatalogEvent, CatalogState>
    implements CatalogBloc {}

class _MockSetup extends MockBloc<SetupEvent, SetupState>
    implements SetupBloc {}

/// The card shows the status note of [id] from the ARBs: Steam's is long
/// enough to be cut short, even in the narrowest window there is.
CatalogApp _app(String id, String title, CatalogStatus status) => CatalogApp(
  id: id,
  title: '$title, with a title that is rather long for the card',
  status: status,
  backend: 'dxmt',
  backendInstalled: true,
  sync: 'none',
  host: 'example.com',
  hasChecksum: true,
);

Future<void> _pump(
  WidgetTester tester, {
  required AddAppState add,
  CatalogState catalog = const CatalogState(isLoading: false),
  bool native = false,
  bool nativeHere = true,
}) async {
  // The smallest window the app goes down to.
  tester.view.physicalSize = const Size(720, 480);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final addBloc = _MockAddApp();
  whenListen(addBloc, const Stream<AddAppState>.empty(), initialState: add);
  final catalogBloc = _MockCatalog();
  whenListen(
    catalogBloc,
    const Stream<CatalogState>.empty(),
    initialState: catalog,
  );

  final setup = _MockSetup();
  final host = SetupState(
    capabilities: HostCapabilities(nativeEngine: nativeHere),
  );
  whenListen(setup, const Stream<SetupState>.empty(), initialState: host);

  await tester.pumpWidget(
    wrapApp(
      MultiBlocProvider(
        providers: [
          BlocProvider<SetupBloc>.value(value: setup),
          BlocProvider<AddAppBloc>.value(value: addBloc),
          BlocProvider<CatalogBloc>.value(value: catalogBloc),
        ],
        child: Scaffold(body: AddAppDialog(native: native)),
      ),
      theme: AppTheme.getDarkTheme(),
    ),
  );
}

void main() {
  final en = lookupAppL10n(const Locale('en'));
  const longBottle =
      'A bottle with a name that is far too long for the dialog header';

  testWidgets('the Others tab fits at 720 px, blocked apps cannot install', (
    tester,
  ) async {
    await _pump(
      tester,
      add: const AddAppState(bottle: longBottle),
      catalog: CatalogState(
        isLoading: false,
        apps: [
          _app('steam', 'Steam', CatalogStatus.tested),
          _app('riot', 'Riot Client', CatalogStatus.blocked),
          _app('gog', 'GOG Galaxy', CatalogStatus.reported),
        ],
      ),
    );

    await tester.tap(find.text('Popular'));
    await tester.pump();

    expect(find.textContaining('Steam'), findsOneWidget);
    expect(find.text(en.catalogSteamStatusNote), findsOneWidget);
    expect(find.text('Not supported'), findsOneWidget);
    expect(find.text('Not available'), findsOneWidget);
    expect(find.text('Install'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('an app only tested on another system says so, in place of its '
      'note', (tester) async {
    final steam = _app('steam', 'Steam', CatalogStatus.untested).copyWith(
      verifiedHere: false,
      system: 'Linux',
      seenOn: 'Mac',
    );
    await _pump(
      tester,
      add: const AddAppState(bottle: 'games'),
      catalog: CatalogState(isLoading: false, apps: [steam]),
    );

    await tester.tap(find.text('Popular'));
    await tester.pump();

    expect(find.text('Untested'), findsOneWidget);
    expect(find.text(en.catalogNotTestedHere('Linux', 'Mac')), findsOneWidget);
    expect(find.text(en.catalogSteamStatusNote), findsNothing);
    expect(find.text('Install'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the .exe tab fits at 720 px with long names', (tester) async {
    await _pump(
      tester,
      add: AddAppState(
        bottle: longBottle,
        exe: '/g/${'a_very_long_setup_' * 8}.exe',
        title: 'A title longer than long ' * 6,
      ),
    );

    expect(find.text('Add an app to $longBottle'), findsOneWidget);
    expect(find.text("It's an installer"), findsOneWidget);
    expect(find.text("It's already a program"), findsOneWidget);
    expect(find.text('Add'), findsOneWidget);
    expect(find.text('Add to library'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an installer in progress shows its own step and the error', (
    tester,
  ) async {
    await _pump(
      tester,
      add: const AddAppState(
        bottle: longBottle,
        step: AddAppStep.installing,
        error: AppError.badPath(
          PathProblem.missing(
            '/Users/me/Downloads/a/very/long/path/to/an/installer/setup.exe',
          ),
        ),
      ),
    );

    expect(find.text('The installer has finished'), findsOneWidget);
    expect(find.text(en.commonCancel), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an ARM64 program in a Rosetta bottle says it needs the native '
      'engine (AA1)', (tester) async {
    await _pump(
      tester,
      add: const AddAppState(
        bottle: 'steam',
        exe: '/g/Arm64 Game.exe',
        title: 'Arm64 Game',
        arm64: true,
      ),
    );

    expect(find.text(en.addAppArm64Notice), findsOneWidget);
  });

  testWidgets('where no Native engine can exist, it says this computer cannot '
      'run it, and points to no engine (AA1)', (tester) async {
    await _pump(
      tester,
      nativeHere: false,
      add: const AddAppState(
        bottle: 'steam',
        exe: '/g/Arm64 Game.exe',
        title: 'Arm64 Game',
        arm64: true,
      ),
    );

    expect(find.text(en.addAppArm64NoticeNoNative), findsOneWidget);
    expect(find.text(en.addAppArm64Notice), findsNothing);
  });

  testWidgets('and on the native engine it says nothing', (tester) async {
    await _pump(
      tester,
      native: true,
      add: const AddAppState(
        bottle: 'native',
        exe: '/g/Arm64 Game.exe',
        title: 'Arm64 Game',
        arm64: true,
      ),
    );

    expect(find.text(en.addAppArm64Notice), findsNothing);
  });
}
