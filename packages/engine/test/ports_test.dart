import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

import '_mac.dart';
import 'runtimes_test.dart' show mach9Bottle;

/// The Mac, with each prefix's processes and each pid's sockets given by the
/// test; it records the pids it was asked about.
class _PortsMac extends TestMac {
  final Map<String, List<WineProcess>> byPrefix = {};
  final Map<int, List<NetSocket>> sockets = {};
  List<int>? askedPids;

  @override
  List<WineProcess> wineProcesses(String prefix) => byPrefix[prefix] ?? [];

  @override
  Map<int, List<NetSocket>> processSockets(List<int> pids) {
    askedPids = pids;
    return {
      for (final pid in pids)
        if (sockets[pid] case final held?) pid: held,
    };
  }
}

/// `lsof -nP -a -p 30039,30001 -i -F pdPnTt` for Player and its wineserver,
/// as this Mac's lsof prints it: the wineserver holds Player's listening
/// socket too, with the same kernel address.
const _lsof = '''
p30039
f109
tIPv4
d0x4e06b96533fca861
PTCP
n*:51557
TST=LISTEN
TQR=0
TQS=0
f121
tIPv4
d0x5a52b1072d671cb0
PUDP
n*:48912
f144
tIPv4
d0x60d16301dc0ce801
PTCP
n127.0.0.1:51557->127.0.0.1:51749
TST=ESTABLISHED
TQR=0
TQS=0
f204
tIPv4
d0xcfcbacc030413883
PTCP
n127.0.0.1:52145->127.0.0.1:51557
TST=CLOSE_WAIT
TQR=0
TQS=0
f230
tIPv6
d0x00000000000a1111
PTCP
n[::1]:8080
TST=LISTEN
TQR=0
TQS=0
f231
tIPv6
d0x00000000000a2222
PTCP
n[::1]:*
TST=CLOSED
p30001
f40
tIPv4
d0x4e06b96533fca861
PTCP
n*:51557
TST=LISTEN
TQR=0
TQS=0
''';

NetSocket _socket(
  String id,
  int port, {
  NetProtocol protocol = NetProtocol.tcp,
  TcpState? state = TcpState.listen,
  String address = '*',
  bool ipv6 = false,
  String? remoteAddress,
  int? remotePort,
}) => (
  id: id,
  protocol: protocol,
  ipv6: ipv6,
  address: address,
  port: port,
  remoteAddress: remoteAddress,
  remotePort: remotePort,
  state: protocol == NetProtocol.udp ? null : state,
);

WineProcess _process(int pid, String command) =>
    (pid: pid, cpu: 0.0, command: command);

/// [ports] as lists, which `equals` compares deeply: a record compares its
/// list by identity.
List<List<Object>> _flat(List<ProcessPorts> ports) => [
  for (final (:pid, :name, :sockets) in ports) [pid, name, sockets],
];

