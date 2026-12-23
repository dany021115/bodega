import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/add_app/add_app_bloc.dart';
import 'package:bodega/app/bloc/app_games/app_games_bloc.dart';
import 'package:bodega/app/bloc/game_detail/game_detail_bloc.dart';
import 'package:bodega/app/bloc/games/games_bloc.dart';
import 'package:bodega/app/bloc/backends/backends_bloc.dart';
import 'package:bodega/app/bloc/bottle_detail/bottle_detail_bloc.dart';
import 'package:bodega/app/bloc/bottles/bottles_bloc.dart';
import 'package:bodega/app/bloc/catalog/catalog_bloc.dart';
import 'package:bodega/app/bloc/edit_app/edit_app_bloc.dart';
import 'package:bodega/app/bloc/gamepads/gamepads_bloc.dart';
import 'package:bodega/app/bloc/install/install_bloc.dart';
import 'package:bodega/app/bloc/lan/lan_bloc.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/ports/ports_bloc.dart';
import 'package:bodega/app/bloc/locale/locale_bloc.dart';
import 'package:bodega/app/bloc/new_bottle/new_bottle_bloc.dart';
import 'package:bodega/app/bloc/run_options/run_options_bloc.dart';
import 'package:bodega/app/bloc/sections/sections_bloc.dart';
import 'package:bodega/app/bloc/setup/setup_bloc.dart';
import 'package:bodega/app/bloc/storage/storage_bloc.dart';
import 'package:bodega/app/bloc/switch/switch_bloc.dart';
import 'package:bodega/app/bloc/theme/theme_bloc.dart';
import 'package:bodega/app/bloc/update/update_bloc.dart';
import 'package:bodega/app/bloc/view_mode/view_mode_bloc.dart';
import 'package:bodega/app/presentation/add_app/add_app_dialog.dart';
import 'package:bodega/app/presentation/backends/backends_page.dart';
import 'package:bodega/app/presentation/backends/widgets/backend_card.dart';
import 'package:bodega/app/presentation/backends/widgets/engine_card.dart';
import 'package:bodega/app/presentation/bottles/bottle_detail_page.dart';
import 'package:bodega/app/presentation/bottles/new_bottle_dialog.dart';
import 'package:bodega/app/presentation/bottles/widgets/bottle_column.dart';
import 'package:bodega/app/presentation/bottles/widgets/bottle_empty_apps.dart';
import 'package:bodega/app/presentation/bottles/widgets/run_options_dialog.dart';
import 'package:bodega/app/presentation/catalog/catalog_detail_page.dart';
import 'package:bodega/app/presentation/catalog/catalog_page.dart';
import 'package:bodega/app/presentation/games/game_detail_page.dart';
import 'package:bodega/app/presentation/games/games_page.dart';
import 'package:bodega/app/presentation/library/library_page.dart';
import 'package:bodega/app/presentation/library/widgets/bottle_tag.dart';
import 'package:bodega/app/presentation/library/widgets/edit_app_dialog.dart';
import 'package:bodega/app/presentation/library/widgets/native_options_dialog.dart';
import 'package:bodega/app/presentation/library/widgets/ports_dialog.dart';
import 'package:bodega/app/shared/widgets/app_card.dart';
import 'package:bodega/app/shared/widgets/app_menu.dart';
import 'package:bodega/app/shared/widgets/app_row.dart';
import 'package:bodega/app/shared/widgets/language_menu.dart';
import 'package:bodega/app/shared/widgets/rooms_shell.dart';
import 'package:bodega/app/presentation/setup/setup_page.dart';
import 'package:bodega/app/presentation/switch/switch_page.dart';
import 'package:bodega/app/router.dart';
import 'package:bodega/app/shared/text/catalog_text.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/text/hint_text.dart';
import 'package:bodega/app/shared/text/switch_text.dart';
import 'package:bodega/app/shared/widgets/empty_state.dart';
import 'package:bodega/app/shared/widgets/gradient_button.dart';
import 'package:bodega/app/shared/widgets/install_panel.dart';
import 'package:bodega/app/shared/widgets/resizable_panel.dart';
import 'package:bodega/app/shared/widgets/shell_body.dart';
import 'package:bodega/app/shared/widgets/side_bar.dart';
import 'package:bodega/device/theme/theme.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/anti_cheat_game.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/backend_info.dart';
import 'package:bodega/domain/entities/backend_role.dart';
import 'package:bodega/domain/entities/bottle.dart';
import 'package:bodega/domain/entities/bottle_detail.dart';
import 'package:bodega/domain/entities/bottle_ports.dart';
import 'package:bodega/domain/entities/catalog_app.dart';
import 'package:bodega/domain/entities/exe_graphics.dart';
import 'package:bodega/domain/entities/game.dart';
import 'package:bodega/domain/entities/gamepad.dart';
import 'package:bodega/domain/entities/gptk_step.dart';
import 'package:bodega/domain/entities/host_capabilities.dart';
import 'package:bodega/domain/entities/host_issue.dart';
import 'package:bodega/domain/entities/install_step.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/entities/log_hint.dart';
import 'package:bodega/domain/entities/mach9_step.dart';
import 'package:bodega/domain/entities/native_move_step.dart';
import 'package:bodega/domain/entities/native_option.dart';
import 'package:bodega/domain/entities/port_socket.dart';
import 'package:bodega/domain/entities/retina_mode.dart';
import 'package:bodega/domain/entities/run_hint.dart';
import 'package:bodega/domain/entities/runtime_block.dart';
import 'package:bodega/domain/entities/runtime_info.dart';
import 'package:bodega/domain/entities/runtime_kind.dart';
import 'package:bodega/domain/entities/switch_game.dart';
import 'package:bodega/domain/entities/switch_status.dart';
import 'package:bodega/domain/repository/bottle_repository.dart';
import 'package:bodega/domain/repository/ports_repository.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:bodega/app/bloc/dependencies/dependencies_bloc.dart';
import 'package:bodega/domain/entities/dependency.dart';
import 'package:bodega/app/shared/widgets/needs_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart' show right;
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:toastification/toastification.dart';

import '../support/pump.dart';
import '../support/semantics.dart';

class _MockCatalog extends MockBloc<CatalogEvent, CatalogState>
    implements CatalogBloc {}

class _MockBackends extends MockBloc<BackendsEvent, BackendsState>
    implements BackendsBloc {}

class _MockBottles extends MockBloc<BottlesEvent, BottlesState>
    implements BottlesBloc {}

class _MockBottle extends MockBloc<BottleDetailEvent, BottleDetailState>
    implements BottleDetailBloc {}

class _MockAddApp extends MockBloc<AddAppEvent, AddAppState>
    implements AddAppBloc {}

class _MockUpdate extends MockBloc<UpdateEvent, UpdateState>
    implements UpdateBloc {}

class _MockInstall extends MockBloc<InstallEvent, InstallState>
    implements InstallBloc {}

class _MockLibrary extends MockBloc<LibraryEvent, LibraryState>
    implements LibraryBloc {}

class _MockPorts extends MockBloc<PortsEvent, PortsState>
    implements PortsBloc {}

class _MockPortsRepository extends Mock implements PortsRepository {}

/// A listening TCP socket, as a web page served on any address has.
const _listening = PortSocket(
  protocol: PortProtocol.tcp,
  address: '*',
  port: 51557,
  state: TcpState.listen,
);

/// Ports with long names and addresses, and every TCP state (AP9).
final _longPorts = BottlePorts(
  processes: [
    ProcessPorts(
      pid: 2147483647,
      name: 'A-program-with-a-very-long-name-${'x' * 40}.exe',
      sockets: [
        _listening,
        const PortSocket(
          protocol: PortProtocol.tcp,
          ipv6: true,
          address: '2001:db8:85a3:8d3:1319:8a2e:370:7348',
          port: 65535,
          state: TcpState.listen,
        ),
        const PortSocket(protocol: PortProtocol.udp, address: '*', port: 3074),
        for (final state in TcpState.values)
          if (state != TcpState.listen)
            PortSocket(
              protocol: PortProtocol.tcp,
              ipv6: true,
              address: '2001:db8:85a3:8d3:1319:8a2e:370:7348',
              port: 65535,
              remoteAddress: 'fe80::1ff:fe23:4567:890a',
              remotePort: 65534,
              state: state,
            ),
      ],
    ),
    const ProcessPorts(
      pid: 1,
      name: 'wineserver',
      sockets: [
        PortSocket(
          protocol: PortProtocol.tcp,
          address: '10.147.117.215',
          port: 60648,
          remoteAddress: '203.0.113.7',
          remotePort: 443,
          state: TcpState.closeWait,
        ),
      ],
    ),
  ],
  lan: const [
    LanAddress(name: 'en0', address: '192.168.100.200'),
    LanAddress(name: 'feth4209', address: '10.147.117.215'),
    LanAddress(name: 'bridge100', address: '172.16.255.254'),
  ],
);

class _MockSections extends MockBloc<SectionsEvent, SectionsState>
    implements SectionsBloc {}

class _MockLan extends MockBloc<LanEvent, LanRoomState> implements LanBloc {}

class _MockViewMode extends MockBloc<ViewModeEvent, ViewModeState>
    implements ViewModeBloc {}

class _MockBottleRepository extends Mock implements BottleRepository {}

class _MockRunOptions extends MockBloc<RunOptionsEvent, RunOptionsState>
    implements RunOptionsBloc {}

class _MockNewBottle extends MockBloc<NewBottleEvent, NewBottleState>
    implements NewBottleBloc {}

class _MockGamepads extends MockBloc<GamepadsEvent, GamepadsState>
    implements GamepadsBloc {}

class _MockSetup extends MockBloc<SetupEvent, SetupState>
    implements SetupBloc {}

class _MockLocale extends MockBloc<LocaleEvent, LocaleState>
    implements LocaleBloc {}

class _MockTheme extends MockBloc<ThemeEvent, ThemeState>
    implements ThemeBloc {}

class _MockStorage extends MockBloc<StorageEvent, StorageState>
    implements StorageBloc {}

class _MockSwitch extends MockBloc<SwitchEvent, SwitchState>
    implements SwitchBloc {}

class _MockDependencies extends MockBloc<DependenciesEvent, DependenciesState>
    implements DependenciesBloc {}

class _MockAppGames extends MockBloc<AppGamesEvent, AppGamesState>
    implements AppGamesBloc {}

class _MockGames extends MockBloc<GamesEvent, GamesState>
    implements GamesBloc {}

class _MockGameDetail extends MockBloc<GameDetailEvent, GameDetailState>
    implements GameDetailBloc {}

/// A game with the longest texts and every part of its page and its row.
final _longGame = GameConfig(
  id: 'long',
  title: 'A Game With A Very Long Title: The Definitive Edition Remastered',
  status: GameStatus.community,
  rating: GameRating.playable,
  backend: 'd3dmetal',
  antiCheat: const ['Easy Anti-Cheat', 'BattlEye', 'Denuvo Anti-Cheat'],
  antiCheatVerdict: AntiCheatVerdict.blocked,
  reports: 12,
  lastReport: '2026-11-11',
  nativeMac: true,
  steps: const [
    GameStep(
      kind: GameStepKind.variable,
      name: 'D3DM_DEVICE_DESCRIPTION',
      value: 'AMD Radeon RX 6800 XT with a long description',
    ),
    GameStep(kind: GameStepKind.override, value: 'xaudio2_7,xaudio2_9=n,b'),
    GameStep(
      kind: GameStepKind.registry,
      name: 'EmulateModeset',
      value: 'y',
      where: r'HKCU\Software\Wine\AppDefaults\Game.exe\X11 Driver',
    ),
    GameStep(
      kind: GameStepKind.settingsFile,
      name: '[Sound] ReverbWithALongName',
      value: '0',
      where: r'%USERPROFILE%\Documents\Game\config.ini',
    ),
    GameStep(
      kind: GameStepKind.gameFile,
      name: 'A Game With A Very Long Folder Name/game/cfg/autoexec.cfg',
    ),
  ],
  requires: const ['vcrun2022', 'dotnet48'],
  notes: [_long],
  knownIssues: [GameIssue(symptom: _long, cause: '', fix: _long)],
  leftOut: const [
    'HB_MVK_LENIENT_INTERFACES',
    'HB_TSSHIM_ATOMIC64',
    'copy d3d9.dll',
  ],
  sourceUrl: 'https://github.com/gauthierpiarrette/highball-db/blob/x/a.json',
);

// The longest texts and every chip at once: what would overflow first.
final _long = 'A long note that takes up several lines on the screen. ' * 6;

/// An error whose text holds [_long], with a detail: its panel also shows
/// Copy details (L9).
final _error = AppError.corruptData(_long, detail: 'stderr: boom');
final _longName = 'a-bottle-with-a-very-very-long-name-${'x' * 28}';

/// A window tall enough for the whole bottle panel, with every hint above
/// its settings, so a tap reaches its tools.
const _tall = 2800.0;

/// Every hint a bottle can get at once, the anti-cheat one for a game with a
/// long title: the most a bottle's card and page show.
final _hints = [
  for (final hint in LogHint.values) RunHint.log(hint),
  RunHint.antiCheat(game: _long),
];

// The native engine (MA5).

const _rosetta = RuntimeInfo(kind: RuntimeKind.bodega, installed: true);

/// Mach9 not installed, with the pinned release's numbers.
const _mach9 = RuntimeInfo(
  kind: RuntimeKind.mach9,
  installed: false,
  latestVersion: '0.4.0',
  downloadBytes: 200499232,
  diskBytes: 1015000000,
  minimumMacos: '26.4',
);

