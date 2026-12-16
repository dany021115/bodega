part of 'engine.dart';

/// A socket's transport (AP1), with the name hosts give it.
enum NetProtocol {
  tcp('TCP'),
  udp('UDP');

  const NetProtocol(this.token);

  final String token;
}

/// A TCP socket's state (AP2), with its standard name. [other] is any name
/// the host has beyond these.
enum TcpState {
  listen('LISTEN'),
  established('ESTABLISHED'),
  synSent('SYN_SENT'),
  synReceived('SYN_RECEIVED'),
  finWait1('FIN_WAIT_1'),
  finWait2('FIN_WAIT_2'),
  closeWait('CLOSE_WAIT'),
  closing('CLOSING'),
  lastAck('LAST_ACK'),
  timeWait('TIME_WAIT'),
  closed('CLOSED'),
  other('UNKNOWN');

  const TcpState(this.token);

  final String token;

  /// The state lsof names [name]: the Mac's `SYN_RCVD` is [synReceived].
  static TcpState named(String name) => name == 'SYN_RCVD'
      ? synReceived
      : values.where((state) => state.token == name).firstOrNull ?? other;
}

/// One TCP or UDP socket of a process (AP2). [id] tells one socket from
/// another, whoever holds it: its kernel address on the Mac, its inode on
/// Linux. [address] is `*` for any address; a socket that is not connected
/// has no remote end, and a UDP one has no [state].
typedef NetSocket = ({
  String id,
  NetProtocol protocol,
  bool ipv6,
  String address,
  int port,
  String? remoteAddress,
  int? remotePort,
  TcpState? state,
});

/// A process of a bottle and the sockets listed under it (AP4, AP5).
typedef ProcessPorts = ({int pid, String name, List<NetSocket> sockets});

/// One of this computer's addresses on the network, its interface, and
/// whether it is the address of the room this computer is in (AP6, LN10).
typedef LanAddress = ({String name, String address, bool room});

/// Every process of [bottle] with the sockets listed under it, in pid order
/// (AP1, AP4, AP5).
List<ProcessPorts> bottlePorts(String home, String bottle) {
  final processes = bottleProcesses(home, bottle);
  return attributePorts(
    processes,
    hostPlatform.processSockets([for (final process in processes) process.pid]),
  );
}

/// [processes] with the sockets [held] by pid, each socket once (AP4): under
/// the Windows process with the lowest pid that holds it, and under the
/// wineserver only when none does. In pid order, each one's sockets as
/// [_bySection] sorts them.
List<ProcessPorts> attributePorts(
  List<WineProcess> processes,
  Map<int, List<NetSocket>> held,
) {
  final sorted = [...processes]..sort((a, b) => a.pid.compareTo(b.pid));
  final owner = <String, int>{};
  for (final process in [
    ...sorted.where((process) => !isWineserver(process)),
    ...sorted.where(isWineserver),
  ]) {
    for (final socket in held[process.pid] ?? const <NetSocket>[]) {
      owner.putIfAbsent(socket.id, () => process.pid);
    }
  }
  final listed = <String>{};
  return [
    for (final process in sorted)
      (
        pid: process.pid,
        name: processName(process),
        sockets: _bySection([
          for (final socket in held[process.pid] ?? const <NetSocket>[])
            if (owner[socket.id] == process.pid && listed.add(socket.id))
              socket,
        ]),
      ),
  ];
}

/// What a process is called in a list of ports (AP5): its program's file name
/// as it runs (`Player.exe`), `wineserver`, or else its command's file name.
String processName(WineProcess process) {
  if (isWineserver(process)) return 'wineserver';
  return programFile(process.command) ??
      process.command.split(' ').first.split('/').last;
}

/// TCP in LISTEN, then UDP, then the other TCP sockets; within each, by local
/// port and then by the remote end (AP5).
List<NetSocket> _bySection(List<NetSocket> sockets) {
  int section(NetSocket socket) => socket.state == TcpState.listen
      ? 0
      : socket.protocol == NetProtocol.udp
      ? 1
      : 2;
  return sockets..sort(
    (a, b) => [
      section(a).compareTo(section(b)),
      a.port.compareTo(b.port),
      (a.remoteAddress ?? '').compareTo(b.remoteAddress ?? ''),
      (a.remotePort ?? 0).compareTo(b.remotePort ?? 0),
      (a.ipv6 ? 1 : 0).compareTo(b.ipv6 ? 1 : 0),
    ].firstWhere((order) => order != 0, orElse: () => 0),
  );
}

/// `<address>:<port>`, an IPv6 address in brackets; any address is `*`.
String endpoint(String address, int port, {required bool ipv6}) =>
    ipv6 && address != '*' ? '[$address]:$port' : '$address:$port';

