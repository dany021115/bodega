// The website's screenshots (.sdd/archive/2026-12-16-landing, LP4): the
// app's real widgets with sample data, rendered into site/img/. Only on a Mac,
// and only when asked:
//
//   BODEGA_SITE_SHOTS=1 flutter test test/site_screenshots_test.dart
//
// The macOS font is loaded from the system at run time and never copied into
// the repo: its license doesn't allow it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/add_app/add_app_bloc.dart';
import 'package:bodega/app/bloc/app_games/app_games_bloc.dart';
import 'package:bodega/app/bloc/backends/backends_bloc.dart';
import 'package:bodega/app/bloc/bottle_detail/bottle_detail_bloc.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/catalog/catalog_bloc.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:bodega/app/bloc/gamepads/gamepads_bloc.dart';
import 'package:bodega/app/bloc/graphics/graphics_bloc.dart';
import 'package:bodega/app/bloc/install/install_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/locale/locale_bloc.dart';
import 'package:bodega/app/bloc/sections/sections_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/bloc/storage/storage_bloc.dart';
import 'package:bodega/app/bloc/switch/switch_bloc.dart';
import 'package:bodega/app/bloc/theme/theme_bloc.dart';
import 'package:bodega/app/bloc/update/update_bloc.dart';
import 'package:bodega/app/bloc/view_mode/view_mode_bloc.dart';
import 'package:bodega/app/presentation/add_app/add_app_dialog.dart';
import 'package:bodega/app/presentation/backends/backends_page.dart';
import 'package:bodega/app/presentation/bottles/bottle_detail_page.dart';
import 'package:bodega/app/presentation/library/library_page.dart';
import 'package:bodega/app/shared/widgets/main_shell.dart';
import 'package:bodega/app/shared/widgets/page_keys.dart';
import 'package:bodega/app/shared/widgets/shell_body.dart';
import 'package:bodega/device/helpers/breakpoints.dart';
import 'package:bodega/device/theme/theme.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/backend_info.dart';
import 'package:bodega/domain/entities/backend_role.dart';
import 'package:bodega/domain/entities/bottle.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:bodega/domain/entities/catalog_app.dart';
import 'package:bodega/domain/entities/exe_graphics.dart';
import 'package:bodega/domain/entities/game.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/entities/runtime_info.dart';
import 'package:bodega/domain/entities/runtime_kind.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:responsive_framework/responsive_framework.dart';
import 'package:toastification/toastification.dart';

class _Catalog extends MockBloc<CatalogEvent, CatalogState>
    implements CatalogBloc {}

class _Backends extends MockBloc<BackendsEvent, BackendsState>
    implements BackendsBloc {}

class _Bottles extends MockBloc<BottlesEvent, BottlesState>
    implements BottlesBloc {}

class _Bottle extends MockBloc<BottleDetailEvent, BottleDetailState>
    implements BottleDetailBloc {}

class _AddApp extends MockBloc<AddAppEvent, AddAppState>
    implements AddAppBloc {}

class _Update extends MockBloc<UpdateEvent, UpdateState>
    implements UpdateBloc {}

class _Install extends MockBloc<InstallEvent, InstallState>
    implements InstallBloc {}

class _Library extends MockBloc<LibraryEvent, LibraryState>
    implements LibraryBloc {}

class _Sections extends MockBloc<SectionsEvent, SectionsState>
    implements SectionsBloc {}

class _ViewMode extends MockBloc<ViewModeEvent, ViewModeState>
    implements ViewModeBloc {}

class _Gamepads extends MockBloc<GamepadsEvent, GamepadsState>
    implements GamepadsBloc {}

class _Setup extends MockBloc<SetupEvent, SetupState> implements SetupBloc {}

class _Locale extends MockBloc<LocaleEvent, LocaleState>
    implements LocaleBloc {}

class _Theme extends MockBloc<ThemeEvent, ThemeState> implements ThemeBloc {}

class _Storage extends MockBloc<StorageEvent, StorageState>
    implements StorageBloc {}

class _Switch extends MockBloc<SwitchEvent, SwitchState>
    implements SwitchBloc {}

class _Dependencies extends MockBloc<DependenciesEvent, DependenciesState>
    implements DependenciesBloc {}

class _AppGames extends MockBloc<AppGamesEvent, AppGamesState>
    implements AppGamesBloc {}

class _Graphics extends MockBloc<GraphicsEvent, GraphicsState>
    implements GraphicsBloc {}

/// [bloc] showing [state], and nothing after it.
T _showing<E, S, T extends MockBloc<E, S>>(T bloc, S state) {
  whenListen(bloc, Stream<S>.empty(), initialState: state);
  return bloc;
}