void main() {
  group('AP3 the Mac: lsof', () {
    test('each socket with its id, ends and state; no port is no socket', () {
      final found = parseLsofSockets(_lsof);
      expect(found.keys, unorderedEquals([30039, 30001]));
      expect(found[30039], [
        _socket('0x4e06b96533fca861', 51557),
        _socket('0x5a52b1072d671cb0', 48912, protocol: NetProtocol.udp),
        _socket(
          '0x60d16301dc0ce801',
          51557,
          address: '127.0.0.1',
          remoteAddress: '127.0.0.1',
          remotePort: 51749,
          state: TcpState.established,
        ),
        _socket(
          '0xcfcbacc030413883',
          52145,
          address: '127.0.0.1',
          remoteAddress: '127.0.0.1',
          remotePort: 51557,
          state: TcpState.closeWait,
        ),
        // In brackets for lsof, bare here; `[::1]:*` has no port.
        _socket('0x00000000000a1111', 8080, address: '::1', ipv6: true),
      ]);
      expect(found[30001], [_socket('0x4e06b96533fca861', 51557)]);
    });

    test("the Mac's names for TCP states, and an unknown one", () {
      expect(TcpState.named('SYN_RCVD'), TcpState.synReceived);
      expect(TcpState.named('FIN_WAIT_2'), TcpState.finWait2);
      expect(TcpState.named('ESTABLISHED'), TcpState.established);
      expect(TcpState.named('BOUND'), TcpState.other);
    });

    test("this process's own sockets, through the real lsof", () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      final client = await Socket.connect(
        InternetAddress.loopbackIPv4,
        server.port,
      );
      addTearDown(() async {
        await client.close();
        await server.close();
        udp.close();
      });
      // A pid that is gone makes lsof exit 1; ours are still listed.
      final found =
          const TestMac().processSockets([pid, 999999])[pid] ??
          const <NetSocket>[];
      bool has(bool Function(NetSocket) test) => found.any(test);
      expect(
        has(
          (s) =>
              s.protocol == NetProtocol.tcp &&
              s.address == '127.0.0.1' &&
              s.port == server.port &&
              s.state == TcpState.listen,
        ),
        isTrue,
        reason: '$found',
      );
      expect(
        has(
          (s) =>
              s.protocol == NetProtocol.udp &&
              s.address == '*' &&
              s.port == udp.port &&
              s.state == null,
        ),
        isTrue,
        reason: '$found',
      );
      expect(
        has(
          (s) =>
              s.port == client.port &&
              s.remotePort == server.port &&
              s.state == TcpState.established,
        ),
        isTrue,
        reason: '$found',
      );
      expect(const TestMac().processSockets([]), isEmpty);
    }, testOn: 'mac-os');
  });

  group('AP3 Linux: /proc', () {
    const tcp = '''
  sl  local_address rem_address   st tx_queue rx_queue tr tm->when retrnsmt   uid  timeout inode
   0: 00000000:C965 00000000:0000 0A 00000000:00000000 00:00000000 00000000  1000        0 41001 1 0000000000000000 100 0 0 10 0
   1: 0100007F:C965 0100007F:CA25 01 00000000:00000000 00:00000000 00000000  1000        0 41002 1 0000000000000000 20 4 30 10 -1
   2: 0201A8C0:CBB1 0100007F:C965 08 00000000:00000000 00:00000000 00000000  1000        0 41003 1 0000000000000000 20 4 30 10 -1
   3: 0100007F:1F90 0100007F:D2A0 06 00000000:00000000 03:00000F2E 00000000     0        0 0 3 0000000000000000
   4: 0201A8C0:0000 00000000:0000 07 00000000:00000000 00:00000000 00000000  1000        0 41009 1 0000000000000000 100 0 0 10 0
''';
    const tcp6 = '''
  sl  local_address                         remote_address                        st tx_queue rx_queue tr tm->when retrnsmt   uid  timeout inode
   0: 00000000000000000000000001000000:1F90 00000000000000000000000000000000:0000 0A 00000000:00000000 00:00000000 00000000  1000        0 41004 1 0000000000000000 100 0 0 10 0
   1: 00000000000000000000000000000000:1B58 00000000000000000000000000000000:0000 0A 00000000:00000000 00:00000000 00000000  1000        0 41005 1 0000000000000000 100 0 0 10 0
   2: B80D0120000000000000000005000000:1B58 B80D0120000000000000000009000000:D2A0 01 00000000:00000000 00:00000000 00000000  1000        0 41008 1 0000000000000000 100 0 0 10 0
''';
    const udp = '''
   sl  local_address rem_address   st tx_queue rx_queue tr tm->when retrnsmt   uid  timeout inode ref pointer drops
  500: 00000000:BF10 00000000:0000 07 00000000:00000000 00:00000000 00000000  1000        0 41006 2 0000000000000000 0
''';

    test('IPv4: little-endian address, big-endian port, hex state', () {
      expect(parseProcNet(tcp, NetProtocol.tcp, ipv6: false), {
        '41001': _socket('41001', 51557),
        '41002': _socket(
          '41002',
          51557,
          address: '127.0.0.1',
          remoteAddress: '127.0.0.1',
          remotePort: 51749,
          state: TcpState.established,
        ),
        '41003': _socket(
          '41003',
          52145,
          address: '192.168.1.2',
          remoteAddress: '127.0.0.1',
          remotePort: 51557,
          state: TcpState.closeWait,
        ),
        // TIME_WAIT with no owner (inode 0) and an unbound one are left out.
      });
    });

    test('IPv6: four little-endian words', () {
      expect(parseProcNet(tcp6, NetProtocol.tcp, ipv6: true), {
        '41004': _socket('41004', 8080, address: '::1', ipv6: true),
        '41005': _socket('41005', 7000, ipv6: true),
        '41008': _socket(
          '41008',
          7000,
          address: '2001:db8::5',
          ipv6: true,
          remoteAddress: '2001:db8::9',
          remotePort: 53920,
          state: TcpState.established,
        ),
      });
    });

    test('UDP has no state, and no remote end when not connected', () {
      expect(parseProcNet(udp, NetProtocol.udp, ipv6: false), {
        '41006': _socket('41006', 48912, protocol: NetProtocol.udp),
      });
    });

    test('fd links name the inodes; other links and gone pids give none', () {
      final proc = Directory.systemTemp.createTempSync('bodega-proc');
      addTearDown(() => proc.deleteSync(recursive: true));
      void fd(int pid, int n, String target) =>
          Link('${proc.path}/$pid/fd/$n').createSync(target, recursive: true);
      fd(30039, 109, 'socket:[41001]');
      fd(30039, 3, '/dev/null');
      fd(30039, 7, 'anon_inode:[eventpoll]');
      fd(30039, 121, 'socket:[41006]');
      fd(30001, 40, 'socket:[41001]');
      fd(30050, 5, 'pipe:[777]');
      Directory('${proc.path}/net').createSync();
      File('${proc.path}/net/tcp').writeAsStringSync(tcp);
      File('${proc.path}/net/udp').writeAsStringSync(udp);

      final found = procSockets([30039, 30001, 30050, 99999], proc: proc.path);
      expect(found.keys, unorderedEquals([30039, 30001]));
      expect(
        found[30039],
        unorderedEquals([
          _socket('41001', 51557),
          _socket('41006', 48912, protocol: NetProtocol.udp),
        ]),
      );
      expect(found[30001], [_socket('41001', 51557)]);
      expect(socketInode('socket:[41001]'), '41001');
      expect(socketInode('anon_inode:[eventpoll]'), isNull);
    });

    test("this process's own sockets, through the real /proc", () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      final found = const LinuxPlatform().processSockets([pid])[pid];
      expect(
        found,
        contains(
          predicate<NetSocket>(
            (s) => s.port == server.port && s.state == TcpState.listen,
          ),
        ),
      );
    }, testOn: 'linux');
  });

  group('AP4 each socket once, under the Windows process', () {
    test('not under the wineserver that holds it too', () {
      final listen = _socket('A', 51557);
      final mine = _socket('B', 60000, protocol: NetProtocol.udp);
      final shared = _socket('C', 7777);
      final v4 = _socket('D4', 7000);
      final v6 = _socket('D6', 7000, ipv6: true);
      final ports = attributePorts(
        [
          _process(30050, r'C:\windows\system32\svchost.exe -k x'),
          _process(30001, '/x/engine/bin/wineserver'),
          _process(30039, r'C:\Programs\Player\Player.exe'),
          _process(30020, r'C:\windows\system32\services.exe'),
        ],
        {
          30001: [listen, mine, shared],
          30039: [listen, v4, v6],
          // A socket a process holds twice (a dup'd fd) is listed once.
          30020: [shared, shared],
          30050: [shared],
        },
      );
      expect(_flat(ports), [
        // Only the wineserver holds B: it stays, under it.
        [
          30001,
          'wineserver',
          [mine],
        ],
        // Two Windows processes hold C: the lowest pid gets it.
        [
          30020,
          'services.exe',
          [shared],
        ],
        // IPv4 and IPv6 on the same port are two sockets.
        [
          30039,
          'Player.exe',
          [v4, v6, listen],
        ],
        [30050, 'svchost.exe', <NetSocket>[]],
      ]);
    });

    test("a bottle's processes, and only they, are asked", () {
      final mac = _PortsMac();
      hostPlatform = mac;
      addTearDown(() => hostPlatform = HostPlatform.detect());
      final home = Directory.systemTemp.createTempSync('bodega-ports');
      addTearDown(() => home.deleteSync(recursive: true));
      final dir = mach9Bottle(home.path, 'b');
      mac.byPrefix['$dir/prefix'] = [
        _process(30039, 'Player.exe'),
        _process(30001, '/x/bin/wineserver'),
      ];
      mac.byPrefix['/elsewhere/prefix'] = [_process(500, 'Other.exe')];
      mac.sockets
        ..[30039] = [_socket('A', 51557)]
        ..[30001] = [_socket('A', 51557)]
        ..[500] = [_socket('Z', 1)];

      expect(_flat(bottlePorts(home.path, 'b')), [
        [30001, 'wineserver', <NetSocket>[]],
        [
          30039,
          'Player.exe',
          [_socket('A', 51557)],
        ],
      ]);
      expect(mac.askedPids, unorderedEquals([30039, 30001]));
    });
  });

  test('AP5 listening TCP, then UDP, then connections, each by port', () {
    final established = _socket(
      'e',
      51557,
      address: '127.0.0.1',
      remoteAddress: '127.0.0.1',
      remotePort: 51749,
      state: TcpState.established,
    );
    final earlier = _socket(
      'e2',
      51557,
      address: '127.0.0.1',
      remoteAddress: '127.0.0.1',
      remotePort: 51700,
      state: TcpState.established,
    );
    final closeWait = _socket(
      'c',
      40000,
      address: '127.0.0.1',
      remoteAddress: '127.0.0.1',
      remotePort: 51557,
      state: TcpState.closeWait,
    );
    final udpHigh = _socket('u1', 48912, protocol: NetProtocol.udp);
    final udpLow = _socket('u2', 3074, protocol: NetProtocol.udp);
    final listenHigh = _socket('l1', 51557);
    final listenLow = _socket('l2', 80);
    final [(:sockets, pid: _, name: _)] = attributePorts(
      [_process(1, 'Game.exe')],
      {
        1: [
          established,
          udpHigh,
          closeWait,
          listenHigh,
          earlier,
          udpLow,
          listenLow,
        ],
      },
    );
    expect(sockets, [
      listenLow,
      listenHigh,
      udpLow,
      udpHigh,
      closeWait,
      earlier,
      established,
    ]);
  });

  test('AP6 the LAN addresses: IPv4, not loopback, not link-local', () {
    expect(
      lanAddressesOf([
        (name: 'lo0', address: InternetAddress('127.0.0.1')),
        (name: 'en0', address: InternetAddress('192.168.1.20')),
        (name: 'en0', address: InternetAddress('169.254.10.3')),
        (name: 'en0', address: InternetAddress('fe80::1')),
        (name: 'utun3', address: InternetAddress('2001:db8::1')),
      ]),
      [(name: 'en0', address: '192.168.1.20', room: false)],
    );
  });

  test('LN10 the room\'s address first, the rest as found', () {
    expect(
      lanAddressesOf([
        (name: 'en0', address: InternetAddress('192.168.8.212')),
        (name: 'bridge100', address: InternetAddress('172.16.255.254')),
        (name: 'feth7800', address: InternetAddress('10.78.42.2')),
        // The pair's other end has no IPv4 address: nothing to list.
        (name: 'feth7801', address: InternetAddress('fe80::1')),
      ], roomIface: 'feth7800'),
      [
        (name: 'feth7800', address: '10.78.42.2', room: true),
        (name: 'en0', address: '192.168.8.212', room: false),
        (name: 'bridge100', address: '172.16.255.254', room: false),
      ],
    );
  });

  group('LN7 the launch\'s variable', () {
    const room = (iface: 'feth7800', address: '10.78.42.2');

    test('on, in a room: its interface, and a log line', () {
      final lan = lanEnv(lanPlay: true, patched: true, room: room);
      expect(lan.env, {'BODEGA_LAN_IFACES': 'feth7800'});
      expect(lan.note, 'LAN play: feth7800');
    });

    test('on, no room: nothing, and the log says why', () {
      final lan = lanEnv(lanPlay: true, patched: true, room: null);
      expect(lan.env, isEmpty);
      expect(lan.note, 'LAN play: no room');
    });

    test('off, or a Wine without the patch: nothing at all', () {
      for (final (lanPlay, patched) in [(false, true), (true, false)]) {
        final lan = lanEnv(lanPlay: lanPlay, patched: patched, room: room);
        expect(lan.env, isEmpty);
        expect(lan.note, isNull);
      }
    });
  });

  group('AP7 bodega ports', () {
    test('one line per socket', () {
      expect(
        portLines([
          (pid: 30001, name: 'wineserver', sockets: const <NetSocket>[]),
          (
            pid: 30039,
            name: 'Player.exe',
            sockets: [
              _socket('a', 51557),
              _socket('b', 48912, protocol: NetProtocol.udp),
              _socket(
                'c',
                51557,
                address: '127.0.0.1',
                remoteAddress: '127.0.0.1',
                remotePort: 51749,
                state: TcpState.established,
              ),
              _socket(
                'd',
                8080,
                address: '::1',
                ipv6: true,
                remoteAddress: '::1',
                remotePort: 50000,
                state: TcpState.timeWait,
              ),
            ],
          ),
        ]),
        [
          'Player.exe  30039  TCP  *:51557  LISTEN',
          'Player.exe  30039  UDP  *:48912',
          'Player.exe  30039  TCP  127.0.0.1:51557 -> 127.0.0.1:51749  '
              'ESTABLISHED',
          'Player.exe  30039  TCP  [::1]:8080 -> [::1]:50000  TIME_WAIT',
        ],
      );
    });

    test('says when there are none', () {
      expect(portLines(const []), ['no ports open']);
      expect(
        portLines([(pid: 1, name: 'a.exe', sockets: const <NetSocket>[])]),
        ['no ports open'],
      );
    });

    test('is in the usage', () {
      expect(bodegaUsage, contains('bodega ports <bottle>'));
    });
  });
}