/// What `bodega ports` prints (AP7): one line per socket, or `no ports open`.
List<String> portLines(List<ProcessPorts> processes) {
  final lines = [
    for (final (:pid, :name, :sockets) in processes)
      for (final socket in sockets)
        [
          name,
          '$pid',
          socket.protocol.token,
          [
            endpoint(socket.address, socket.port, ipv6: socket.ipv6),
            if ((socket.remoteAddress, socket.remotePort) case (
              final address?,
              final port?,
            ))
              '-> ${endpoint(address, port, ipv6: socket.ipv6)}',
          ].join(' '),
          ?socket.state?.token,
        ].join('  '),
  ];
  return lines.isEmpty ? const ['no ports open'] : lines;
}

/// `lsof -F pdPnTt` (AP3) as each pid's TCP and UDP sockets. A file's fields
/// run from its `f` line to the next `f` or `p`; `T` lines other than
/// `TST=` (queue sizes) are ignored, and a socket without a local port
/// (`*:*`) is no port.
Map<int, List<NetSocket>> parseLsofSockets(String output) {
  final found = <int, List<NetSocket>>{};
  int? pid;
  var file = <String, String>{};

  void flush() {
    final fields = file;
    file = {};
    final protocol = switch (fields['P']) {
      'TCP' => NetProtocol.tcp,
      'UDP' => NetProtocol.udp,
      _ => null,
    };
    final name = fields['n'];
    final owner = pid;
    if (owner == null || protocol == null || name == null) return;
    final ends = name.split('->');
    final local = _lsofEndpoint(ends.first);
    if (local == null) return;
    final remote = ends.length > 1 ? _lsofEndpoint(ends[1]) : null;
    (found[owner] ??= []).add((
      id: fields['d'] ?? '$owner/${fields['f']}',
      protocol: protocol,
      ipv6: fields['t'] == 'IPv6',
      address: local.$1,
      port: local.$2,
      remoteAddress: remote?.$1,
      remotePort: remote?.$2,
      state: protocol == NetProtocol.udp
          ? null
          : TcpState.named(fields['ST'] ?? ''),
    ));
  }

  for (final line in output.split('\n')) {
    if (line.isEmpty) continue;
    final value = line.substring(1);
    switch (line[0]) {
      case 'p':
        flush();
        pid = int.tryParse(value);
      case 'f':
        flush();
        file['f'] = value;
      case 'T' when value.startsWith('ST='):
        file['ST'] = value.substring(3);
      case 'T':
        break;
      case final tag:
        file[tag] = value;
    }
  }
  flush();
  return found;
}

/// lsof's `127.0.0.1:80`, `*:80` or `[::1]:80` as address and port; null
/// when the port is `*`.
(String, int)? _lsofEndpoint(String text) {
  final colon = text.lastIndexOf(':');
  if (colon < 0) return null;
  final port = int.tryParse(text.substring(colon + 1));
  if (port == null) return null;
  var address = text.substring(0, colon);
  if (address.startsWith('[') && address.endsWith(']')) {
    address = address.substring(1, address.length - 1);
  }
  return (address, port);
}

/// The inode of a `/proc/<pid>/fd` link's target `socket:[12345]`, or null
/// for anything else.
String? socketInode(String target) =>
    RegExp(r'^socket:\[(\d+)\]$').firstMatch(target)?.group(1);

/// The TCP states of Linux's `/proc/net/tcp`, by their hex code.
const _procTcpStates = {
  0x01: TcpState.established,
  0x02: TcpState.synSent,
  0x03: TcpState.synReceived,
  0x04: TcpState.finWait1,
  0x05: TcpState.finWait2,
  0x06: TcpState.timeWait,
  0x07: TcpState.closed,
  0x08: TcpState.closeWait,
  0x09: TcpState.lastAck,
  0x0A: TcpState.listen,
  0x0B: TcpState.closing,
  0x0C: TcpState.synReceived,
};

/// Linux's `/proc/net/tcp`, `tcp6`, `udp` or `udp6` (AP3) as its sockets by
/// inode. Addresses are hex in the kernel's byte order, ports big-endian; an
/// all-zero remote end is none, and an unbound socket or one no process owns
/// (inode 0) is left out.
Map<String, NetSocket> parseProcNet(
  String text,
  NetProtocol protocol, {
  required bool ipv6,
}) {
  final found = <String, NetSocket>{};
  for (final line in text.split('\n').skip(1)) {
    final fields = line.trim().split(RegExp(r'\s+'));
    if (fields.length < 10) continue;
    final local = _procEndpoint(fields[1], ipv6: ipv6);
    final remote = _procEndpoint(fields[2], ipv6: ipv6);
    final inode = fields[9];
    if (local == null || local.$2 == 0 || inode == '0') continue;
    final connected = remote != null && remote.$2 != 0;
    found[inode] = (
      id: inode,
      protocol: protocol,
      ipv6: ipv6,
      address: local.$1,
      port: local.$2,
      remoteAddress: connected ? remote.$1 : null,
      remotePort: connected ? remote.$2 : null,
      state: protocol == NetProtocol.udp
          ? null
          : _procTcpStates[int.tryParse(fields[3], radix: 16)] ??
                TcpState.other,
    );
  }
  return found;
}