/// Each state of the engine card (design §7), with what its state shows:
/// the runtime, the install in progress and its step.
final _engineStates = <String, BackendsState>{
  'not installed': _backends.copyWith(runtimes: const [_rosetta, _mach9]),
  'app found at the pin': _backends.copyWith(
    runtimes: [
      _rosetta,
      _mach9.copyWith(
        appPath: '/Applications/$_longName/Mach9.app',
        appVersion: '0.4.0',
      ),
    ],
  ),
  'app found newer': _backends.copyWith(
    runtimes: [
      _rosetta,
      _mach9.copyWith(appPath: '/Applications/Mach9.app', appVersion: '0.5.0'),
    ],
  ),
  'downloading': _backends.copyWith(
    runtimes: const [_rosetta, _mach9],
    busy: 'mach9',
    isDownloading: true,
    runtimeStep: Mach9Step.downloading,
    received: 100 << 20,
    total: 200 << 20,
  ),
  'a step': _backends.copyWith(
    runtimes: const [_rosetta, _mach9],
    busy: 'mach9',
    isDownloading: false,
    runtimeStep: Mach9Step.switching,
  ),
  'installed': _backends.copyWith(
    runtimes: [
      _rosetta,
      _mach9.copyWith(installed: true, version: '0.4.0'),
    ],
  ),
  'installed, not checked': _backends.copyWith(
    runtimes: [
      _rosetta,
      _mach9.copyWith(installed: true, version: '0.5.0', checked: false),
    ],
  ),
  'update available': _backends.copyWith(
    runtimes: [
      _rosetta,
      _mach9.copyWith(
        installed: true,
        version: '0.3.9',
        latestVersion: '0.4.0',
      ),
    ],
  ),
  // PA4: a ready Native bottle, and a check that ran with long logs.
  'installed, checked': _backends.copyWith(
    runtimes: [
      _rosetta,
      _mach9.copyWith(installed: true, version: '0.4.0'),
    ],
    nativeBottles: [_longName],
    results: {
      for (final name in mach9Checks)
        '$mach9Check:$name': [
          ProbeResult(
            bits: 64,
            d3d: '9',
            ok: name != 'wine',
            log: '/Users/$_longName/Library/$_longName/$name.log',
          ),
        ],
    },
  ),
  'macOS too old': _backends.copyWith(
    runtimes: [
      _rosetta,
      _mach9.copyWith(blocked: RuntimeBlock.macosTooOld),
    ],
  ),
};

/// A native bottle without Wine Mono (MA7).
BottleDetailState _nativeBottle() {
  final state = _bottle();
  return state.copyWith(
    detail: state.detail!.copyWith(
      runtime: RuntimeKind.mach9,
      monoMissing: true,
      backend: 'mtld3d',
      installedBackends: const ['wine', 'dxmt', 'mtld3d'],
    ),
  );
}

/// Every chip at once. Its prose comes from the ARBs by id (L16): a copy as
/// Steam, the catalog's longest, and one as `custom`, which has none.
const _app = CatalogApp(
  id: 'ea-app',
  title: 'Rockstar Games Launcher with a name that would not fit the card',
  status: CatalogStatus.reported,
  flaky: true,
  backend: 'dxmt',
  backendInstalled: true,
  sync: 'none',
  host: 'example.com',
  hasChecksum: false,
  source: {'repo': 'a/b', 'license': 'CC0-1.0', 'verified': null},
  bottle: 'ea-app',
);

final _catalog = CatalogState(
  isLoading: false,
  apps: [
    for (final id in ['steam', 'gog-galaxy', 'custom']) _app.copyWith(id: id),
  ],
  query: 'ro',
  antiCheat: [
    AntiCheatGame(
      title: 'Rogue with a really long title as well $_long',
      anticheats: const ['Easy Anti-Cheat', 'BattlEye', 'nProtect GameGuard'],
      verdict: AntiCheatVerdict.blocked,
    ),
  ],
  antiCheatError: const AppError.network(detail: 'no network'),
  error: _error,
);

List<LibraryApp> _apps(String bottle) => [
  for (var i = 0; i < 30; i++)
    LibraryApp(
      bottle: bottle,
      key: 'p/$i.exe',
      id: i.isEven ? 'steam' : 'custom',
      title: 'An application with a fairly long title too $i',
    ),
];

/// The messages of app_en.arb that a Spanish screen must not show: their
/// Spanish differs, so one on screen is an English literal left in the code
/// (L1). Messages with placeholders or ICU syntax cannot be matched as
/// literals, and a text that is also a Spanish message is not one.
final Set<String> _englishOnly = () {
  Map<String, dynamic> arb(String locale) =>
      jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
          as Map<String, dynamic>;
  final spanish = arb('es').values.toSet();
  return {
    for (final MapEntry(:key, :value) in arb('en').entries)
      if (!key.startsWith('@') &&
          value is String &&
          !value.contains('{') &&
          !spanish.contains(value))
        value,
  };
}();

/// Fails when a text, a text field or a tooltip on screen shows one of
/// [_englishOnly] (L1). Every `Text` builds a `RichText`, and a
/// `SelectableText` an `EditableText`.
void _expectNoEnglishLiterals(WidgetTester tester) {
  final shown = <String>{};
  void add(String? text) {
    if (text != null) shown.add(text.trim());
  }

  void addSpans(InlineSpan? span) => span?.visitChildren((child) {
    if (child is TextSpan) add(child.text);
    return true;
  });

  for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
    add(rich.text.toPlainText());
    addSpans(rich.text);
  }
  for (final field in tester.widgetList<EditableText>(
    find.byType(EditableText),
  )) {
    add(field.controller.text);
  }
  for (final tip in tester.widgetList<Tooltip>(find.byType(Tooltip))) {
    add(tip.message);
    add(tip.richMessage?.toPlainText());
    addSpans(tip.richMessage);
  }
  expect(
    shown.intersection(_englishOnly),
    isEmpty,
    reason: 'English messages of app_en.arb on a Spanish screen (L1)',
  );
}

/// Every kind of line of the Dependencies section, with long names.
final _dependencies = BottleDependencies(
  all: [
    const Dependency(
      id: 'vcrun2008',
      name: 'Visual C++ 2008',
      arch: Arch.x86,
      bytes: 4483040,
      status: DependencyStatus.installed,
    ),
    const Dependency(
      id: 'vcrun2022',
      name: 'Visual C++ 2015–2026',
      arch: Arch.x64,
      bytes: 18731856,
      status: DependencyStatus.notInstalled,
    ),
    // DA10: the longest line of the table, in Spanish above all.
    const Dependency(
      id: 'webview2',
      name: 'Microsoft Edge WebView2',
      arch: Arch.x64,
      bytes: 438710732,
      status: DependencyStatus.notInstalled,
    ),
  ],
  apps: [
    AppNeeds(
      key: 'b',
      title: _longName,
      dependencies: [
        const DependencyNeed(
          dependency: Dependency(
            id: 'vcrun2022',
            name: 'Visual C++ 2015–2026',
            arch: Arch.x64,
            bytes: 18731856,
            status: DependencyStatus.notInstalled,
          ),
          need: Need.optional,
          reason: NeedReason.imported,
          dll: 'vcruntime140_1.dll',
        ),
        const DependencyNeed(
          dependency: Dependency(
            id: 'vcrun2008',
            name: 'Visual C++ 2008',
            arch: Arch.x86,
            bytes: 4483040,
            status: DependencyStatus.installed,
          ),
          need: Need.recommended,
          reason: NeedReason.knownFix,
          fix: 'blur',
        ),
      ],
      settings: [
        const SettingNeed(
          fix: 'need-for-speed-most-wanted-2012',
          game: 'Need for Speed: Most Wanted (2012)',
          section: 'Sound',
          name: 'Reverb',
          value: '0',
          state: SettingState.notApplied,
        ),
        const SettingNeed(
          fix: 'other',
          game: 'Other',
          section: 'Video',
          name: 'Quality',
          value: '1',
          state: SettingState.noFile,
        ),
      ],
    ),
  ],
);

BottleDetailState _bottle({bool ready = true, List<LibraryApp>? apps}) =>
    BottleDetailState(
      isLoading: false,
      detail: BottleDetail(
        name: _longName,
        ready: ready,
        backend: 'dxmt',
        sync: 'msync',
        apps: apps ?? _apps(_longName),
        exceptions: [
          ProgramBackend(exe: '$_longName.exe', backend: 'd3dmetal'),
        ],
        logs: [
          BottleLogEntry(
            path: '/l/a.log',
            name: '$_longName.log',
            modified: DateTime(2026, 11, 4),
            exitCode: 42,
          ),
        ],
        installedBackends: const ['wine', 'dxmt', 'dxvk', 'd3dmetal'],
        // EA6: the Variables row with a count, and the removed apps row.
        env: const {'DXVK_HUD': 'fps', 'MTL_HUD_ENABLED': '1'},
        hiddenApps: [HiddenApp(key: 'steam:7', title: _longName)],
      ),
    );

/// A pad Bodega cannot open, by a long name, and no SDL2: the two issue cards
/// of a bottle's controllers section.
final _padIssues = GamepadsState(
  isLoading: false,
  report: GamepadReport(
    pads: [Gamepad(name: _longName, vid: '045e', pid: '028e', readable: false)],
    sdl: false,
    issues: [
      HostIssue(
        kind: HostIssueKind.padNoAccess,
        subject: _longName,
        command: 'sudo apt install steam-devices',
      ),
      const HostIssue(
        kind: HostIssueKind.noSdl,
        command: 'sudo apt install libsdl2-2.0-0',
      ),
    ],
  ),
);

final _backends = BackendsState(
  isLoading: false,
  backends: const [
    // Wine's is the longest role.
    BackendInfo(
      name: 'wine',
      installed: true,
      downloadable: false,
      role: BackendRole.everythingElse,
    ),
    BackendInfo(
      name: 'dxmt',
      installed: false,
      downloadable: true,
      role: BackendRole.dx10to11,
    ),
    BackendInfo(name: 'dxvk', installed: true, downloadable: true),
    BackendInfo(name: 'd3dmetal', installed: false, downloadable: false),
  ],
  bottles: const ['test'],
  releases: const [
    GptkRelease(version: '3.0', tested: true, url: 'https://x'),
    GptkRelease(version: '4.0', tested: false, url: 'https://y'),
  ],
  busy: 'dxmt',
  isDownloading: true,
  received: 1234000000,
  total: 2468000000,
  checking: 'dxvk',
  results: {
    'dxvk': [
      ProbeResult(bits: 64, d3d: '11', ok: true, log: '/l/$_longName.log'),
      ProbeResult(bits: 32, d3d: '11', ok: false, log: '/l/$_longName.log'),
    ],
  },
  error: _error,
);

/// A Ryujinx.app picked from a folder whose name never breaks, so that its
/// path takes 120 characters: the longest row of the Switch panel.
final _switchApp = '/Volumes/${'x' * 99}/Ryujinx.app';

/// Twelve Switch games with titles of 80 letters: the first one runs, and
/// the second is a native game in quarantine, which the panel notes.
final _switchGames = [
  for (var i = 0; i < 12; i++)
    SwitchGame(
      path: i == 1 ? '/g/game $i.app' : '/g/game $i.nsp',
      title: 'Game $i ${'with a long title ' * 5}'.substring(0, 80),
      native: i == 1,
      quarantined: i == 1,
    ),
];

/// The most the Switch page shows at once (SA21): every game above, and a
/// picked copy of the emulator in quarantine, with no keys and no firmware,
/// so every row, button and note of the panel shows.
final _switch = SwitchState(
  isLoading: false,
  status: SwitchStatus(
    emulator: 'Ryubing',
    appName: 'Ryujinx.app',
    page: 'https://ryujinx.app/download',
    install: EmulatorInstall(
      app: _switchApp,
      version: '1.3.3',
      picked: true,
      quarantined: true,
    ),
    keys: false,
    firmware: false,
    extensions: const ['xci', 'nsp', 'pfs0', 'nca', 'nro', 'nso'],
  ),
  games: _switchGames,
  running: {_switchGames.first.path: '/l/a.log'},
);