/// The window's size in logical pixels, and the images' pixel ratio.
const _window = Size(1280, 800);
const _ratio = 2.0;

/// Where the images go, from `apps/bodega`, where `flutter test` runs.
const _out = '../../site/img';

const _steam = 'Steam';
const _games = 'Games';

/// Real catalog entries rated Works in docs/games.md, with what Bodega would
/// find in their `.exe` (G2).
const _played = [
  ('Cyberpunk 2077', 'cyberpunk2077.exe', 'DX12', 'd3dmetal'),
  ('Control', 'control_dx11.exe', 'DX11', 'dxmt'),
  ('Disco Elysium - The Final Cut', 'disco.exe', 'DX11', 'dxmt'),
  ('Hollow Knight', 'hollow_knight.exe', 'DX11', 'dxmt'),
  ('Portal 2', 'portal2.exe', 'DX9', 'wine'),
  ('Half-Life 2', 'hl2.exe', 'DX9', 'wine'),
];

/// The launchers of Add app → Popular, as the catalog has them.
const _launchers = [
  (
    'steam',
    'Steam',
    CatalogStatus.tested,
    'dxmt',
    'cdn.akamai.steamstatic.com',
  ),
  ('ea-app', 'EA app', CatalogStatus.reported, 'dxmt', 'origin-a.akamaihd.net'),
  (
    'ubisoft-connect',
    'Ubisoft Connect',
    CatalogStatus.reported,
    'dxmt',
    'static3.cdn.ubi.com',
  ),
  (
    'battle-net',
    'Battle.net',
    CatalogStatus.untested,
    'dxmt',
    'downloader.battle.net',
  ),
  (
    'epic-games',
    'Epic Games Launcher',
    CatalogStatus.blocked,
    'dxvk',
    'launcher-public-service-prod06.ol.epicgames.com',
  ),
  (
    'gog-galaxy',
    'GOG Galaxy',
    CatalogStatus.blocked,
    'dxmt',
    'content-system.gog.com',
  ),
  (
    'rockstar',
    'Rockstar Games Launcher',
    CatalogStatus.reported,
    'dxvk',
    'gamedownloads.rockstargames.com',
  ),
];

final _libraryApps = [
  const LibraryApp(bottle: _steam, key: 'steam', id: 'steam', title: 'Steam'),
  for (final (title, exe, _, _) in _played)
    LibraryApp(
      bottle: _steam,
      key: 'steam:$exe',
      id: 'custom',
      title: title,
      exe: 'C:/Program Files (x86)/Steam/steamapps/common/$title/$exe',
    ),
  const LibraryApp(bottle: _games, key: 'ea', id: 'ea-app', title: 'EA app'),
];

final _graphics = GraphicsState(
  byKey: {
    for (final app in _libraryApps)
      if (app.exe.isNotEmpty)
        GraphicsState.keyOf(app.bottle, app.exe): ExeGraphics(
          bits: 64,
          directx: _played.firstWhere((p) => app.exe.endsWith(p.$2)).$3,
        ),
  },
);

final _appGames = AppGamesState(
  bottle: _steam,
  isLoading: false,
  apps: [
    for (final (title, exe, dx, backend) in _played)
      AppGame(
        key: 'steam:$exe',
        title: title,
        backend: backend,
        origin: BackendOrigin.auto,
        graphics: ExeGraphics(bits: 64, directx: dx),
        verdict: GameVerdict.works,
        runtime: RuntimeKind.mach9,
      ),
  ],
);

final _bottle = BottleDetailState(
  isLoading: false,
  detail: BottleDetail(
    name: _steam,
    ready: true,
    backend: 'auto',
    sync: 'msync',
    runtime: RuntimeKind.mach9,
    apps: _libraryApps.where((app) => app.bottle == _steam).toList(),
    installedBackends: const ['wine', 'dxmt', 'mtld3d'],
  ),
);

const _rosetta = RuntimeInfo(kind: RuntimeKind.bodega, installed: true);

const _backends = BackendsState(
  isLoading: false,
  backends: [
    BackendInfo(
      name: 'wine',
      installed: true,
      downloadable: false,
      role: BackendRole.everythingElse,
    ),
    BackendInfo(
      name: 'dxmt',
      installed: true,
      downloadable: true,
      role: BackendRole.dx10to11,
    ),
    BackendInfo(name: 'dxvk', installed: true, downloadable: true),
    BackendInfo(name: 'd3dmetal', installed: false, downloadable: false),
  ],
  bottles: [_steam, _games],
  runtimes: [
    _rosetta,
    RuntimeInfo(
      kind: RuntimeKind.mach9,
      installed: true,
      version: '0.8.0',
      latestVersion: '0.8.0',
      downloadBytes: 203735792,
      diskBytes: 1015000000,
      minimumMacos: '27.0',
    ),
  ],
  nativeBottles: [_steam],
);

