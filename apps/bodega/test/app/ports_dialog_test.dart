import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:bodega/app/bloc/library/library_bloc.dart';
import 'package:bodega/app/bloc/ports/ports_bloc.dart';
import 'package:bodega/app/presentation/library/widgets/ports_dialog.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/bottle_ports.dart';
import 'package:bodega/domain/entities/library_app.dart';
import 'package:bodega/domain/entities/port_socket.dart';
import 'package:bodega/domain/repository/ports_repository.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../support/pump.dart';

class _MockLibrary extends MockBloc<LibraryEvent, LibraryState>
    implements LibraryBloc {}

class _MockPorts extends Mock implements PortsRepository {}

/// url_launcher's platform: it records each page it is asked to open.
class _FakeBrowser extends UrlLauncherPlatform {
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return true;
  }
}

const _app = LibraryApp(
  bottle: 'Media',
  key: 'player/player.exe',
  id: 'custom',
  title: 'Player',
  exe: r'C:\Player\Player.exe',
);

const _running = LibraryState(
  isLoading: false,
  running: {
    'Media': {'player/player.exe'},
  },
);

/// Player as seen live on the Mac, its wineserver with one socket of its own
/// and a service with none, in pid order as the engine gives them.
const _ports = BottlePorts(
  processes: [
    ProcessPorts(
      pid: 30001,
      name: 'wineserver',
      sockets: [
        PortSocket(protocol: PortProtocol.udp, address: '*', port: 5000),
      ],
    ),
    ProcessPorts(pid: 30020, name: 'services.exe'),
    ProcessPorts(
      pid: 30039,
      name: 'Player.exe',
      sockets: [
        PortSocket(
          protocol: PortProtocol.tcp,
          address: '*',
          port: 51557,
          state: TcpState.listen,
        ),
        PortSocket(protocol: PortProtocol.udp, address: '*', port: 48912),
        PortSocket(
          protocol: PortProtocol.tcp,
          address: '127.0.0.1',
          port: 51557,
          remoteAddress: '127.0.0.1',
          remotePort: 51749,
          state: TcpState.established,
        ),
      ],
    ),
  ],
  lan: [
    LanAddress(name: 'feth7800', address: '10.78.42.2', room: true),
    LanAddress(name: 'en0', address: '192.168.1.20'),
  ],
);

