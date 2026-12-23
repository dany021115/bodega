import 'dart:convert';
import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

/// A stand-in for `bodega-lan` that prints [version], or, run as a room,
/// records what it reads in `in.txt` beside it and answers with [events].
File fakeHelper(Directory dir, {String version = '0.1.0', List<Map>? events}) {
  final file = File('${dir.path}/bodega-lan-$version');
  final lines = [for (final e in events ?? const []) "echo '${jsonEncode(e)}'"];
  file.writeAsStringSync('''#!/bin/sh
if [ "\$1" = --version ]; then echo $version; exit 0; fi
read -r first; echo "\$first" >> "${dir.path}/in.txt"
${lines.join('\n')}
while read -r line; do
  echo "\$line" >> "${dir.path}/in.txt"
  [ "\$line" = '{"cmd":"leave"}' ] && exit 0
done
''');
  Process.runSync('chmod', ['755', file.path]);
  return file;
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('lan_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  group('LN1 installing the helper', () {
    test(
      'installed: set-user-ID, the owner, and the shipped version',
      () async {
        final uid = int.parse('${Process.runSync('id', ['-u']).stdout}'.trim());
        final shipped = fakeHelper(dir).path;
        final target = '${dir.path}/installed/bodega-lan';
        Future<bool> installed() =>
            lanInstalled(target: target, shipped: shipped, owner: uid);

        expect(await installed(), isFalse);
        // What the prompt's install does, but for the owner.
        Directory('${dir.path}/installed').createSync();
        Process.runSync('install', ['-m', '4755', shipped, target]);
        expect(
          File(target).statSync().mode & 0xfff,
          int.parse('4755', radix: 8),
        );
        expect(await installed(), isTrue);
        // Root owns the real one: this copy isn't root's.
        expect(await lanInstalled(target: target, shipped: shipped), uid == 0);
        // An update shipped another helper.
        expect(
          await lanInstalled(
            target: target,
            shipped: fakeHelper(dir, version: '0.2.0').path,
            owner: uid,
          ),
          isFalse,
        );
        Process.runSync('chmod', ['755', target]);
        expect(await installed(), isFalse);
      },
    );

    test('the prompt names only the two paths, quoted', () {
      const staged = "/Users/a b/it's/bodega-lan";
      const target = '/Library/PrivilegedHelperTools/bodega-lan';
      expect(lanInstallCommand(staged: staged, target: target, mac: true), [
        'osascript',
        '-e',
        r'do shell script "/bin/mkdir -p '
            r"'/Library/PrivilegedHelperTools' && "
            r'/usr/bin/install -o root -g wheel -m 4755 '
            r"'/Users/a b/it'\\''s/bodega-lan' "
            r"'/Library/PrivilegedHelperTools/bodega-lan'"
            r'" with administrator privileges',
      ]);
      expect(
        lanInstallCommand(
          staged: '/h/lan/bodega-lan',
          target: '/t',
          mac: false,
          pkexec: true,
        ),
        [
          'pkexec',
          '/usr/bin/install',
          '-D',
          '-o',
          'root',
          '-g',
          'root',
          '-m',
          '4755',
          '/h/lan/bodega-lan',
          '/t',
        ],
      );
      expect(
        lanInstallCommand(
          staged: '/h/b',
          target: '/t',
          mac: false,
          pkexec: false,
        ),
        isNull,
      );
      expect(
        lanSudoLine(staged: '/h/b', target: '/t'),
        "sudo install -D -o root -g root -m 4755 '/h/b' '/t'",
      );
      expect(lanUninstallCommand(target: '/t', mac: false, pkexec: true), [
        'pkexec',
        '/bin/rm',
        '-f',
        '/t',
      ]);
      expect(lanUninstallCommand(target: '/t', mac: true), [
        'osascript',
        '-e',
        "do shell script \"/bin/rm -f '/t'\" with administrator privileges",
      ]);
    });
  });

  test('LN4 the helper\'s lines make the room\'s state', () {
    LanState s = (
      iface: null,
      code: null,
      address: null,
      players: const [],
      dropped: 0,
      error: null,
      closed: false,
      ended: false,
    );
    for (final line in [
      '{"event":"iface","name":"feth7800"}',
      '{"event":"opened","code":"abc","address":"10.78.42.1","prefix":24,"mtu":1100}',
      '{"event":"players","players":[{"name":"Ana","address":"10.78.42.2","path":"relay"}]}',
      'not json',
      '{"event":"unknown"}',
      '{"event":"status","dropped":3}',
      '{"event":"error","error":"lost"}',
      '{"event":"closed"}',
    ]) {
      s = lanStateAfter(s, line);
    }
    expect(s.players, [(name: 'Ana', address: '10.78.42.2', path: 'relay')]);
    expect(s, (
      iface: 'feth7800',
      code: 'abc',
      address: '10.78.42.1',
      players: s.players,
      dropped: 3,
      error: 'lost',
      closed: true,
      ended: false,
    ));
  });

  test(
    'LN4 a room: its first line, the ports every 2 s, the room file, leave',
    () async {
      final home = dir.path;
      final helper = fakeHelper(
        dir,
        events: [
          {'event': 'iface', 'name': 'feth7800'},
          {
            'event': 'opened',
            'code': 'abc',
            'address': '10.78.42.1',
            'prefix': 24,
            'mtu': 1100,
          },
        ],
      );
      final room = await LanRoom.open(
        home,
        name: 'Daniel',
        relay: 'https://relay.example./',
        helper: helper.path,
        ports: () => {6112, 47624},
      );
      final opened = await room.states.firstWhere((s) => s.code != null);
      expect(opened.address, '10.78.42.1');
      expect(jsonDecode(File('$home/lan/room.json').readAsStringSync()), {
        'iface': 'feth7800',
        'address': '10.78.42.1',
      });
      await Future<void>.delayed(const Duration(milliseconds: 2300));
      await room.leave();
      expect(room.state.ended, isTrue);
      expect(File('$home/lan/room.json').existsSync(), isFalse);
      expect(File('${dir.path}/in.txt').readAsLinesSync(), [
        '{"cmd":"open","name":"Daniel","relay":"https://relay.example./"}',
        '{"cmd":"ports","udp":[6112,47624]}',
        '{"cmd":"leave"}',
      ]);
    },
  );

  test('LN4 a member\'s room ends when the helper does', () async {
    final helper = fakeHelper(
      dir,
      events: [
        {'event': 'error', 'error': 'wrong-code'},
      ],
    );
    File(helper.path).writeAsStringSync(
      File(helper.path)
          .readAsStringSync()
          .replaceFirst('while read', 'exit 1\nwhile read'),
    );
    final room = await LanRoom.join(
      dir.path,
      code: ' abc \n',
      name: 'Ana',
      helper: helper.path,
      ports: () => const {},
    );
    final last = await room.states.last;
    expect(last.error, 'wrong-code');
    expect(last.ended, isTrue);
    expect(File('${dir.path}/in.txt').readAsLinesSync(), [
      '{"cmd":"join","name":"Ana","code":"abc"}',
    ]);
  });

  test('LN6 the relay: Bodega\'s, unless the home names another', () {
    expect(lanRelayOf(dir.path), lanRelay);
    Directory('${dir.path}/lan').createSync();
    File('${dir.path}/lan/relay').writeAsStringSync('https://relay.mine./\n');
    expect(lanRelayOf(dir.path), 'https://relay.mine./');
  });

  test('LN7 the ports are listed on another isolate, beside a room', () async {
    // The app asks from beside its room, whose process no isolate message can
    // carry: an Isolate.run closure made here would hold it too.
    final room = await Process.start('sleep', ['5']);
    addTearDown(room.kill);
    Future<Set<int>> ports() =>
        room.pid > 0 ? lanPortsInBackground(dir.path) : Future.value({});
    expect(await ports(), isEmpty);
  });

  test(
    'LN7 the ports set: Native bottles on the Mac, all on Linux, switch on',
    () {
      NetSocket udp(int port) => (
        id: '$port',
        protocol: NetProtocol.udp,
        ipv6: false,
        address: '*',
        port: port,
        remoteAddress: null,
        remotePort: null,
        state: null,
      );
      final bottles = [
        (
          lanPlay: true,
          mach9: true,
          processes: [
            (pid: 1, name: 'a.exe', sockets: [udp(6112)]),
          ],
        ),
        (
          lanPlay: true,
          mach9: false,
          processes: [
            (pid: 2, name: 'b.exe', sockets: [udp(7777)]),
          ],
        ),
        (
          lanPlay: false,
          mach9: true,
          processes: [
            (pid: 3, name: 'c.exe', sockets: [udp(8888)]),
          ],
        ),
        (
          lanPlay: true,
          mach9: true,
          processes: [
            (
              pid: 4,
              name: 'd.exe',
              sockets: [
                (
                  id: 't',
                  protocol: NetProtocol.tcp,
                  ipv6: false,
                  address: '*',
                  port: 9999,
                  remoteAddress: null,
                  remotePort: null,
                  state: TcpState.listen,
                ),
              ],
            ),
          ],
        ),
      ];
      expect(lanPortsOf(bottles, mac: true), {6112});
      expect(lanPortsOf(bottles, mac: false), {6112, 7777});
    },
  );

  group('LN11 bodega lan', () {
    test('arguments', () {
      expect(parseLanRoom([], join: false), (
        code: null,
        name: null,
        relay: null,
      ));
      expect(
        parseLanRoom(['--name', 'Ana', '--relay', 'https://r./'], join: false),
        (code: null, name: 'Ana', relay: 'https://r./'),
      );
      expect(parseLanRoom(['abc'], join: false), isNull);
      expect(parseLanRoom(['abc', '--name', 'Ana'], join: true), (
        code: 'abc',
        name: 'Ana',
        relay: null,
      ));
      expect(parseLanRoom([], join: true), isNull);
      expect(parseLanRoom(['abc', '--relay', 'x'], join: true), isNull);
      expect(parseLanRoom(['a', 'b'], join: true), isNull);
      expect(lanVerb(['open', '--bad'], StringBuffer()), isNull);
      expect(lanVerb(['install'], StringBuffer()), isNotNull);
    });

    test('open and join ask for the helper first', () async {
      for (final args in [
        ['open'],
        ['join', 'abc'],
      ]) {
        await expectLater(
          lanVerb(args, StringBuffer())!(dir.path),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              'Install the helper first: bodega lan install',
            ),
          ),
        );
      }
    });
  });

  group('windows-rooms: Windows has only rooms', () {
    test('WR1 the data folder is under LOCALAPPDATA, made if missing', () {
      final home = bodegaHome({'LOCALAPPDATA': dir.path}, windows: true);
      expect(home, '${dir.path}\\Bodega');
      expect(Directory(home).existsSync(), isTrue);
      expect(() => bodegaHome({}, windows: true), throwsStateError);
    });

    test(
      'WR2 the helper is bodega-lan.exe, and installed means the service',
      () async {
        expect(
          lanShippedBeside(r'C:\Program Files\Bodega', windows: true),
          r'C:\Program Files\Bodega\bodega-lan.exe',
        );
        expect(
          lanShippedBeside('/opt/bodega', windows: false),
          '/opt/bodega/bodega-lan',
        );
        // No sc.exe here: not installed, and no error.
        expect(await lanInstalled(windows: true), isFalse);
      },
    );

    test('WR5 no bottles, so no ports', () {
      expect(lanPorts(dir.path, windows: true), isEmpty);
    });
  });
}