/// Loads [file] as each of [families], so whatever name the theme asks for
/// gets it.
Future<void> _font(String file, List<String> families) async {
  final bytes = File(file).readAsBytesSync();
  for (final family in families) {
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}

/// The app's dark theme. Its buttons' text names no font, which in the app
/// means the system's, SF; in a test it means the test font, so name SF.
ThemeData _dark() {
  final theme = AppTheme.getDarkTheme();
  ButtonStyle? sf(ButtonStyle? style) => style?.copyWith(
    textStyle: WidgetStatePropertyAll(
      style.textStyle?.resolve({})?.copyWith(fontFamily: '.AppleSystemUIFont'),
    ),
  );
  return theme.copyWith(
    textButtonTheme: TextButtonThemeData(
      style: sf(theme.textButtonTheme.style),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: sf(theme.filledButtonTheme.style),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: sf(theme.outlinedButtonTheme.style),
    ),
  );
}

void main() {
  final asked =
      Platform.isMacOS && Platform.environment['BODEGA_SITE_SHOTS'] == '1';

  setUpAll(() async {
    if (!asked) return;
    await _font('/System/Library/Fonts/SFNS.ttf', [
      '.AppleSystemUIFont',
      'CupertinoSystemText',
      'CupertinoSystemDisplay',
      '.SF Pro Text',
      '.SF Pro Display',
      'Roboto',
      // A text style with no family gets the test font: SF there too.
      'FlutterTest',
      'Ahem',
    ]);
    await _font('/System/Library/Fonts/SFNSMono.ttf', [
      'Menlo',
      'monospace',
      'SF Mono',
      'Courier',
    ]);
    final flutter = Platform.environment['FLUTTER_ROOT']!;
    await _font(
      '$flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ['MaterialIcons'],
    );
  });

  /// The app in its shell at [location], in [locale], dark, with sample data;
  /// [then] runs before the picture, to open a dialog.
  Future<void> shot(
    WidgetTester tester,
    String name,
    String location,
    Locale locale, {
    Future<void> Function(BuildContext context)? then,
  }) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _window;
    addTearDown(tester.view.reset);

    final bottle = _showing<BottleDetailEvent, BottleDetailState, _Bottle>(
      _Bottle(),
      _bottle,
    );
    final gamepads = _showing<GamepadsEvent, GamepadsState, _Gamepads>(
      _Gamepads(),
      const GamepadsState(isLoading: false),
    );
    final appGames = _showing<AppGamesEvent, AppGamesState, _AppGames>(
      _AppGames(),
      _appGames,
    );
    final addApp = _showing<AddAppEvent, AddAppState, _AddApp>(
      _AddApp(),
      const AddAppState(bottle: _games),
    );
    getIt
      ..registerFactory<BottleDetailBloc>(() => bottle)
      ..registerFactory<GamepadsBloc>(() => gamepads)
      ..registerFactory<AppGamesBloc>(() => appGames)
      ..registerFactory<AddAppBloc>(() => addApp);
    addTearDown(() {
      getIt
        ..unregister<BottleDetailBloc>()
        ..unregister<GamepadsBloc>()
        ..unregister<AppGamesBloc>()
        ..unregister<AddAppBloc>();
    });

    final router = GoRouter(
      initialLocation: location,
      routes: [
        ShellRoute(
          builder: (context, state, child) =>
              MainShell(child: ShellBody(child: child)),
          routes: [
            GoRoute(path: '/library', builder: (_, _) => const LibraryPage()),
            GoRoute(
              path: '/bottles/:name',
              builder: (_, state) =>
                  BottleDetailPage(name: state.pathParameters['name']!),
            ),
            GoRoute(path: '/backends', builder: (_, _) => const BackendsPage()),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MultiBlocProvider(
          providers: [
            BlocProvider<CatalogBloc>.value(
              value: _showing<CatalogEvent, CatalogState, _Catalog>(
                _Catalog(),
                CatalogState(
                  isLoading: false,
                  apps: [
                    for (final (id, title, status, backend, host) in _launchers)
                      CatalogApp(
                        id: id,
                        title: title,
                        status: status,
                        backend: backend,
                        backendInstalled: true,
                        sync: 'none',
                        host: host,
                        hasChecksum: false,
                      ),
                  ],
                ),
              ),
            ),
            BlocProvider<InstallBloc>.value(
              value: _showing<InstallEvent, InstallState, _Install>(
                _Install(),
                const InstallState(),
              ),
            ),
            BlocProvider<UpdateBloc>.value(
              value: _showing<UpdateEvent, UpdateState, _Update>(
                _Update(),
                const UpdateState(),
              ),
            ),
            BlocProvider<LibraryBloc>.value(
              value: _showing<LibraryEvent, LibraryState, _Library>(
                _Library(),
                LibraryState(
                  isLoading: false,
                  apps: _libraryApps,
                  open: const {_steam, _games},
                  running: const {
                    _steam: {'steam', 'steam:hollow_knight.exe'},
                  },
                ),
              ),
            ),
            BlocProvider<BackendsBloc>.value(
              value: _showing<BackendsEvent, BackendsState, _Backends>(
                _Backends(),
                _backends,
              ),
            ),
            BlocProvider<BottlesBloc>.value(
              value: _showing<BottlesEvent, BottlesState, _Bottles>(
                _Bottles(),
                const BottlesState(
                  isLoading: false,
                  bottles: [
                    Bottle(
                      name: _steam,
                      ready: true,
                      runtime: RuntimeKind.mach9,
                    ),
                    Bottle(name: _games, ready: true),
                  ],
                ),
              ),
            ),
            BlocProvider<SectionsBloc>.value(
              value: _showing<SectionsEvent, SectionsState, _Sections>(
                _Sections(),
                const SectionsState(),
              ),
            ),
            BlocProvider<ViewModeBloc>.value(
              value: _showing<ViewModeEvent, ViewModeState, _ViewMode>(
                _ViewMode(),
                const ViewModeState(),
              ),
            ),
            BlocProvider<LocaleBloc>.value(
              value: _showing<LocaleEvent, LocaleState, _Locale>(
                _Locale(),
                const LocaleState(),
              ),
            ),
            BlocProvider<ThemeBloc>.value(
              value: _showing<ThemeEvent, ThemeState, _Theme>(
                _Theme(),
                const ThemeState(),
              ),
            ),
            BlocProvider<SetupBloc>.value(
              value: _showing<SetupEvent, SetupState, _Setup>(
                _Setup(),
                const SetupState(isChecking: false, runtime: true),
              ),
            ),
            BlocProvider<SwitchBloc>.value(
              value: _showing<SwitchEvent, SwitchState, _Switch>(
                _Switch(),
                const SwitchState(isLoading: false),
              ),
            ),
            BlocProvider<DependenciesBloc>.value(
              value:
                  _showing<DependenciesEvent, DependenciesState, _Dependencies>(
                    _Dependencies(),
                    const DependenciesState(),
                  ),
            ),
            BlocProvider<GraphicsBloc>.value(
              value: _showing<GraphicsEvent, GraphicsState, _Graphics>(
                _Graphics(),
                _graphics,
              ),
            ),
            BlocProvider<StorageBloc>.value(
              value: _showing<StorageEvent, StorageState, _Storage>(
                _Storage(),
                const StorageState(),
              ),
            ),
          ],
          // As main.dart builds it, dark.
          child: ToastificationWrapper(
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              locale: locale,
              localizationsDelegates: AppL10n.localizationsDelegates,
              supportedLocales: AppL10n.supportedLocales,
              builder: (context, child) => PageKeys(
                child: ResponsiveBreakpoints.builder(
                  child: child!,
                  breakpoints: appBreakpoints,
                ),
              ),
              theme: _dark(),
              routerConfig: router,
            ),
          ),
        ),
      ),
    );
    // The launchers' SVG logos load from the bundle, off the fake clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    if (then != null) {
      await then(tester.element(find.byType(ShellBody)));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }

    await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: _ratio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_out/$name-${locale.languageCode}.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    });
    debugDefaultTargetPlatformOverride = null;
  }

  for (final locale in const [Locale('en'), Locale('es')]) {
    final lang = locale.languageCode;

    testWidgets('library ($lang)', skip: !asked, (tester) async {
      await shot(tester, 'library', '/library', locale);
    });

    testWidgets('popular ($lang)', skip: !asked, (tester) async {
      await shot(
        tester,
        'popular',
        '/library',
        locale,
        then: (context) async {
          showAddAppDialog(context, bottle: _games, native: false);
          await tester.pump(const Duration(milliseconds: 400));
          await tester.tap(find.text(lookupAppL10n(locale).addAppTabOthers));
        },
      );
    });

    testWidgets('bottle ($lang)', skip: !asked, (tester) async {
      await shot(tester, 'bottle', '/bottles/$_steam', locale);
    });

    testWidgets('native ($lang)', skip: !asked, (tester) async {
      await shot(tester, 'native', '/backends', locale);
    });
  }
}