void main() {
  final en = lookupAppL10n(const Locale('en'));
  late _MockLibrary library;
  late _MockPorts repository;
  late StreamController<LibraryState> libraryStates;

  setUp(() {
    library = _MockLibrary();
    libraryStates = StreamController<LibraryState>();
    whenListen(library, libraryStates.stream, initialState: _running);
    repository = _MockPorts();
    when(() => repository.ports(any())).thenAnswer((_) async => right(_ports));
    getIt.registerFactory<PortsBloc>(() => PortsBloc(repository));
  });
  tearDown(() async {
    await libraryStates.close();
    await getIt.reset();
  });

  /// Opens the dialog as the menu does, and lets its first read arrive.
  Future<void> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 1000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BlocProvider<LibraryBloc>.value(
        value: library,
        child: wrapApp(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showPorts(context, _app),
                child: const Text('ports'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ports'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  double top(WidgetTester tester, Finder finder) =>
      tester.getTopLeft(finder).dy;

  testWidgets('AP9 AP11 the app first, listening before connections, and '
      "this computer's LAN addresses", (tester) async {
    await open(tester);

    expect(find.text(en.portsTitle('Player')), findsOneWidget);
    final app = find.text(en.portsProcess('Player.exe', 30039));
    final server = find.text(en.portsProcess('wineserver', 30001));
    expect(top(tester, app), lessThan(top(tester, server)));
    // The wineserver's group says why its sockets have no program (AP4).
    expect(find.text(en.portsServerHint), findsOneWidget);
    expect(
      top(tester, server),
      lessThan(top(tester, find.text(en.portsServerHint))),
    );
    // A process without sockets that is not the app's is left out.
    expect(find.text(en.portsProcess('services.exe', 30020)), findsNothing);

    final listening = find.text(en.portsListening).first;
    final listen = find.text('*:51557');
    final connections = find.text(en.portsConnections);
    final established = find.text('127.0.0.1:51557 → 127.0.0.1:51749');
    expect(top(tester, app), lessThan(top(tester, listening)));
    expect(top(tester, listening), lessThan(top(tester, listen)));
    expect(
      top(tester, find.text('*:48912')),
      lessThan(top(tester, connections)),
    );
    expect(top(tester, connections), lessThan(top(tester, established)));
    expect(find.text('LISTEN'), findsOneWidget);
    expect(find.text('ESTABLISHED'), findsOneWidget);
    expect(find.text('UDP'), findsNWidgets(2));

    expect(find.text(en.portsLanTitle), findsOneWidget);
    expect(find.text('192.168.1.20'), findsOneWidget);
    expect(find.text('en0'), findsOneWidget);
    expect(find.text('10.78.42.2'), findsOneWidget);
    // LN10: the room's address is named so, not by its interface.
    expect(find.text(en.portsBodegaRoom), findsOneWidget);
    expect(find.text('feth7800'), findsNothing);
  });

  testWidgets('AP10 a listening port opens in the browser and copies the '
      'address friends reach', (tester) async {
    final browser = _FakeBrowser();
    final before = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = browser;
    addTearDown(() => UrlLauncherPlatform.instance = before);
    final copied = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text']);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await open(tester);

    // Only the listening TCP socket has them: not UDP, not a connection.
    expect(find.byTooltip(en.portsOpenBrowser), findsOneWidget);
    await tester.tap(find.byTooltip(en.portsOpenBrowser));
    await tester.pump();
    expect(browser.opened, ['http://127.0.0.1:51557/']);

    // LN10: the room's address comes first, so a friend there gets it.
    await tester.tap(find.byTooltip(en.portsCopy('10.78.42.2:51557')));
    await tester.pump();
    expect(copied, ['10.78.42.2:51557']);
    // The toast's stay, then its way out.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("AP9 the app's own process without ports says so", (
    tester,
  ) async {
    when(() => repository.ports(any())).thenAnswer(
      (_) async => right(
        _ports.copyWith(
          processes: [
            const ProcessPorts(pid: 30039, name: 'Player.exe'),
            const ProcessPorts(
              pid: 30050,
              name: 'Helper.exe',
              sockets: [
                PortSocket(protocol: PortProtocol.udp, address: '*', port: 9),
              ],
            ),
          ],
        ),
      ),
    );
    await open(tester);
    expect(find.text(en.portsProcess('Player.exe', 30039)), findsOneWidget);
    expect(find.text(en.portsProcessNone), findsOneWidget);
    expect(find.text(en.portsProcessNoneServer), findsNothing);
    expect(find.text(en.portsNoneTitle), findsNothing);
  });

  testWidgets("AP9 AP4 on the Native engine the server may hold the app's "
      'ports: the app says to look there', (tester) async {
    when(() => repository.ports(any())).thenAnswer(
      (_) async => right(
        _ports.copyWith(
          processes: [
            const ProcessPorts(pid: 30039, name: 'Player.exe'),
            _ports.processes.first,
          ],
        ),
      ),
    );
    await open(tester);
    expect(find.text(en.portsProcessNoneServer), findsOneWidget);
    expect(find.text(en.portsProcessNone), findsNothing);
  });

  testWidgets('AP9 AP11 nothing open anywhere, and no network', (tester) async {
    when(() => repository.ports(any())).thenAnswer(
      (_) async => right(
        const BottlePorts(
          processes: [ProcessPorts(pid: 30020, name: 'services.exe')],
        ),
      ),
    );
    await open(tester);
    expect(find.text(en.portsNoneTitle), findsOneWidget);
    expect(find.text(en.portsNoneMessage('Player', 'Media')), findsOneWidget);
    expect(find.text(en.portsNoLan), findsOneWidget);
  });

  testWidgets('AP12 read every 2 s while open, and never once closed', (
    tester,
  ) async {
    await open(tester);
    verify(() => repository.ports('Media')).called(1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    verify(() => repository.ports('Media')).called(2);

    await tester.tap(find.text(en.commonClose));
    await tester.pumpAndSettle();
    expect(find.byType(PortsDialog), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    verifyNever(() => repository.ports(any()));
  });

  testWidgets('AP12 once the app stops, the dialog says so and reads no more', (
    tester,
  ) async {
    await open(tester);
    verify(() => repository.ports('Media')).called(1);
    libraryStates.add(const LibraryState(isLoading: false));
    await tester.pump();
    await tester.pump();
    expect(find.text(en.portsNotRunningTitle('Player')), findsOneWidget);
    expect(find.text('*:51557'), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    verifyNever(() => repository.ports(any()));
  });
}