/// `0100007F:1F90` as `127.0.0.1` and 8080; any address is `*`.
(String, int)? _procEndpoint(String text, {required bool ipv6}) {
  final parts = text.split(':');
  if (parts.length != 2) return null;
  final hex = parts[0], port = parts[1];
  if (hex.length != (ipv6 ? 32 : 8)) return null;
  final bytes = Uint8List(hex.length ~/ 2);
  // Each 32-bit word is in the host's byte order: little-endian.
  for (var word = 0; word < bytes.length ~/ 4; word++) {
    for (var i = 0; i < 4; i++) {
      final at = (word * 4 + 3 - i) * 2;
      bytes[word * 4 + i] = int.parse(hex.substring(at, at + 2), radix: 16);
    }
  }
  final number = int.tryParse(port, radix: 16);
  if (number == null) return null;
  final any = bytes.every((byte) => byte == 0);
  return (any ? '*' : InternetAddress.fromRawAddress(bytes).address, number);
}

/// The TCP and UDP sockets of [pids] from a Linux `/proc` at [proc] (AP3):
/// each process's `fd` links name socket inodes, which `net/tcp` and its kin
/// describe. Links are read, never followed; a process that ended or is
/// another user's has none.
Map<int, List<NetSocket>> procSockets(
  Iterable<int> pids, {
  String proc = '/proc',
}) {
  final inodes = <int, List<String>>{};
  for (final pid in pids) {
    try {
      for (final fd in Directory('$proc/$pid/fd').listSync()) {
        try {
          if (socketInode(Link(fd.path).targetSync()) case final inode?) {
            (inodes[pid] ??= []).add(inode);
          }
        } on FileSystemException {
          // Closed meanwhile.
        }
      }
    } on FileSystemException {
      // Ended, or another user's.
    }
  }
  if (inodes.isEmpty) return const {};
  String read(String name) {
    try {
      return File('$proc/net/$name').readAsStringSync();
    } on FileSystemException {
      return '';
    }
  }

  final byInode = {
    for (final (name, protocol, ipv6) in const [
      ('tcp', NetProtocol.tcp, false),
      ('tcp6', NetProtocol.tcp, true),
      ('udp', NetProtocol.udp, false),
      ('udp6', NetProtocol.udp, true),
    ])
      ...parseProcNet(read(name), protocol, ipv6: ipv6),
  };
  return {
    for (final MapEntry(key: pid, value: held) in inodes.entries)
      pid: [for (final inode in held) ?byInode[inode]],
  };
}

/// This computer's addresses on the network (AP6), the room's first (LN10).
Future<List<LanAddress>> lanAddresses(String home) async {
  final room = await lanRoomOf(home);
  return lanAddressesOf([
    for (final device in await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    ))
      for (final address in device.addresses)
        (name: device.name, address: address),
  ], roomIface: room?.iface);
}

/// Of [found], the IPv4 addresses that are neither loopback nor link-local
/// (AP6), which another machine on the network can reach, in the order found
/// but for the address on [roomIface], which comes first (LN10).
List<LanAddress> lanAddressesOf(
  Iterable<({String name, InternetAddress address})> found, {
  String? roomIface,
}) {
  final all = [
    for (final (:name, :address) in found)
      if (address.type == InternetAddressType.IPv4 &&
          !address.isLoopback &&
          !address.isLinkLocal)
        (name: name, address: address.address, room: name == roomIface),
  ];
  return [...all.where((lan) => lan.room), ...all.where((lan) => !lan.room)];
}

/// The variable a launch gets for LAN play (LN7), and the launch log's line
/// about it. Only for a bottle with [lanPlay] on whose Wine carries patch
/// 0031 ([patched]: Bodega's own engine on the Mac): with [room] open, its
/// interface; without, only the line. Neither otherwise: the helper's capture
/// covers the rest.
({Map<String, String> env, String? note}) lanEnv({
  required bool lanPlay,
  required bool patched,
  required ({String iface, String address})? room,
}) {
  if (!lanPlay || !patched) return (env: const {}, note: null);
  return room == null
      ? (env: const {}, note: 'LAN play: no room')
      : (
          env: {'BODEGA_LAN_IFACES': room.iface},
          note: 'LAN play: ${room.iface}',
        );
}