void main() {
  final en = lookupAppL10n(const Locale('en'));
  late _MockCatalog catalog;
  late _MockInstall install;
  late _MockUpdate updates;
  late _MockLibrary library;
  late _MockBackends backends;
  late _MockBottles bottles;
  late _MockTheme appearance;
  late _MockBottle bottle;
  late _MockAddApp addApp;
  late _MockSections sections;
  late _MockGamepads gamepads;
  late _MockViewMode viewMode;
  late _MockLocale language;
  late _MockSetup setup;
  late _MockSwitch switchGames;
  late _MockStorage storage;
  late _MockDependencies dependencies;
  late _MockAppGames appGames;
  late _MockGames games;
  late _MockGameDetail gameDetail;
  late _MockLan lan;

  /// The room the LAN switch's note reads (LN8).
  void showLan(LanRoomState state) =>
      whenListen(lan, const Stream<LanRoomState>.empty(), initialState: state);

  void showBottle(BottleDetailState state) => whenListen(
    bottle,
    const Stream<BottleDetailState>.empty(),
    initialState: state,
  );

  void showSetup(SetupState state) =>
      whenListen(setup, const Stream<SetupState>.empty(), initialState: state);

  /// PW5: the bottle's Advanced section, folded by default, open.
  void openAdvanced() => whenListen(
    sections,
    const Stream<SectionsState>.empty(),
    initialState: const SectionsState(collapsed: {'advanced'}),
  );

  void showLibrary(LibraryState state) => whenListen(
    library,
    const Stream<LibraryState>.empty(),
    initialState: state,
  );

  void showSwitch(SwitchState state) => whenListen(
    switchGames,
    const Stream<SwitchState>.empty(),
    initialState: state,
  );

  setUp(() {
    lan = _MockLan();
    showLan(const LanRoomState());
    appGames = _MockAppGames();
    whenListen(
      appGames,
      const Stream<AppGamesState>.empty(),
      initialState: AppGamesState(
        bottle: _longName,
        isLoading: false,
        apps: [
          AppGame(
            key: 'steam:1',
            title: _longGame.title,
            config: _longGame,
            by: GameMatchKind.title,
            backend: 'd3dmetal',
            origin: BackendOrigin.config,
            steps: _longGame.steps,
            requires: _longGame.requires,
            verdict: GameVerdict.playable,
          ),
          const AppGame(
            key: 'other.exe',
            title: 'Other',
            backend: 'wine',
            origin: BackendOrigin.auto,
            graphics: ExeGraphics(bits: 32, directx: 'DX9'),
          ),
        ],
      ),
    );
    games = _MockGames();
    whenListen(
      games,
      const Stream<GamesState>.empty(),
      initialState: GamesState(isLoading: false, games: [_longGame]),
    );
    gameDetail = _MockGameDetail();
    whenListen(
      gameDetail,
      const Stream<GameDetailState>.empty(),
      initialState: GameDetailState(isLoading: false, game: _longGame),
    );
    backends = _MockBackends();
    bottles = _MockBottles();
    bottle = _MockBottle();
    addApp = _MockAddApp();
    catalog = _MockCatalog();
    install = _MockInstall();
    updates = _MockUpdate();
    when(() => updates.state).thenReturn(const UpdateState());
    library = _MockLibrary();
    sections = _MockSections();
    setup = _MockSetup();
    gamepads = _MockGamepads();
    when(() => gamepads.state)
        .thenReturn(const GamepadsState(isLoading: false));
    showSetup(const SetupState(isChecking: false, runtime: true));
    whenListen(
      backends,
      const Stream<BackendsState>.empty(),
      initialState: _backends,
    );
    whenListen(
      bottles,
      const Stream<BottlesState>.empty(),
      initialState: BottlesState(
        isLoading: false,
        bottles: [Bottle(name: _longName, ready: true)],
      ),
    );
    viewMode = _MockViewMode();
    whenListen(
      viewMode,
      const Stream<ViewModeState>.empty(),
      initialState: const ViewModeState(),
    );
    appearance = _MockTheme();
    whenListen(
      appearance,
      const Stream<ThemeState>.empty(),
      initialState: const ThemeState(),
    );
    language = _MockLocale();
    whenListen(
      language,
      const Stream<LocaleState>.empty(),
      initialState: const LocaleState(),
    );
    whenListen(
      sections,
      const Stream<SectionsState>.empty(),
      initialState: const SectionsState(),
    );
    whenListen(
      catalog,
      const Stream<CatalogState>.empty(),
      initialState: _catalog,
    );
    whenListen(
      install,
      const Stream<InstallState>.empty(),
      initialState: const InstallState(),
    );
    // The bottle's runtimes and needs, with the longest names and a job in
    // progress: what would overflow first in its section (DA7).
    dependencies = _MockDependencies();
    whenListen(
      dependencies,
      const Stream<DependenciesState>.empty(),
      initialState: DependenciesState(
        bottles: {_longName: _dependencies},
        phase: DependencyPhase.downloading,
        bottle: _longName,
        item: const NeedItem.runtime('vcrun2022', Arch.x64),
        received: 9000000,
        total: 18731856,
      ),
    );
    // Loaded, with nothing in it: no spinner keeps a frame waiting.
    // A long path and a full cache: what would overflow first (V15).
    storage = _MockStorage();
    whenListen(
      storage,
      const Stream<StorageState>.empty(),
      initialState: StorageState(
        folder: '/Users/$_longName/Library/Application Support/Bodega',
        downloads: 12345678901,
        next: '/Volumes/$_longName/Bodega',
        custom: true,
      ),
    );
    switchGames = _MockSwitch();
    showSwitch(const SwitchState(isLoading: false));
    showBottle(_bottle());
    showLibrary(
      LibraryState(
        isLoading: false,
        apps: [
          LibraryApp(bottle: 'steam', key: 's', id: 'steam', title: _app.title),
          const LibraryApp(
            bottle: 'steam',
            key: 'steam:1',
            id: 'steam-game',
            title: 'Muck',
          ),
          const LibraryApp(
            bottle: 'blur',
            key: 'b',
            id: 'custom',
            title: 'Blur',
          ),
        ],
        open: {'steam', _longName},
        running: {
          'steam': {'s', 'steam:1'},
        },
        hints: {'steam': _hints, _longName: _hints},
      ),
    );
  });

  List<BlocProvider> providers() => [
    BlocProvider<CatalogBloc>.value(value: catalog),
    BlocProvider<InstallBloc>.value(value: install),
    BlocProvider<UpdateBloc>.value(value: updates),
    BlocProvider<LibraryBloc>.value(value: library),
    BlocProvider<BackendsBloc>.value(value: backends),
    BlocProvider<BottlesBloc>.value(value: bottles),
    BlocProvider<BottleDetailBloc>.value(value: bottle),
    BlocProvider<AddAppBloc>.value(value: addApp),
    BlocProvider<SectionsBloc>.value(value: sections),
    BlocProvider<GamepadsBloc>.value(value: gamepads),
    BlocProvider<ViewModeBloc>.value(value: viewMode),
    BlocProvider<LocaleBloc>.value(value: language),
    BlocProvider<ThemeBloc>.value(value: appearance),
    BlocProvider<SetupBloc>.value(value: setup),
    BlocProvider<SwitchBloc>.value(value: switchGames),
    BlocProvider<DependenciesBloc>.value(value: dependencies),
    BlocProvider<AppGamesBloc>.value(value: appGames),
    BlocProvider<GamesBloc>.value(value: games),
    BlocProvider<GameDetailBloc>.value(value: gameDetail),
    BlocProvider<StorageBloc>.value(value: storage),
    BlocProvider<LanBloc>.value(value: lan),
  ];

  // [width] is the window's: the sidebar takes its part, as in the app. In
  // Spanish, the page must also show no English message of the ARBs (L1).
  Future<void> pump(
    WidgetTester tester,
    double width,
    Widget page, {
    double height = 480,
    bool light = false,
    Locale locale = const Locale('en'),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, height);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: providers(),
        child: wrapApp(
          Row(
            children: [
              SizedBox(width: width > 800 ? 220 : 68),
              Expanded(child: page),
            ],
          ),
          locale: locale,
          theme: light ? AppTheme.getLightTheme() : AppTheme.getDarkTheme(),
          breakpoints: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (locale.languageCode == 'es') _expectNoEnglishLiterals(tester);
  }

  Widget bottleView() => BottleDetailView(name: _longName);

  // KA7: with nothing focused, the page keys scroll the page's own list.
  testWidgets('Page Down, End and Home scroll Settings with nothing focused', (
    tester,
  ) async {
    // The page has a spinner that never settles: the scroll's own animation
    // ends well within a second.
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await pump(tester, 720, const BackendsPage());
    ScrollPosition position() =>
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(position().pixels, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await settle();
    expect(position().pixels, greaterThan(position().viewportDimension / 2));
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await settle();
    expect(position().pixels, position().maxScrollExtent);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await settle();
    expect(position().pixels, 0);
  }, variant: TargetPlatformVariant.desktop());

  // F-10: "Ejecutar con op…" was cut off on the bottle's panel at 1338 px.
  // The test font's letters are as wide as they are tall, so only English
  // is measured here; in SF Pro 13 the Spanish label's two lines are 77 and
  // 67 px wide, within the 79 px the label has at 1150 px.
  testWidgets("the bottle panel's quick actions wrap, and are not cut off", (
    tester,
  ) async {
    for (final width in [1338.0, 1921.0]) {
      await pump(tester, width, bottleView(), height: 1200);
      final text = find.text(en.bottleRunWithOptions);
      expect(
        tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
        isFalse,
        reason: 'at $width',
      );
    }
  });

  testWidgets('every page has one list for the page keys (KA7)', (
    tester,
  ) async {
    showSwitch(_switch);
    for (final width in [720.0, 1150.0]) {
      for (final page in [
        const LibraryPage(),
        bottleView(),
        const GamesView(),
        GameDetailView(id: _longGame.id),
        const SwitchPage(),
        const BackendsPage(),
      ]) {
        await pump(tester, width, page);
        final primary = PrimaryScrollController.of(
          tester.element(find.byType(page.runtimeType)),
        );
        expect(
          primary.positions,
          hasLength(1),
          reason: '${page.runtimeType} at $width',
        );
      }
    }
  }, variant: TargetPlatformVariant.desktop());

  // There is no switch yet, but the light theme must be ready for one.
  testWidgets('every screen renders with the light theme', (tester) async {
    showSwitch(_switch);
    for (final width in [720.0, 1150.0]) {
      await pump(tester, width, const CatalogPage(), light: true);
      await pump(tester, width, const LibraryPage(), light: true);
      await pump(tester, width, bottleView(), light: true);
      await pump(tester, width, const SwitchPage(), light: true);
      await pump(tester, width, const BackendsPage(), light: true);
    }
    final context = tester.element(find.byType(BackendsPage));
    expect(Theme.of(context).brightness, Brightness.light);
  });

  // The minimum window, the narrowest with two catalog columns, the default
  // one, and a big one, each in English and in Spanish (N11, L18).
  for (final locale in const [Locale('en'), Locale('es')]) {
    final lang = '(${locale.languageCode})';
    for (final width in [720.0, 801.0, 1150.0, 1921.0]) {
      // Every case below pumps through this: its width, in its language.
      Future<void> pumpAt(WidgetTester tester, Widget page) =>
          pump(tester, width, page, locale: locale);

      testWidgets('nothing overflows at $width px $lang', (tester) async {
        await pumpAt(tester, const CatalogPage());
        await pumpAt(tester, const CatalogDetailPage(id: 'steam'));
        await pumpAt(tester, const LibraryPage());
        await pumpAt(tester, bottleView());
        await pumpAt(tester, const BackendsPage());
        await pumpAt(tester, const GamesView());
        await pumpAt(tester, GameDetailView(id: _longGame.id));
        // windows-rooms WR7: Windows' window, without and with the service.
        for (final installed in [false, true]) {
          showLan(
            LanRoomState(checked: true, installed: installed, reinstall: true),
          );
          await pumpAt(tester, const RoomsShell());
        }
      });

      // F-12: a playable game's page leads to its bottles, long names too.
      testWidgets("a game's Play section fits at $width px $lang", (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        whenListen(
          gameDetail,
          const Stream<GameDetailState>.empty(),
          initialState: GameDetailState(
            isLoading: false,
            game: _longGame.copyWith(steam: 1, antiCheatVerdict: null),
          ),
        );
        showLibrary(
          LibraryState(
            isLoading: false,
            apps: [
              for (final bottle in ['steam', _longName])
                LibraryApp(
                  bottle: bottle,
                  key: 'steam:1',
                  id: 'steam-game',
                  title: 'Muck',
                ),
            ],
          ),
        );
        await pumpAt(tester, GameDetailView(id: _longGame.id));
        // One button for each bottle that has it.
        expect(find.byIcon(Icons.wine_bar_rounded), findsNWidgets(2));
        expectNamedTapTargets(tester, 'Play');
        handle.dispose();
      });

      // KA2: on every screen, every control a user can tap has a name.
      testWidgets('every tappable control is named at $width px $lang', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        showSwitch(_switch);
        for (final page in [
          const CatalogPage(),
          const CatalogDetailPage(id: 'steam'),
          const LibraryPage(),
          bottleView(),
          const BackendsPage(),
          const GamesView(),
          GameDetailView(id: _longGame.id),
          const SwitchPage(),
        ]) {
          await pumpAt(tester, page);
          expectNamedTapTargets(tester, '${page.runtimeType}');
        }
        showLan(
          const LanRoomState(checked: true, installed: true, reinstall: true),
        );
        await pumpAt(tester, const RoomsShell());
        expectNamedTapTargets(tester, 'RoomsShell');
        handle.dispose();
      });

      testWidgets('an empty or incomplete bottle fits at $width px $lang', (
        tester,
      ) async {
        showBottle(_bottle(ready: false, apps: const []));
        await pumpAt(tester, bottleView());
      });

      testWidgets('an empty library fits at $width px $lang', (tester) async {
        whenListen(
          library,
          const Stream<LibraryState>.empty(),
          initialState: const LibraryState(),
        );
        await pumpAt(tester, const LibraryPage());
      });

      testWidgets('PW1 the empty library says what a bottle is, at $width px '
          '$lang', (tester) async {
        final l10n = lookupAppL10n(locale);
        whenListen(
          library,
          const Stream<LibraryState>.empty(),
          initialState: const LibraryState(isLoading: false),
        );
        await pumpAt(tester, const LibraryPage());
        expect(
          find.textContaining(l10n.bottleExplained, findRichText: true),
          findsOneWidget,
        );
      });

      testWidgets('PW3, PW4 the catalog explains sync, and names its backend '
          'plainly, at $width px $lang', (tester) async {
        final l10n = lookupAppL10n(locale);
        await pumpAt(tester, const CatalogDetailPage(id: 'steam'));
        expect(find.text(l10n.catalogSyncExplained), findsOneWidget);
        expect(find.textContaining(' · ', findRichText: true), findsWidgets);
      });

      testWidgets('a bottle with its sections folded fits at $width px $lang', (
        tester,
      ) async {
        whenListen(
          sections,
          const Stream<SectionsState>.empty(),
          initialState: const SectionsState(
            collapsed: {'actions', 'settings', 'details'},
          ),
        );
        await pumpAt(tester, bottleView());
      });

      testWidgets("a bottle's dependencies fit at $width px $lang", (
        tester,
      ) async {
        await pumpAt(tester, bottleView());
        final title = find.text(lookupAppL10n(locale).depsTitle);
        // The page's own width, beside the side bar, decides its layout.
        if (width - (width > 800 ? 220 : 68) < BottleDetailView.wideFrom) {
          // Narrow, the panel goes under the apps, built once it scrolls near.
          await tester.scrollUntilVisible(
            title,
            300,
            scrollable: find.byType(Scrollable).first,
          );
        } else {
          await tester.ensureVisible(title);
        }
        await tester.pump();
        expect(
          find.text(lookupAppL10n(locale).depsAllRuntimes),
          findsOneWidget,
        );
      });

      testWidgets('the dialog of what an app needs fits at $width px $lang', (
        tester,
      ) async {
        await pumpAt(
          tester,
          Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.add_rounded),
              onPressed: () => showNeedsDialog(
                context,
                bottle: _longName,
                needs: _dependencies.apps.single,
              ),
            ),
          ),
        );
        await tester.tap(find.byIcon(Icons.add_rounded));
        await tester.pumpAndSettle();
        expect(find.byType(NeedsDialog), findsOneWidget);
      });

      testWidgets("a bottle's controller issues fit at $width px $lang", (
        tester,
      ) async {
        showBottle(_bottle(apps: const []));
        when(() => gamepads.state).thenReturn(_padIssues);
        await pumpAt(tester, bottleView());
        // Narrow, the panel goes under the apps, in a list that builds it
        // only once it scrolls near.
        final title = find.text(
          lookupAppL10n(locale).issuePadNoAccessTitle(_longName),
        );
        await tester.scrollUntilVisible(
          title,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        // The pad is named, in the active language (E15), and its cards show
        // no English message (L1).
        expect(title, findsOneWidget);
        if (locale.languageCode == 'es') _expectNoEnglishLiterals(tester);
      });

      testWidgets('running with options fits at $width px $lang', (
        tester,
      ) async {
        final options = _MockRunOptions();
        whenListen(
          options,
          const Stream<RunOptionsState>.empty(),
          initialState: RunOptionsState(
            bottle: 'steam',
            program: '/g/$_longName$_longName.exe',
            env: 'A=1',
            save: true,
            error: _error,
          ),
        );
        await pumpAt(
          tester,
          BlocProvider<RunOptionsBloc>.value(
            value: options,
            child: const RunOptionsDialog(backends: ['dxmt', 'dxvk']),
          ),
        );
        // PW3: what Graphics is, under its picker.
        expect(
          find.text(lookupAppL10n(locale).graphicsExplained),
          findsOneWidget,
        );
      });

      for (final step in [
        AddAppStep.form,
        AddAppStep.installing,
        AddAppStep.pickInstalled,
      ]) {
        testWidgets('adding an app at ${step.name} fits at $width px $lang', (
          tester,
        ) async {
          whenListen(
            addApp,
            const Stream<AddAppState>.empty(),
            initialState: AddAppState(
              step: step,
              bottle: 'games',
              exe: '/g/$_longName$_longName.exe',
              title: 'Blur',
              error: _error,
            ),
          );
          await pumpAt(tester, const AddAppDialog(native: false));
        });
      }

      for (final phase in [
        InstallPhase.downloading,
        InstallPhase.installing,
        InstallPhase.done,
        InstallPhase.failed,
      ]) {
        testWidgets('the ${phase.name} panel fits at $width px $lang', (
          tester,
        ) async {
          whenListen(
            install,
            const Stream<InstallState>.empty(),
            initialState: InstallState(
              phase: phase,
              app: _app,
              received: 150 << 20,
              total: 300 << 20,
              // The longest step: it names the app and two syncs.
              step: InstallStep.syncMismatch(_long),
              error: _error,
              bottleLeft: phase == InstallPhase.failed,
            ),
          );
          await pumpAt(
            tester,
            const Scaffold(
              body: Column(
                children: [
                  Expanded(child: SizedBox.expand()),
                  InstallPanel(),
                ],
              ),
            ),
          );
          // MB of 10^6 bytes (L13): 150 × 2^20 bytes are 157 MB.
          if (phase == InstallPhase.downloading) {
            expect(find.textContaining('157 MB'), findsOneWidget);
            expect(find.textContaining('150 MB'), findsNothing);
          }
          // The app is installed: the catalog chip's word, for the same app
          // (L15).
          if (phase == InstallPhase.done) {
            expect(
              find.text(lookupAppL10n(locale).catalogAppInstalled),
              findsOneWidget,
            );
          }
        });
      }

      testWidgets('a D3DMetal import fits at $width px $lang', (tester) async {
        whenListen(
          backends,
          const Stream<BackendsState>.empty(),
          initialState: _backends.copyWith(
            busy: 'd3dmetal',
            isDownloading: false,
            // The longest step.
            gptkStep: GptkStep.acceptLicense,
          ),
        );
        // Tall enough for the list to build D3DMetal's card, the last one.
        await pump(
          tester,
          width,
          const BackendsPage(),
          height: 3000,
          locale: locale,
        );
        expect(
          find.text(lookupAppL10n(locale).stepGptkAcceptLicense),
          findsOneWidget,
        );
      });

      for (final MapEntry(key: name, value: state) in _engineStates.entries) {
        testWidgets('the engine card $name fits at $width px $lang', (
          tester,
        ) async {
          final l10n = lookupAppL10n(locale);
          whenListen(
            backends,
            const Stream<BackendsState>.empty(),
            initialState: state,
          );
          // Tall enough for the list to build the heading under the card.
          await pump(
            tester,
            width,
            const BackendsPage(),
            height: 3000,
            locale: locale,
          );
          expect(find.text(l10n.engineNativeTitle), findsOneWidget);
          // Never a backend's card, and the Rosetta heading above those.
          expect(find.text(l10n.backendsRosettaGraphics), findsOneWidget);
          if (name == 'macOS too old') {
            expect(find.text(l10n.engineNeedsMacos('26.4')), findsOneWidget);
            expect(
              find.descendant(
                of: find.byType(EngineCard),
                matching: find.text(l10n.commonInstall),
              ),
              findsNothing,
            );
          }
          if (name == 'not installed') {
            final box = find.widgetWithText(
              CheckboxListTile,
              l10n.engineDeleteDmg,
            );
            expect(box, findsOneWidget);
            expect(tester.widget<CheckboxListTile>(box).value, isTrue);
          }
          // F-15: no dmg to delete when the found app is copied.
          if (name == 'installed' || name == 'app found at the pin') {
            expect(find.text(l10n.engineDeleteDmg), findsNothing);
          }
          if (name == 'a step') {
            expect(find.text(l10n.engineStepSwitching), findsOneWidget);
          }
          if (name == 'downloading') {
            expect(find.text(l10n.commonCancel), findsOneWidget);
          }
          if (name == 'update available') {
            expect(find.text(l10n.engineUpdate('0.4.0')), findsOneWidget);
          }
          if (name == 'installed') {
            expect(find.text(l10n.engineCheckNoBottle), findsOneWidget);
          }
          if (name == 'installed, checked') {
            expect(
              find.descendant(
                of: find.byType(EngineCard),
                matching: find.text(l10n.backendCheck),
              ),
              findsOneWidget,
            );
            expect(find.text('mtld3d'), findsOneWidget);
            expect(find.text(l10n.backendCheckFailed), findsOneWidget);
          }
        });
      }

      testWidgets('a native bottle without Wine Mono fits at $width px $lang', (
        tester,
      ) async {
        final l10n = lookupAppL10n(locale);
        showBottle(_nativeBottle());
        await pump(tester, width, bottleView(), height: _tall, locale: locale);
        final install = find.text(l10n.bottleInstallMono);
        await tester.scrollUntilVisible(
          install,
          300,
          scrollable: find.byType(Scrollable).last,
        );
        expect(install, findsOneWidget);
        expect(find.text(l10n.bottleMonoMissing), findsOneWidget);
        expect(find.byTooltip(l10n.bottleEngine), findsOneWidget);
        expect(find.text(l10n.engineNativeChip), findsOneWidget);
        // Rosetta's own options are not offered (MA7).
        expect(find.text(l10n.bottleAvx), findsNothing);
        expect(find.text('DLSS'), findsNothing);
        // PA1: the retina dropdown stands for the high-res switch.
        expect(find.text(l10n.bottleRetina), findsOneWidget);
        expect(find.text(l10n.bottleHighRes), findsNothing);
        // EM3: a Native bottle moves back to Rosetta.
        expect(find.text(l10n.bottleMoveToNative), findsNothing);
        expect(find.text(l10n.bottleMoveToRosetta), findsOneWidget);
        expect(find.text(l10n.bottleMoveToRosettaNote), findsOneWidget);
        if (locale.languageCode == 'es') _expectNoEnglishLiterals(tester);
      });

      testWidgets('a Rosetta bottle that can move fits at $width px $lang', (
        tester,
      ) async {
        final l10n = lookupAppL10n(locale);
        final state = _bottle();
        showBottle(
          state.copyWith(detail: state.detail!.copyWith(nativeInstalled: true)),
        );
        await pump(tester, width, bottleView(), height: _tall, locale: locale);
        expect(find.text(l10n.bottleMoveToNative), findsOneWidget);
        expect(find.text(l10n.bottleMoveToNativeNote), findsOneWidget);
      });

      testWidgets('a bottle moving to Native fits at $width px $lang', (
        tester,
      ) async {
        final l10n = lookupAppL10n(locale);
        final state = _bottle();
        showBottle(
          state.copyWith(
            detail: state.detail!.copyWith(nativeInstalled: true),
            moveStep: NativeMoveStep.copying,
          ),
        );
        await pump(tester, width, bottleView(), height: _tall, locale: locale);
        expect(find.text(l10n.moveStepCopying), findsOneWidget);
        expect(find.text(l10n.bottleMoveToNative), findsNothing);
      });

      testWidgets('a bottle moving to Rosetta fits at $width px $lang', (
        tester,
      ) async {
        final l10n = lookupAppL10n(locale);
        showBottle(
          _nativeBottle().copyWith(
            moveStep: NativeMoveStep.finishing,
            moveTarget: RuntimeKind.bodega,
          ),
        );
        await pump(tester, width, bottleView(), height: _tall, locale: locale);
        expect(find.text(l10n.moveStepFinishingRosetta), findsOneWidget);
        expect(find.text(l10n.bottleMoveToRosetta), findsNothing);
      });

      testWidgets('the ports dialog fits, and names its buttons, at $width '
          'px $lang', (tester) async {
        final l10n = lookupAppL10n(locale);
        final handle = tester.ensureSemantics();
        final ports = _MockPorts();
        whenListen(
          ports,
          const Stream<PortsState>.empty(),
          initialState: PortsState(
            bottle: 'steam',
            exe: r'C:\x\nothing.exe',
            isLoading: false,
            ports: _longPorts,
          ),
        );
        await pump(
          tester,
          width,
          BlocProvider<PortsBloc>.value(
            value: ports,
            child: PortsDialog(
              app: LibraryApp(
                bottle: 'steam',
                key: 's',
                id: 'steam',
                title: _longName,
                exe: r'C:\x\nothing.exe',
              ),
            ),
          ),
          height: 1200,
          locale: locale,
        );
        expect(find.text(l10n.portsTitle(_longName)), findsOneWidget);
        expect(find.text(l10n.portsListening), findsOneWidget);
        expect(find.text(l10n.portsConnections), findsNWidgets(2));
        expect(find.text(l10n.portsServerHint), findsOneWidget);
        expect(find.byTooltip(l10n.portsOpenBrowser), findsNWidgets(2));
        expectNamedTapTargets(tester, 'PortsDialog');
        handle.dispose();
      });

      testWidgets('the Native engine options fit at $width px $lang', (
        tester,
      ) async {
        final l10n = lookupAppL10n(locale);
        await pump(
          tester,
          width,
          NativeOptionsDialog(
            app: LibraryApp(
              bottle: _longName,
              key: 'steam:9',
              id: 'steam-game',
              title: _longName,
              nativeEngine: true,
              nativeOptions: const {NativeOption.largeAddressAware},
            ),
          ),
          height: 1200,
          locale: locale,
        );
        expect(find.text(l10n.nativeOptionsTitle(_longName)), findsOneWidget);
        expect(find.byType(SwitchListTile), findsNWidgets(7));
      });

      testWidgets(
        'the catalog detail with its engine fits at $width px $lang',
        (tester) async {
          final l10n = lookupAppL10n(locale);
          whenListen(
            catalog,
            const Stream<CatalogState>.empty(),
            initialState: _catalog.copyWith(
              nativeUsable: true,
              // Not installed yet, so its page offers the install.
              apps: [_app.copyWith(id: 'steam', bottle: null)],
            ),
          );
          await pump(
            tester,
            width,
            const CatalogDetailPage(id: 'steam'),
            height: 3000,
            locale: locale,
          );
          expect(find.text(l10n.catalogEngine), findsOneWidget);
          expect(find.text(l10n.engineNative), findsOneWidget);
        },
      );

      testWidgets('the language menu fits at $width px $lang', (tester) async {
        // At the foot of a column, as in the side bar.
        await pumpAt(
          tester,
          BlocProvider<LocaleBloc>.value(
            value: language,
            child: const Align(
              alignment: Alignment.bottomLeft,
              child: SizedBox(width: 220, child: LanguageMenu(expanded: true)),
            ),
          ),
        );
        await tester.tap(find.byIcon(Icons.translate_rounded));
        await tester.pumpAndSettle();
        // Its three entries on screen.
        for (final name in [
          lookupAppL10n(locale).languageSystem,
          LanguageMenu.english,
          LanguageMenu.spanish,
        ]) {
          expect(find.text(name).hitTestable(), findsOneWidget);
        }
      });

      // switch-support SA21: the Switch page at its fullest, then each
      // setup step's widest state (switch-setup SS11): nothing found, keys
      // found in a long folder, no games yet, and ready.
      testWidgets('the Switch page fits at $width px $lang', (tester) async {
        final handle = tester.ensureSemantics();
        final l10n = lookupAppL10n(locale);
        final found = l10n.switchEmulatorFound('Ryubing', '1.3.3', _switchApp);
        final emulatorNote = l10n.switchQuarantineNote('Ryubing');
        final gameNote = l10n.switchQuarantineNote(_switchGames[1].title);
        final folder =
            '/Users/someone/Downloads/${'A folder with a long name ' * 4}';
        final setUp = _switch.status!.copyWith(keys: true, firmware: true);

        // Each state, and what it shows that takes the most room: the
        // panel's steps and notes, and the empty state.
        for (final (state, shows) in [
          (_switch, [found, emulatorNote, gameNote]),
          (
            _switch.copyWith(status: _switch.status!.copyWith(install: null)),
            [
              l10n.switchEmulatorMissing('Ryubing'),
              l10n.switchDownloadEmulator('Ryubing'),
              l10n.switchAfterDownload('Ryujinx.app'),
              l10n.switchNativeNoSteps,
              gameNote,
            ],
          ),
          (
            _switch.copyWith(keysFolder: folder),
            [l10n.switchKeysFound(folder), l10n.switchUseFoundKeys],
          ),
          (
            _switch.copyWith(status: setUp, games: const [], running: const {}),
            [l10n.switchEmptyTitle, l10n.switchGamesHelp, found, emulatorNote],
          ),
          (
            _switch.copyWith(status: setUp),
            [l10n.switchReady('Ryubing'), found, emulatorNote, gameNote],
          ),
        ]) {
          showSwitch(state);
          // A fresh tree, so the page shows this state.
          await tester.pumpWidget(const SizedBox());
          await pumpAt(tester, const SwitchPage());
          // Narrow, the panel goes under the games, in a list that builds it
          // only once it scrolls near.
          await tester.scrollUntilVisible(
            find.text(l10n.switchFullScreen),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          for (final text in shows) {
            expect(find.text(text), findsOneWidget, reason: text);
          }
          expectNamedTapTargets(tester, 'SwitchPage');
          if (locale.languageCode == 'es') _expectNoEnglishLiterals(tester);
        }
        handle.dispose();
      });
    }
  }

  // An error's detail is copied, never shown (L9): each error panel of design
  // §6 shows one failure, with a tool's stderr as its detail and without.
  group('copy details (L9)', () {
    const detail = 'stderr: boom';
    const failed = AppError.processFailed('/usr/bin/hdiutil', 1);
    const withDetail = AppError.processFailed(
      '/usr/bin/hdiutil',
      1,
      detail: detail,
    );

    /// Pumps [page] in the narrowest window, tall enough for each panel.
    Future<void> pumpPanel(WidgetTester tester, Widget page, Locale locale) =>
        pump(tester, 720, page, height: 1200, locale: locale);

    /// Each error panel, showing an error where the user sees it.
    final panels =
        <String, Future<void> Function(WidgetTester, AppError, Locale)>{
          'the install panel': (tester, error, locale) {
            whenListen(
              install,
              const Stream<InstallState>.empty(),
              initialState: InstallState(
                phase: InstallPhase.failed,
                app: _app,
                error: error,
              ),
            );
            return pumpPanel(
              tester,
              const Scaffold(
                body: Column(
                  children: [
                    Expanded(child: SizedBox.expand()),
                    InstallPanel(),
                  ],
                ),
              ),
              locale,
            );
          },
          'the Backends page': (tester, error, locale) {
            whenListen(
              backends,
              const Stream<BackendsState>.empty(),
              initialState: BackendsState(isLoading: false, error: error),
            );
            return pumpPanel(tester, const BackendsPage(), locale);
          },
          'the catalog': (tester, error, locale) {
            whenListen(
              catalog,
              const Stream<CatalogState>.empty(),
              initialState: CatalogState(isLoading: false, error: error),
            );
            return pumpPanel(tester, const CatalogPage(), locale);
          },
          'the setup page': (tester, error, locale) {
            showSetup(
              SetupState(isChecking: false, runtime: true, error: error),
            );
            return pumpPanel(tester, const SetupPage(), locale);
          },
          'the new-bottle dialog': (tester, error, locale) {
            final newBottle = _MockNewBottle();
            whenListen(
              newBottle,
              const Stream<NewBottleState>.empty(),
              initialState: NewBottleState(name: 'games', error: error),
            );
            return pumpPanel(
              tester,
              BlocProvider<NewBottleBloc>.value(
                value: newBottle,
                child: const NewBottleDialog(),
              ),
              locale,
            );
          },
          'running with options': (tester, error, locale) {
            final options = _MockRunOptions();
            whenListen(
              options,
              const Stream<RunOptionsState>.empty(),
              initialState: RunOptionsState(
                bottle: 'steam',
                program: '/g/Blur.exe',
                error: error,
              ),
            );
            return pumpPanel(
              tester,
              BlocProvider<RunOptionsBloc>.value(
                value: options,
                child: const RunOptionsDialog(backends: ['dxvk']),
              ),
              locale,
            );
          },
          'the add-app dialog': (tester, error, locale) {
            whenListen(
              addApp,
              const Stream<AddAppState>.empty(),
              initialState: AddAppState(bottle: 'games', error: error),
            );
            return pumpPanel(tester, const AddAppDialog(native: false), locale);
          },
          // The catalog's own error, on the tab that lists it when it could
          // not load.
          "the add-app dialog's catalog tab": (tester, error, locale) async {
            whenListen(
              catalog,
              const Stream<CatalogState>.empty(),
              initialState: CatalogState(isLoading: false, error: error),
            );
            whenListen(
              addApp,
              const Stream<AddAppState>.empty(),
              initialState: const AddAppState(bottle: 'games'),
            );
            await pumpPanel(tester, const AddAppDialog(native: false), locale);
            await tester.tap(find.text(lookupAppL10n(locale).addAppTabOthers));
            await tester.pump();
          },
        };

    /// What the app puts on the clipboard while the test runs.
    List<Object?> clipboard(WidgetTester tester) {
      final copied = <Object?>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text']);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      return copied;
    }

    // The native engine's errors (MA3), where its card shows them.
    for (final error in const [
      AppError.runtimeNotInstalled(RuntimeKind.mach9, detail: detail),
      AppError.runtimeUnavailable(
        RuntimeKind.mach9,
        RuntimeBlock.macosTooOld,
        detail: detail,
      ),
      AppError.runtimeNotTrusted('/Applications/Mach9.app', detail: detail),
      AppError.runtimeTooOld('0.3.2', '0.4.0', detail: detail),
      AppError.backendNotForRuntime('dxvk', RuntimeKind.mach9, detail: detail),
    ]) {
      testWidgets('the Backends page copies the detail of $error', (
        tester,
      ) async {
        final copied = clipboard(tester);
        whenListen(
          backends,
          const Stream<BackendsState>.empty(),
          initialState: BackendsState(isLoading: false, error: error),
        );
        await pumpPanel(tester, const BackendsPage(), const Locale('es'));
        final l10n = lookupAppL10n(const Locale('es'));
        expect(find.text(error.localized(l10n)), findsOneWidget);
        expect(find.textContaining('boom', findRichText: true), findsNothing);
        await tester.tap(find.text(l10n.commonCopyDetails));
        await tester.pumpAndSettle();
        expect(copied, [detail]);
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
      });
    }

    for (final locale in const [Locale('en'), Locale('es')]) {
      final l10n = lookupAppL10n(locale);
      final lang = '(${locale.languageCode})';
      final message = l10n.errProcessFailed('/usr/bin/hdiutil', 1);

      for (final MapEntry(key: panel, value: show) in panels.entries) {
        testWidgets('$panel copies the detail, and never shows it $lang', (
          tester,
        ) async {
          final copied = clipboard(tester);
          await show(tester, withDetail, locale);
          expect(find.text(message), findsOneWidget);
          expect(find.textContaining('boom', findRichText: true), findsNothing);

          final button = find.text(l10n.commonCopyDetails);
          await tester.ensureVisible(button);
          await tester.tap(button);
          // The copy, then the toast, which slides in.
          await tester.pumpAndSettle();
          expect(copied, [detail]);
          expect(find.text(l10n.commonCopied), findsOneWidget);
          // The toast says only that: the detail stays off the screen.
          expect(find.textContaining('boom', findRichText: true), findsNothing);
          // It closes by itself.
          await tester.pump(const Duration(seconds: 6));
          await tester.pumpAndSettle();
        });

        testWidgets('$panel has nothing to copy without a detail $lang', (
          tester,
        ) async {
          await show(tester, failed, locale);
          expect(find.text(message), findsOneWidget);
          expect(find.text(l10n.commonCopyDetails), findsNothing);
        });
      }
    }
  });

  group('the bottle screen', () {
    // It is only there when the panel is beside.
    final panel = find.byType(ResizablePanel);

    testWidgets('the column goes beside when there is room', (tester) async {
      await pump(tester, 1150, bottleView());
      expect(panel, findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(BottleColumn)).dx,
        greaterThanOrEqualTo(tester.getTopLeft(panel).dx),
      );
    });

    testWidgets('and below when there is not', (tester) async {
      showBottle(_bottle(apps: const []));
      await pump(tester, 801, bottleView(), height: 1200);
      expect(panel, findsNothing);
      expect(
        tester.getTopLeft(find.byType(BottleColumn)).dy,
        greaterThan(tester.getTopLeft(find.text('Installed apps')).dy),
      );
    });

    testWidgets('says the state of the bottle', (tester) async {
      await pump(tester, 1150, bottleView());
      expect(find.text('Open'), findsOneWidget);

      showBottle(_bottle(ready: false));
      await tester.pumpWidget(const SizedBox());
      await pump(tester, 1150, bottleView());
      expect(find.text('Incomplete'), findsOneWidget);
    });

    testWidgets('it stays closed when it is', (tester) async {
      showLibrary(const LibraryState());
      await pump(tester, 1150, bottleView());
      expect(find.text('Closed'), findsOneWidget);
      expect(find.text(en.commonStop), findsNothing);
    });

    testWidgets('an empty one invites to install', (tester) async {
      showBottle(_bottle(apps: const []));
      await pump(tester, 1150, bottleView(), height: 900);
      expect(find.text('This bottle is empty'), findsOneWidget);
      final invite = find.descendant(
        of: find.byType(BottleEmptyApps),
        matching: find.byType(GradientButton),
      );
      expect(tester.widget<GradientButton>(invite).onPressed, isNotNull);
    });

    testWidgets('a bottle that does not exist offers a way back', (
      tester,
    ) async {
      showBottle(
        const BottleDetailState(
          isLoading: false,
          error: AppError.bottleNotFound('nope'),
        ),
      );
      await pump(tester, 1150, const BottleDetailView(name: 'nope'));
      expect(find.text(en.errBottleNotFound('nope')), findsOneWidget);
      expect(find.text('Back to Library'), findsOneWidget);
    });

    testWidgets('each control panel runs its program', (tester) async {
      await pump(tester, 1150, bottleView(), height: _tall);
      // Tools sit below the Dependencies section: scroll each into view.
      for (final label in [
        'Game controllers',
        'Wine configuration',
        'Terminal',
      ]) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
      }
      await tester.pump();
      verify(
        () => library.add(LibraryEvent.run(_longName, 'control', ['joy.cpl'])),
      ).called(1);
      verify(() => library.add(LibraryEvent.run(_longName, 'winecfg', [])))
          .called(1);
      verify(
        () => library.add(LibraryEvent.run(_longName, 'wineconsole', ['cmd'])),
      ).called(1);
    });

    testWidgets('the settings show what the bottle has', (tester) async {
      openAdvanced();
      await pump(tester, 1150, bottleView(), height: _tall);
      // The fact card and the selected version of the dropdown both say it.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('windows win10')),
          matching: find.text('Windows 10'),
        ),
        findsOneWidget,
      );
      // ER7: on the Mac, a Rosetta bottle's retina is the dropdown.
      expect(find.text(en.bottleRetina), findsOneWidget);
      expect(find.text('DLSS'), findsOneWidget);
      // ER8: a Rosetta bottle with D3DMetal may try Metal 4.
      expect(find.text(en.bottleMetal4), findsOneWidget);
      expect(find.text('Advertise AVX'), findsOneWidget);
    });

    // F-27: the log rows read as their file's UTC name and "exited with 0".
    testWidgets('a log reads as its program, its local time and how it ended', (
      tester,
    ) async {
      final state = _bottle();
      showBottle(
        state.copyWith(
          detail: state.detail!.copyWith(
            logs: [
              BottleLogEntry(
                path: '/l/w.log',
                name: '2026-12-02T20-47-23.044261Z-wineboot.log',
                modified: DateTime(2026, 12, 2, 15, 47),
                exitCode: 0,
              ),
              BottleLogEntry(
                path: '/l/g.log',
                name: '2026-12-02T21-00-00.000000Z-game.log',
                modified: DateTime(2026, 12, 2, 16),
                exitCode: 3,
              ),
            ],
          ),
        ),
      );
      await pump(tester, 1150, bottleView(), height: _tall);
      expect(find.text('wineboot · Dec 2 15:47'), findsOneWidget);
      expect(find.text(en.bottleLogExited(0)), findsOneWidget);
      expect(en.bottleLogExited(0), 'Ended normally');
      expect(find.text('game · Dec 2 16:00'), findsOneWidget);
      expect(find.text('Ended with error code 3'), findsOneWidget);
      expect(find.textContaining('Z-wineboot'), findsNothing);
    });

    // F-24: the sidebar said "1 app" while the page listed a Steam game the
    // bottle had just found.
    testWidgets('an app the bottle finds reloads the library', (tester) async {
      final before = _bottle(apps: _apps(_longName).take(1).toList());
      final found = _bottle(apps: _apps(_longName).take(2).toList());
      final states = StreamController<BottleDetailState>();
      addTearDown(states.close);
      whenListen(bottle, states.stream, initialState: before);
      showLibrary(
        LibraryState(isLoading: false, apps: _apps(_longName).take(1).toList()),
      );
      await pump(tester, 1150, bottleView());
      clearInteractions(library);

      states.add(found);
      await tester.pump();
      verify(() => library.add(const LibraryEvent.load())).called(1);
      // The same apps again: nothing to reload.
      states.add(found);
      await tester.pump();
      verifyNever(() => library.add(const LibraryEvent.load()));
    });

    // F-20: DLSS and Metal 4 were offered with neither D3DMetal nor DXMT.
    testWidgets('DLSS and Metal 4 wait for what they need', (tester) async {
      final state = _bottle();
      showBottle(
        state.copyWith(
          detail: state.detail!.copyWith(installedBackends: const ['wine']),
        ),
      );
      openAdvanced();
      await pump(tester, 1150, bottleView(), height: _tall);
      expect(find.text(en.bottleRetina), findsOneWidget);
      expect(find.text('DLSS'), findsNothing);
      expect(find.text(en.bottleMetal4), findsNothing);
    });

    testWidgets('a Native bottle offers DLSS once its Mach9 runs it', (
      tester,
    ) async {
      final state = _nativeBottle();
      showBottle(
        state.copyWith(detail: state.detail!.copyWith(mach9Dlss: true)),
      );
      openAdvanced();
      await pump(tester, 1150, bottleView(), height: _tall);
      expect(find.text('DLSS'), findsOneWidget);
      expect(find.text(en.bottleDlssNoteNative), findsOneWidget);
      expect(find.text(en.bottleDlssNote), findsNothing);
    });

    testWidgets('LN8 the LAN switch, on both engines, with the room\'s note', (
      tester,
    ) async {
      showSetup(
        const SetupState(
          isChecking: false,
          runtime: true,
          capabilities: HostCapabilities(lanPlay: true),
        ),
      );
      for (final detail in [_bottle(), _nativeBottle()]) {
        showBottle(detail);
        showLan(const LanRoomState());
        openAdvanced();
        await pump(tester, 1150, bottleView(), height: _tall);
        expect(find.text(en.bottleLanPlay), findsOneWidget);
        expect(find.text(en.bottleLanPlayNoRoom), findsOneWidget);

        showLan(const LanRoomState(phase: LanPhase.joined));
        await pump(tester, 1150, bottleView(), height: _tall);
        expect(find.text(en.bottleLanPlayInRoom), findsOneWidget);
      }
      await tester.ensureVisible(find.text(en.bottleLanPlay));
      await tester.tap(find.text(en.bottleLanPlay));
      verify(() => bottle.add(const BottleDetailEvent.setLanPlay(true)))
          .called(1);
    });

    testWidgets('LN8 no LAN switch on a host without rooms', (tester) async {
      showBottle(_bottle());
      showSetup(const SetupState(isChecking: false, runtime: true));
      openAdvanced();
      await pump(tester, 1150, bottleView(), height: _tall);
      expect(find.text(en.bottleLanPlay), findsNothing);
    });

    testWidgets('a host without AVX or DLSS does not offer them', (
      tester,
    ) async {
      showSetup(
        const SetupState(
          isChecking: false,
          runtime: true,
          capabilities: HostCapabilities(avx: false, dlss: false),
        ),
      );
      openAdvanced();
      await pump(tester, 1150, bottleView(), height: _tall);
      expect(find.text(en.bottleAvx), findsNothing);
      expect(find.text('DLSS'), findsNothing);
      expect(find.text(en.bottleDxvkAsync), findsNothing);
    });

    testWidgets('the Mac offers DXVK\'s async compiling (RA7)', (tester) async {
      showSetup(
        const SetupState(
          isChecking: false,
          runtime: true,
          capabilities: HostCapabilities(dxvkAsync: true),
        ),
      );
      openAdvanced();
      await pump(tester, 1150, bottleView(), height: 2400);
      expect(find.text(en.bottleDxvkAsync), findsOneWidget);
      expect(find.text(en.bottleDxvkAsyncNote), findsOneWidget);
    });

    testWidgets('a host with one sync mode does not offer msync', (
      tester,
    ) async {
      openAdvanced();
      await pump(tester, 1150, bottleView(), height: _tall);
      expect(find.text('Changing it closes what is open.'), findsOneWidget);

      showSetup(
        const SetupState(
          isChecking: false,
          runtime: true,
          capabilities: HostCapabilities(syncModes: ['none']),
        ),
      );
      await tester.pumpWidget(const SizedBox());
      await pump(tester, 1150, bottleView(), height: _tall);
      expect(find.text(en.bottleChangeCloses), findsNothing);
    });

    testWidgets('an incomplete bottle offers only to delete it', (
      tester,
    ) async {
      showBottle(_bottle(ready: false));
      await pump(tester, 1150, bottleView(), height: _tall);
      // The quick actions and the delete button are outlined buttons.
      Finder button(String label) => find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      );
      final run = tester.widget<ButtonStyleButton>(button('Run with options…'));
      expect(run.onPressed, isNull);
      final delete = tester.widget<ButtonStyleButton>(button('Delete bottle'));
      expect(delete.onPressed, isNotNull);
    });

    testWidgets('PW5 Advanced starts folded, and a tap asks to open it', (
      tester,
    ) async {
      await pump(tester, 1150, bottleView(), height: _tall);
      expect(find.text(en.bottleSectionAdvanced), findsOneWidget);
      expect(find.text(en.bottleAvx), findsNothing);
      expect(find.text('DLSS'), findsNothing);
      expect(find.text(en.bottleMetal4), findsNothing);
      expect(find.text('msync'), findsNothing);
      // What stays in view: graphics, Windows, the user and the retina.
      expect(find.text(en.graphicsExplained), findsOneWidget);
      expect(find.text(en.bottleWindowsVersion), findsOneWidget);
      expect(find.text(en.bottleRetina), findsOneWidget);
      await tester.ensureVisible(find.text(en.bottleSectionAdvanced));
      await tester.tap(find.text(en.bottleSectionAdvanced));
      verify(() => sections.add(const SectionsEvent.toggle('advanced')))
          .called(1);
    });

    testWidgets('a folded section hides its content', (tester) async {
      whenListen(
        sections,
        const Stream<SectionsState>.empty(),
        initialState: const SectionsState(collapsed: {'settings'}),
      );
      await pump(tester, 1150, bottleView(), height: 1200);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('msync'), findsNothing);
      expect(find.text('Delete bottle'), findsOneWidget);
    });

    testWidgets('its applications open by their key', (tester) async {
      showBottle(
        _bottle(
          apps: [
            LibraryApp(
              bottle: _longName,
              key: 'steam:9',
              id: 'steam-game',
              title: 'Muck',
            ),
          ],
        ),
      );
      // Not running: a running application does not take a double click.
      showLibrary(const LibraryState());
      await pump(tester, 1150, bottleView(), height: 1200);
      await tester.tap(find.text('Muck'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Muck'));
      await tester.pump(const Duration(seconds: 1));
      verify(() => library.add(LibraryEvent.open(_longName, 'steam:9')))
          .called(1);
    });

    testWidgets('PA1 a Native bottle sets its retina mode', (tester) async {
      showBottle(_nativeBottle());
      await pump(tester, 1150, bottleView(), height: _tall);
      final dropdown = find.byKey(const ValueKey('retina auto'));
      await tester.ensureVisible(dropdown);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.retinaOff).last);
      await tester.pumpAndSettle();
      verify(
        () => bottle.add(const BottleDetailEvent.setRetina(RetinaMode.off)),
      ).called(1);
    });

    testWidgets('PA8 confirming the move asks the bottle', (tester) async {
      final state = _bottle();
      showBottle(
        state.copyWith(detail: state.detail!.copyWith(nativeInstalled: true)),
      );
      await pump(tester, 1150, bottleView(), height: _tall);
      await tester.ensureVisible(find.text(en.bottleMoveToNative));
      await tester.tap(find.text(en.bottleMoveToNative));
      await tester.pumpAndSettle();
      expect(find.text(en.bottleMoveTitle(_longName)), findsOneWidget);
      await tester.tap(find.text(en.bottleMoveAction));
      await tester.pumpAndSettle();
      verify(
        () => bottle.add(const BottleDetailEvent.moveTo(RuntimeKind.mach9)),
      ).called(1);
    });

    testWidgets('EM3 a Native bottle moves back to Rosetta, and the confirm '
        'names its ARM64 apps', (tester) async {
      final state = _nativeBottle();
      showBottle(
        state.copyWith(
          detail: state.detail!.copyWith(
            apps: [
              LibraryApp(
                bottle: _longName,
                key: 'arm/tool.exe',
                id: 'custom',
                title: 'Arm Tool',
                ownTitle: 'Arm Tool',
                // No exe: the card would read its graphics.
                arm64: true,
              ),
            ],
          ),
        ),
      );
      await pump(tester, 1150, bottleView(), height: _tall);
      expect(find.text(en.bottleMoveToNative), findsNothing);
      await tester.ensureVisible(find.text(en.bottleMoveToRosetta));
      await tester.tap(find.text(en.bottleMoveToRosetta));
      await tester.pumpAndSettle();
      expect(find.text(en.bottleMoveTitleRosetta(_longName)), findsOneWidget);
      expect(
        find.textContaining(en.bottleMoveArm64(1, 'Arm Tool')),
        findsOneWidget,
      );
      await tester.tap(find.text(en.bottleMoveAction));
      await tester.pumpAndSettle();
      verify(
        () => bottle.add(const BottleDetailEvent.moveTo(RuntimeKind.bodega)),
      ).called(1);
    });

    testWidgets('AE7 every app can be edited from its menu', (tester) async {
      final app = LibraryApp(
        bottle: _longName,
        key: 'g/setup.exe',
        id: 'custom',
        title: 'setup',
        ownTitle: 'setup',
        env: const {'A': '1'},
      );
      showBottle(_bottle(apps: [app]));
      getIt.registerFactory<EditAppBloc>(
        () => EditAppBloc(_MockBottleRepository()),
      );
      addTearDown(() => getIt.unregister<EditAppBloc>());
      await pump(tester, 1150, bottleView(), height: 1200);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.appMenuEdit));
      await tester.pumpAndSettle();
      expect(find.byType(EditAppDialog), findsOneWidget);
      expect(find.widgetWithText(TextField, 'A=1'), findsOneWidget);
    });

    testWidgets('PA2 a Native app has its options in the menu', (tester) async {
      final app = LibraryApp(
        bottle: _longName,
        key: 'steam:9',
        id: 'steam-game',
        title: 'Muck',
        nativeEngine: true,
      );
      showBottle(_bottle(apps: [app]));
      await pump(tester, 1150, bottleView(), height: 1200);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.appMenuNativeOptions));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.nativeLargeAddressAware));
      await tester.pumpAndSettle();
      verify(
        () => library.add(
          LibraryEvent.setNativeOption(
            _longName,
            'steam:9',
            NativeOption.largeAddressAware,
            true,
          ),
        ),
      ).called(1);
    });

    testWidgets('FA2 the FEX switches show their state and save', (
      tester,
    ) async {
      final app = LibraryApp(
        bottle: _longName,
        key: 'g/game.exe',
        id: 'game',
        title: 'Game',
        nativeEngine: true,
        nativeOptions: const {NativeOption.strictCodeTracking},
      );
      showBottle(_bottle(apps: [app]));
      await pump(tester, 1150, bottleView(), height: 1200);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.appMenuNativeOptions));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(NativeOptionsDialog),
          matching: find.byType(SwitchListTile),
        ),
        findsNWidgets(7),
      );
      bool on(NativeOption option) => tester
          .widget<SwitchListTile>(find.byKey(ValueKey('native ${option.name}')))
          .value;
      expect(on(NativeOption.strictCodeTracking), isTrue);
      expect(on(NativeOption.fullX87Precision), isFalse);
      await tester.tap(find.text(en.nativeFullX87Precision));
      await tester.pumpAndSettle();
      verify(
        () => library.add(
          LibraryEvent.setNativeOption(
            _longName,
            'g/game.exe',
            NativeOption.fullX87Precision,
            true,
          ),
        ),
      ).called(1);
      expect(on(NativeOption.fullX87Precision), isTrue);
    });

    testWidgets('EA5 a Native game outside its bottle can open on Rosetta', (
      tester,
    ) async {
      final app = LibraryApp(
        bottle: _longName,
        key: '/volumes/x/fifa22.exe',
        id: 'fifa22',
        title: 'FIFA22',
        // No exe: the card would read its graphics; the flag is what counts.
        nativeEngine: true,
        outsideBottle: true,
      );
      showBottle(_bottle(apps: [app]));
      await pump(tester, 1150, bottleView(), height: 1200);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.appMenuOpenRosetta));
      await tester.pumpAndSettle();
      verify(
        () => library.add(
          LibraryEvent.openWithRosetta(_longName, '/volumes/x/fifa22.exe'),
        ),
      ).called(1);
    });

    testWidgets('EA5 a game installed in its bottle has no such item', (
      tester,
    ) async {
      showBottle(
        _bottle(
          apps: [
            LibraryApp(
              bottle: _longName,
              key: 'steam:9',
              id: 'steam-game',
              title: 'Muck',
              nativeEngine: true,
            ),
          ],
        ),
      );
      await pump(tester, 1150, bottleView(), height: 1200);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();
      expect(find.text(en.appMenuOpenRosetta), findsNothing);
    });

    testWidgets('PA2 a Rosetta app has no such item', (tester) async {
      showBottle(
        _bottle(
          apps: [
            LibraryApp(
              bottle: _longName,
              key: 'steam:9',
              id: 'steam-game',
              title: 'Muck',
            ),
          ],
        ),
      );
      await pump(tester, 1150, bottleView(), height: 1200);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();
      expect(find.text(en.appMenuNativeOptions), findsNothing);
    });

    testWidgets('AP8 a running app shows its ports from its menu', (
      tester,
    ) async {
      final app = LibraryApp(
        bottle: _longName,
        key: 'g/player.exe',
        id: 'custom',
        title: 'Player',
        // No exe: the card would read its graphics.
      );
      showBottle(_bottle(apps: [app]));
      showLibrary(
        LibraryState(
          isLoading: false,
          running: {
            _longName: {'g/player.exe'},
          },
        ),
      );
      final repository = _MockPortsRepository();
      when(() => repository.ports(any())).thenAnswer(
        (_) async => right(
          const BottlePorts(
            processes: [
              ProcessPorts(pid: 7, name: 'Player.exe', sockets: [_listening]),
            ],
          ),
        ),
      );
      getIt.registerFactory<PortsBloc>(() => PortsBloc(repository));
      addTearDown(() => getIt.unregister<PortsBloc>());
      await pump(tester, 1150, bottleView(), height: 1200);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.portsMenu));
      await tester.pumpAndSettle();
      expect(find.byType(PortsDialog), findsOneWidget);
      expect(find.text('*:51557'), findsOneWidget);
      verify(() => repository.ports(_longName)).called(1);
      await tester.tap(find.text(en.commonClose));
      await tester.pumpAndSettle();
    });

    testWidgets('AP8 an app that is not running has no ports to show', (
      tester,
    ) async {
      showBottle(
        _bottle(
          apps: [
            LibraryApp(
              bottle: _longName,
              key: 'g/player.exe',
              id: 'custom',
              title: 'Player',
            ),
          ],
        ),
      );
      showLibrary(const LibraryState(isLoading: false));
      await pump(tester, 1150, bottleView(), height: 1200);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<PopupMenuItem<AppMenuAction>>(
              find.widgetWithText(PopupMenuItem<AppMenuAction>, en.portsMenu),
            )
            .enabled,
        isFalse,
      );
      await tester.tap(find.text(en.portsMenu), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(PortsDialog), findsNothing);
    });

    testWidgets('hiding one asks the bottle', (tester) async {
      showBottle(
        _bottle(
          apps: [
            LibraryApp(
              bottle: _longName,
              key: 'steam:9',
              id: 'steam-game',
              title: 'Muck',
            ),
          ],
        ),
      );
      await pump(tester, 1150, bottleView(), height: 1200);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove from bottle'));
      await tester.pumpAndSettle();
      verify(() => bottle.add(const BottleDetailEvent.hideApp('steam:9')))
          .called(1);
    });
  });

  group('the library', () {
    testWidgets('names the bottle, and says which of its apps run', (
      tester,
    ) async {
      await pump(tester, 1150, const LibraryPage(), height: 1200);
      expect(find.text('steam'), findsNWidgets(2));
      expect(find.text('Running'), findsNWidgets(2));
      expect(find.byTooltip('Stop'), findsNWidgets(2));
      expect(find.byTooltip('Play'), findsOneWidget);
    });

    testWidgets('shows a hint once per bottle', (tester) async {
      await pump(tester, 1150, const LibraryPage(), height: 1200);
      // The hints are the warning's tooltip: one per bottle, on its first app.
      final words = [for (final hint in _hints) hint.localized(en)];
      expect(find.byTooltip(words.join('\n')), findsOneWidget);
    });

    testWidgets('opens the application asked', (tester) async {
      await pump(tester, 1150, const LibraryPage(), height: 1200);
      await tester.tap(find.byTooltip('Play'));
      await tester.pump();
      verify(() => library.add(const LibraryEvent.open('blur', 'b'))).called(1);
    });

    testWidgets('AP8 Ports… only for the apps that run', (tester) async {
      final repository = _MockPortsRepository();
      when(() => repository.ports(any()))
          .thenAnswer((_) async => right(const BottlePorts()));
      getIt
        ..registerFactory<PortsBloc>(() => PortsBloc(repository))
        // The menu takes it as it opens.
        ..registerSingleton<BottleRepository>(_MockBottleRepository());
      addTearDown(() {
        getIt
          ..unregister<PortsBloc>()
          ..unregister<BottleRepository>();
      });
      await pump(tester, 1150, const LibraryPage(), height: 1200);
      PopupMenuItem<AppMenuAction> item() =>
          tester.widget<PopupMenuItem<AppMenuAction>>(
            find.widgetWithText(PopupMenuItem<AppMenuAction>, en.portsMenu),
          );
      Finder menuOf(String title) => find.descendant(
        of: find.byWidgetPredicate(
          (w) =>
              (w is AppCard && w.title == title) ||
              (w is AppRow && w.app.title == title),
        ),
        matching: find.byIcon(Icons.more_horiz_rounded),
      );

      // Blur is not running.
      await tester.tap(menuOf('Blur'));
      await tester.pumpAndSettle();
      expect(item().enabled, isFalse);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();

      // Muck, a Steam game, is.
      await tester.tap(menuOf('Muck'));
      await tester.pumpAndSettle();
      expect(item().enabled, isTrue);
      await tester.tap(find.text(en.portsMenu));
      await tester.pumpAndSettle();
      expect(find.byType(PortsDialog), findsOneWidget);
      verify(() => repository.ports('steam')).called(1);
      await tester.tap(find.text(en.commonClose));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('a backend Bodega cannot install shows only once it is there '
      '(F-16)', (tester) async {
    Future<void> settings(bool installed) async {
      whenListen(
        backends,
        const Stream<BackendsState>.empty(),
        initialState: _backends.copyWith(
          backends: [
            ..._backends.backends,
            BackendInfo(
              name: 'dxvk9',
              installed: installed,
              downloadable: false,
            ),
          ],
        ),
      );
      // A new tree, so the page reads the new state.
      await tester.pumpWidget(const SizedBox());
      await pump(tester, 1150, const BackendsPage(), height: 3000);
    }

    await settings(false);
    expect(find.text('dxvk9'), findsNothing);
    expect(find.text('dxmt'), findsOneWidget);
    await settings(true);
    expect(find.text('dxvk9'), findsOneWidget);
  });

  // F-18: on the Mac an adaptive switch takes Cupertino's green, where every
  // other switch is the theme's blue. Flutter 3.47 builds it as a Switch all
  // the same, so the source is what tells.
  test('no switch is adaptive', () {
    final adaptive = [
      for (final file in Directory('lib/app').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            file.readAsStringSync().contains(
              RegExp(r'Switch(ListTile)?\.adaptive'),
            ))
          file.path,
    ];
    expect(adaptive, isEmpty);
  });

  testWidgets('D3DMetal lists the Game Porting Toolkit versions (I1)', (
    tester,
  ) async {
    await pump(tester, 1150, const BackendsPage(), height: 3000);
    final d3dmetal = find.ancestor(
      of: find.text('d3dmetal'),
      matching: find.byType(BackendCard),
    );
    Finder inCard(String text) =>
        find.descendant(of: d3dmetal, matching: find.text(text));
    expect(inCard('Game Porting Toolkit 3.0'), findsOneWidget);
    expect(inCard('Tested'), findsOneWidget);
    expect(inCard('Beta, untested'), findsOneWidget);
    expect(inCard('Install'), findsNWidgets(2));
    expect(inCard('I already have it: choose the dmg…'), findsOneWidget);
    expect(find.textContaining('you accept its license'), findsOneWidget);
  });

  // The states keep codes, so a language switch rewords what is already on
  // screen: the same state, pumped in English and then in Spanish (L6).
  testWidgets('a language switch rewords a step, an error and a hint (L6)', (
    tester,
  ) async {
    final es = lookupAppL10n(const Locale('es'));

    /// Pumps [page] in English, then in Spanish over the same tree. Each of
    /// [words] is an (English, Spanish) pair of finders: each finds one
    /// widget in its own language, and the English one none in Spanish.
    Future<void> switches(Widget page, List<(Finder, Finder)> words) async {
      await pump(tester, 1150, page, height: 3000);
      for (final (english, _) in words) {
        expect(english, findsOneWidget);
      }
      await pump(tester, 1150, page, height: 3000, locale: const Locale('es'));
      for (final (english, spanish) in words) {
        expect(spanish, findsOneWidget);
        expect(english, findsNothing);
      }
    }

    /// A text on screen, in English and in Spanish.
    (Finder, Finder) texts(String english, String spanish) =>
        (find.text(english), find.text(spanish));

    /// The tooltip of a bottle tag's warning, holding [text] among its lines.
    Finder tagTooltip(String text) => find.descendant(
      of: find.byType(BottleTag),
      matching: find.byWidgetPredicate(
        (widget) => widget is Tooltip && (widget.message ?? '').contains(text),
        description: 'tooltip holding "$text"',
      ),
    );

    // An install panel with its step.
    whenListen(
      install,
      const Stream<InstallState>.empty(),
      initialState: const InstallState(
        phase: InstallPhase.installing,
        app: _app,
        step: InstallStep.creatingBottle('ea-app'),
      ),
    );
    await switches(
      const Scaffold(
        body: Column(
          children: [
            Expanded(child: SizedBox.expand()),
            InstallPanel(),
          ],
        ),
      ),
      [texts(en.stepCreatingBottle('ea-app'), es.stepCreatingBottle('ea-app'))],
    );

    // The library: the tag of a bottle with hints has a warning whose
    // tooltip holds them, one per line.
    await tester.pumpWidget(const SizedBox());
    await switches(const LibraryPage(), [
      for (final hint in _hints)
        (tagTooltip(hint.localized(en)), tagTooltip(hint.localized(es))),
    ]);

    // The Backends page with its error, and D3DMetal's card with its step.
    whenListen(
      backends,
      const Stream<BackendsState>.empty(),
      initialState: _backends.copyWith(
        busy: 'd3dmetal',
        isDownloading: false,
        gptkStep: GptkStep.importing,
      ),
    );
    await tester.pumpWidget(const SizedBox());
    await switches(const BackendsPage(), [
      texts(en.stepGptkImporting, es.stepGptkImporting),
      texts(_error.localized(en), _error.localized(es)),
    ]);

    // A bottle's page with the hints of its last run.
    await tester.pumpWidget(const SizedBox());
    await switches(bottleView(), [
      for (final hint in _hints) texts(hint.localized(en), hint.localized(es)),
    ]);
  });

  testWidgets('a backend download shows the shared progress text (L15)', (
    tester,
  ) async {
    await pump(tester, 1150, const BackendsPage(), height: 3000);
    expect(
      find.text('Downloading · 50% · 1,234 MB of 2,468 MB'),
      findsOneWidget,
    );

    // Without a total, only what arrived.
    whenListen(
      backends,
      const Stream<BackendsState>.empty(),
      initialState: _backends.copyWith(total: null),
    );
    await tester.pumpWidget(const SizedBox());
    await pump(tester, 1150, const BackendsPage(), height: 3000);
    expect(find.text('Downloading · 1,234 MB'), findsOneWidget);
  });

  testWidgets('the detail offers each case', (tester) async {
    Future<void> showing(CatalogApp app) async {
      whenListen(
        catalog,
        const Stream<CatalogState>.empty(),
        initialState: CatalogState(isLoading: false, apps: [app]),
      );
      // A fresh tree, and tall enough for the list to build the button.
      await tester.pumpWidget(const SizedBox());
      await pump(tester, 1150, CatalogDetailPage(id: app.id), height: 3000);
    }

    final free = _app.copyWith(bottle: null);
    await showing(free);
    expect(find.widgetWithText(FilledButton, 'Install'), findsOneWidget);

    await showing(_app.copyWith(appKey: 'program/x.exe'));
    expect(find.widgetWithText(FilledButton, 'Open'), findsOneWidget);

    await showing(free.copyWith(status: CatalogStatus.blocked));
    final blocked = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Install'),
    );
    expect(blocked.onPressed, isNull);
    expect(find.textContaining("can't be installed"), findsOneWidget);

    await showing(free.copyWith(backendInstalled: false));
    expect(find.widgetWithText(FilledButton, 'Install dxmt'), findsOneWidget);
  });

  testWidgets('the detail opens the application by its key', (tester) async {
    whenListen(
      catalog,
      const Stream<CatalogState>.empty(),
      initialState: CatalogState(
        isLoading: false,
        apps: [_app.copyWith(appKey: 'program/x.exe')],
      ),
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1150, 3000);
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => CatalogDetailPage(id: _app.id),
        ),
        GoRoute(path: '/library', builder: (_, _) => const SizedBox()),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiBlocProvider(providers: providers(), child: wrapRouter(router)),
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Open'));
    await tester.pumpAndSettle();
    verify(
      () => library.add(const LibraryEvent.open('ea-app', 'program/x.exe')),
    ).called(1);
    expect(router.state.matchedLocation, '/library');
  });

  // A catalog page words its prose by app id, in the active language (L16).
  for (final locale in const [Locale('en'), Locale('es')]) {
    final lang = '(${locale.languageCode})';

    testWidgets('the Steam page shows its prose $lang', (tester) async {
      final l10n = lookupAppL10n(locale);
      List<String> texts(CatalogProse prose) => [
        prose.statusNote,
        ...prose.notes,
        for (final (symptom, fix) in prose.issues) ...[symptom, fix],
      ];

      await pump(
        tester,
        1150,
        const CatalogDetailPage(id: 'steam'),
        height: 3000,
        locale: locale,
      );
      for (final text in texts(catalogProse('steam', l10n)!)) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      if (locale.languageCode != 'en') {
        for (final text in texts(catalogProse('steam', en)!)) {
          expect(find.text(text), findsNothing, reason: text);
        }
      }
      // A source field with no data says so, in words of the ARBs.
      expect(
        find.text(
          l10n.catalogSourceLine(
            l10n.catalogSourceVerified,
            l10n.catalogSourceNoData,
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('an unstable app says why on its page $lang', (tester) async {
      final l10n = lookupAppL10n(locale);
      whenListen(
        catalog,
        const Stream<CatalogState>.empty(),
        initialState: const CatalogState(isLoading: false, apps: [_app]),
      );
      await pump(
        tester,
        1150,
        CatalogDetailPage(id: _app.id),
        height: 3000,
        locale: locale,
      );
      expect(find.text(l10n.catalogFlaky), findsOneWidget);
      expect(find.text(catalogProse(_app.id, l10n)!.flaky!), findsOneWidget);
    });
  }

  testWidgets('PA3 a bottle of its own can take the Rosetta engine', (
    tester,
  ) async {
    registerFallbackValue(const InstallEvent.cancel());
    whenListen(
      catalog,
      const Stream<CatalogState>.empty(),
      initialState: _catalog.copyWith(
        nativeUsable: true,
        // Not installed yet, so its page offers the install.
        apps: [_app.copyWith(id: 'steam', bottle: null)],
      ),
    );
    await pump(
      tester,
      1150,
      const CatalogDetailPage(id: 'steam'),
      height: 3000,
    );
    await tester.tap(find.byKey(const ValueKey('engine mach9')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.engineRosetta).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.commonInstall));
    await tester.pump();
    final started = verify(() => install.add(captureAny())).captured;
    expect(
      started.whereType<InstallStartEvent>().single.runtime,
      RuntimeKind.bodega,
    );
  });

  testWidgets('PA4 the engine card checks a Native bottle', (tester) async {
    whenListen(
      backends,
      const Stream<BackendsState>.empty(),
      // Nothing else busy, so Check can run.
      initialState: _engineStates['installed, checked']!.copyWith(
        busy: null,
        checking: null,
      ),
    );
    await pump(tester, 1150, const BackendsPage(), height: 3000);
    await tester.tap(
      find.descendant(
        of: find.byType(EngineCard),
        matching: find.text(en.backendCheck),
      ),
    );
    // The page has a spinner of its own, so no pumpAndSettle.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, en.backendCheck));
    await tester.pump(const Duration(milliseconds: 300));
    verify(() => backends.add(BackendsEvent.checkEngine(_longName))).called(1);
  });

  testWidgets('an app with no prose shows its page without it', (tester) async {
    await pump(
      tester,
      1150,
      const CatalogDetailPage(id: 'custom'),
      height: 3000,
    );
    expect(find.text(en.catalogConfigSection), findsOneWidget);
    expect(find.text(en.catalogNotesSection), findsNothing);
    expect(find.text(en.catalogKnownIssuesSection), findsNothing);
  });

  testWidgets('a blocked app reads alike in the catalog and in the add-app '
      'dialog (L15)', (tester) async {
    whenListen(
      catalog,
      const Stream<CatalogState>.empty(),
      initialState: CatalogState(
        isLoading: false,
        apps: [_app.copyWith(status: CatalogStatus.blocked, bottle: null)],
      ),
    );
    whenListen(
      addApp,
      const Stream<AddAppState>.empty(),
      initialState: const AddAppState(bottle: 'games'),
    );
    final es = lookupAppL10n(const Locale('es'));
    for (final (locale, others, label) in [
      (const Locale('en'), 'Popular', 'Not supported'),
      (const Locale('es'), es.addAppTabOthers, es.catalogStatusBlocked),
    ]) {
      // The catalog's chips, in the narrowest window.
      await pump(tester, 720, const CatalogPage(), locale: locale);
      expect(find.text(label), findsOneWidget, reason: '$locale catalog');

      // The add-app dialog's card, on its tab.
      await pump(
        tester,
        720,
        const AddAppDialog(native: false),
        locale: locale,
      );
      await tester.tap(find.text(others));
      await tester.pump();
      expect(find.text(label), findsOneWidget, reason: '$locale add-app');
      if (locale.languageCode == 'es') _expectNoEnglishLiterals(tester);
    }
  });

  group('the routes', () {
    Future<GoRouter> pumpRouter(
      WidgetTester tester, {
      Locale locale = const Locale('en'),
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1150, 800);
      addTearDown(tester.view.reset);
      final router = createRouter(setup);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [...providers()],
          child: wrapRouter(router, locale: locale, breakpoints: true),
        ),
      );
      await tester.pumpAndSettle();
      return router;
    }

    testWidgets('the app starts at the library', (tester) async {
      final router = await pumpRouter(tester);
      expect(router.state.matchedLocation, '/library');
      expect(find.byType(LibraryPage), findsOneWidget);
    });

    // F-17: the Mac's menu bar, through AppDelegate.swift.
    testWidgets('the menu bar opens Settings and a new bottle, and does '
        'nothing over a dialog', (tester) async {
      final newBottle = _MockNewBottle();
      whenListen(
        newBottle,
        const Stream<NewBottleState>.empty(),
        initialState: const NewBottleState(),
      );
      getIt.registerFactory<NewBottleBloc>(() => newBottle);
      addTearDown(() => getIt.unregister<NewBottleBloc>());
      final router = await pumpRouter(tester);
      Future<void> menu(String item) async {
        // Not awaited: New Bottle's call ends when its dialog closes.
        unawaited(
          tester.binding.defaultBinaryMessenger.handlePlatformMessage(
            menuChannel.name,
            menuChannel.codec.encodeMethodCall(MethodCall(item)),
            (_) {},
          ),
        );
        // Settings has a spinner that never settles.
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }

      await menu('settings');
      expect(router.state.matchedLocation, '/backends');
      await menu('newBottle');
      expect(find.byType(NewBottleDialog), findsOneWidget);
      await menu('newBottle');
      expect(find.byType(NewBottleDialog), findsOneWidget);
    });

    testWidgets('a bottle of the sidebar opens it, and marks it', (
      tester,
    ) async {
      getIt.registerFactory<BottleDetailBloc>(() => bottle);
      addTearDown(() => getIt.unregister<BottleDetailBloc>());
      getIt.registerFactory<GamepadsBloc>(() => gamepads);
      addTearDown(() => getIt.unregister<GamepadsBloc>());
      getIt.registerFactory<AppGamesBloc>(() => appGames);
      addTearDown(() => getIt.unregister<AppGamesBloc>());
      final router = await pumpRouter(tester);
      await tester.tap(find.text(_longName));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/bottles/$_longName');
      expect(find.byType(BottleDetailView), findsOneWidget);
      expect(
        tester.widget<SideBar>(find.byType(SideBar)).location,
        '/bottles/$_longName',
      );
    });

    // switch-support SA18: the item under Library opens the Switch page, and
    // it is the one marked.
    testWidgets('the Switch item of the sidebar opens /switch, and marks it', (
      tester,
    ) async {
      final router = await pumpRouter(tester);
      final bar = find.byType(SideBar);
      bool selected(String label) => tester
          .widget<Semantics>(
            find.descendant(
              of: bar,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Semantics && widget.properties.label == label,
              ),
            ),
          )
          .properties
          .selected!;

      await tester.tap(
        find.descendant(of: bar, matching: find.text(en.navSwitch)),
      );
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/switch');
      expect(find.byType(SwitchPage), findsOneWidget);
      verify(() => switchGames.add(const SwitchEvent.load())).called(1);
      expect(selected(en.navSwitch), isTrue);
      expect(selected(en.navLibrary), isFalse);
    });

    // switch-support SA12: what the Switch section tells reaches whatever
    // page shows, in the app's language: a game that ended badly as a
    // warning, an add as a success, a failure as an error, and never the
    // failure's detail (L9).
    for (final locale in const [Locale('en'), Locale('es')]) {
      testWidgets('Switch notices and errors toast on the library '
          '(${locale.languageCode})', (tester) async {
        final l10n = lookupAppL10n(locale);
        final states = StreamController<SwitchState>();
        addTearDown(states.close);
        whenListen(
          switchGames,
          states.stream,
          initialState: const SwitchState(isLoading: false),
        );
        final router = await pumpRouter(tester, locale: locale);
        expect(router.state.matchedLocation, '/library');

        /// The bloc emits [state], and the toast it brings, if any, slides
        /// in: a toast is only found once it has some height.
        Future<void> emit(SwitchState state) async {
          states.add(state);
          await tester.pumpAndSettle();
        }

        /// The kind of each toast that says [text].
        List<ToastificationType?> kinds(String text) => [
          for (final toast in tester.widgetList<BuiltInToastBuilder>(
            find.ancestor(
              of: find.text(text),
              matching: find.byType(BuiltInToastBuilder),
            ),
          ))
            toast.type,
        ];

        const exited = SwitchNotice.exited('Bodega Test', 1);
        const running = AppError.switchGameRunning(
          '/g/a.nsp',
          detail: 'DETAIL-7f3',
        );
        const added = SwitchNotice.added(3, 2);
        final failure = l10n.errSwitchGameRunning('/g/a.nsp');

        // A game that ended badly: a warning.
        await emit(
          const SwitchState(isLoading: false, notice: exited, noticeId: 1),
        );
        expect(kinds(switchNoticeText(l10n, exited)), [
          ToastificationType.warning,
        ]);

        // A failure: an error, in words of the ARBs. The notice the state
        // keeps is no new one.
        await emit(
          const SwitchState(
            isLoading: false,
            notice: exited,
            noticeId: 1,
            error: running,
          ),
        );
        expect(kinds(failure), [ToastificationType.error]);
        expect(find.text(switchNoticeText(l10n, exited)), findsOneWidget);

        // The bloc clears its error before each call: the same failure
        // again is a second toast.
        await emit(
          const SwitchState(isLoading: false, notice: exited, noticeId: 1),
        );
        await emit(
          const SwitchState(
            isLoading: false,
            notice: exited,
            noticeId: 1,
            error: running,
          ),
        );
        expect(kinds(failure), [
          ToastificationType.error,
          ToastificationType.error,
        ]);

        // What an add found: a success. The error it keeps is no new one.
        await emit(
          const SwitchState(
            isLoading: false,
            notice: added,
            noticeId: 2,
            error: running,
          ),
        );
        expect(kinds(switchNoticeText(l10n, added)), [
          ToastificationType.success,
        ]);
        expect(find.text(failure), findsNWidgets(2));

        // The same notice under a new id is a new toast.
        await emit(
          const SwitchState(
            isLoading: false,
            notice: added,
            noticeId: 3,
            error: running,
          ),
        );
        expect(kinds(switchNoticeText(l10n, added)), [
          ToastificationType.success,
          ToastificationType.success,
        ]);

        // Keys copied over others: the second line names the backup (KB2).
        const kept = SwitchNotice.keysAdded('Ryubing', 1, [
          'prod.keys.20261203-090507.bak',
        ]);
        await emit(
          const SwitchState(isLoading: false, notice: kept, noticeId: 4),
        );
        expect(kinds(switchNoticeText(l10n, kept)), [
          ToastificationType.success,
        ]);
        expect(
          find.textContaining(
            'prod.keys.20261203-090507.bak',
            findRichText: true,
          ),
          findsOneWidget,
        );

        // Never the failure's detail (L9).
        expect(
          find.textContaining('DETAIL-7f3', findRichText: true),
          findsNothing,
        );
        if (locale.languageCode == 'es') _expectNoEnglishLiterals(tester);

        // They close by themselves after 5 s: no timer outlives the test.
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
        expect(find.byType(BuiltInToastBuilder), findsNothing);
      });
    }

    testWidgets('/bottles leads to the library', (tester) async {
      final router = await pumpRouter(tester);
      router.go('/catalog');
      await tester.pumpAndSettle();
      router.go('/bottles');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/library');
    });

    // go_router's own page would say "Page Not Found", in English (L7).
    for (final locale in const [Locale('en'), Locale('es')]) {
      testWidgets('an unknown path says so, with a way back '
          '(${locale.languageCode})', (tester) async {
        final l10n = lookupAppL10n(locale);
        final router = await pumpRouter(tester, locale: locale);
        router.go('/nope');
        await tester.pumpAndSettle();

        expect(find.byType(EmptyState), findsOneWidget);
        expect(find.text(l10n.routeNotFoundTitle), findsOneWidget);
        expect(find.text(l10n.routeNotFoundMessage('/nope')), findsOneWidget);
        expect(find.text('Page Not Found'), findsNothing);
        if (locale.languageCode == 'es') _expectNoEnglishLiterals(tester);

        await tester.tap(find.text(l10n.navBackToLibrary));
        await tester.pumpAndSettle();
        expect(router.state.matchedLocation, '/library');
      });
    }
  });
}
