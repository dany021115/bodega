part of 'engine.dart';

// LAN play (LN1–LN11): rooms through `bodega-lan`, a set-user-ID helper
// installed once with the system's password prompt.

/// The relay rooms are opened with (LN6), unless `<home>/lan/relay` names
/// another: Bodega's own, from 1.22.1 (`lan/relay/README.md`). 1.22.0 used
/// n0's public relay; a member takes the relay from the room's code, so the
/// two versions still meet.
const lanRelay = 'https://bodega-relay.duckdns.org./';

/// The relay a room opened from [home] uses (LN6).
String lanRelayOf(String home) {
  try {
    final named = File('$home/lan/relay').readAsStringSync().trim();
    if (named.isNotEmpty) return named;
  } on FileSystemException {
    // None named.
  }
  return lanRelay;
}

/// Where the installed helper lives (LN1). On Windows the app starts the
/// shipped one, as the user; what is installed is the service (WR2).
String get lanInstalledPath => Platform.isWindows
    ? lanShippedPath
    : hostPlatform is MacPlatform
    ? '/Library/PrivilegedHelperTools/bodega-lan'
    : '/usr/local/libexec/bodega/bodega-lan';

/// The helper Bodega ships, beside the running executable (the app's or
/// `bodega-cli`), or `BODEGA_LAN_HELPER` for a development build.
String get lanShippedPath =>
    Platform.environment['BODEGA_LAN_HELPER'] ??
    lanShippedBeside(
      File(Platform.resolvedExecutable).parent.path,
      windows: Platform.isWindows,
    );

/// The helper's file in the folder [dir] (WR2: `bodega-lan.exe` on Windows).
String lanShippedBeside(String dir, {required bool windows}) =>
    windows ? '$dir\\bodega-lan.exe' : '$dir/bodega-lan';

/// The rooms' service on Windows (WR2, WR3), which its installer sets up.
const lanService = 'BodegaLan';

/// A helper's `--version`, or null when it can't run.
Future<String?> _lanVersionOf(String path) async {
  try {
    final run = await Process.run(path, ['--version']);
    final version = '${run.stdout}'.trim();
    return run.exitCode == 0 && version.isNotEmpty ? version : null;
  } on ProcessException {
    return null;
  }
}

/// Whether the helper is installed (LN1): [target] exists, has the
/// set-user-ID bit, belongs to [owner] (root), and its `--version` equals
/// [shipped]'s. False after an update that changed it. On Windows, whether
/// the service exists (WR2).
Future<bool> lanInstalled({
  String? target,
  String? shipped,
  int owner = 0,
  bool? windows,
}) async {
  if (windows ?? Platform.isWindows) {
    try {
      return (await Process.run('sc.exe', ['query', lanService])).exitCode == 0;
    } on ProcessException {
      return false;
    }
  }
  target ??= lanInstalledPath;
  final file = File(target);
  if (!file.existsSync() || file.statSync().mode & 0x800 == 0) return false;
  final mac = hostPlatform is MacPlatform;
  final stat = await Process.run('stat', [mac ? '-f' : '-c', '%u', target]);
  if (int.tryParse('${stat.stdout}'.trim()) != owner) return false;
  final versions = await Future.wait([
    _lanVersionOf(target),
    _lanVersionOf(shipped ?? lanShippedPath),
  ]);
  return versions.first != null && versions.first == versions.last;
}

/// [text] in single quotes for a POSIX shell.
String _shellQuote(String text) => "'${text.replaceAll("'", r"'\''")}'";

/// `do shell script` of [line] as an administrator: the Mac's own password
/// prompt.
List<String> _asAdmin(String line) {
  final script = line.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
  return [
    'osascript',
    '-e',
    'do shell script "$script" with administrator privileges',
  ];
}

/// Whether `pkexec` is on the PATH, for Linux's password prompt.
bool get _hasPkexec => (Platform.environment['PATH'] ?? '')
    .split(':')
    .any((dir) => dir.isNotEmpty && File('$dir/pkexec').existsSync());

/// The command that copies [staged] to [target] as root with mode 4755,
/// after the system's password prompt (LN1); null on Linux without `pkexec`,
/// where the user runs [lanSudoLine] instead.
List<String>? lanInstallCommand({
  required String staged,
  String? target,
  bool? mac,
  bool? pkexec,
}) {
  target ??= lanInstalledPath;
  if (mac ?? hostPlatform is MacPlatform) {
    final dir = target.substring(0, target.lastIndexOf('/'));
    return _asAdmin(
      '/bin/mkdir -p ${_shellQuote(dir)} && '
      '/usr/bin/install -o root -g wheel -m 4755 '
      '${_shellQuote(staged)} ${_shellQuote(target)}',
    );
  }
  if (!(pkexec ?? _hasPkexec)) return null;
  return [
    'pkexec',
    '/usr/bin/install',
    '-D',
    '-o',
    'root',
    '-g',
    'root',
    '-m',
    '4755',
    staged,
    target,
  ];
}

/// What a Linux user without `pkexec` runs to install the helper (LN1).
String lanSudoLine({required String staged, String? target}) =>
    'sudo install -D -o root -g root -m 4755 ${_shellQuote(staged)} '
    '${_shellQuote(target ?? lanInstalledPath)}';

/// The command that removes the installed helper after the same prompt;
/// null on Linux without `pkexec`.
List<String>? lanUninstallCommand({String? target, bool? mac, bool? pkexec}) {
  target ??= lanInstalledPath;
  if (mac ?? hostPlatform is MacPlatform) {
    return _asAdmin('/bin/rm -f ${_shellQuote(target)}');
  }
  if (!(pkexec ?? _hasPkexec)) return null;
  return ['pkexec', '/bin/rm', '-f', target];
}

/// The shipped helper, copied under [home] first: root may not read an
/// AppImage's mount, and the prompt then names a plain path (LN1).
String lanStage(String home) {
  final staged = '$home/lan/bodega-lan';
  Directory('$home/lan').createSync(recursive: true);
  File(lanShippedPath).copySync(staged);
  return staged;
}

/// On Linux without `pkexec`, the line the user runs to install the helper,
/// which Bodega shows (LN1); null where the system's prompt does it, and on
/// Windows, where Bodega's installer does it (WR2).
String? lanManualInstall(String home) =>
    Platform.isWindows ||
        hostPlatform is MacPlatform ||
        _hasPkexec ||
        !File(lanShippedPath).existsSync()
    ? null
    : lanSudoLine(staged: lanStage(home));

/// Installs the helper (LN1): false when the prompt was cancelled or the copy
/// failed. Throws when it can't ask: this build has no helper, or Linux has
/// no `pkexec` (see [lanManualInstall]).
Future<bool> lanInstall(String home) async {
  if (Platform.isWindows) throw StateError(_lanReinstall);
  if (!File(lanShippedPath).existsSync()) {
    throw StateError('This build has no bodega-lan: $lanShippedPath');
  }
  final staged = lanStage(home);
  final command = lanInstallCommand(staged: staged);
  if (command == null) {
    throw StateError(
      'Run this, then try again:\n${lanSudoLine(staged: staged)}',
    );
  }
  final run = await Process.run(command.first, command.skip(1).toList());
  return run.exitCode == 0;
}

/// Removes the installed helper (LN1): false when the prompt was cancelled.
Future<bool> lanUninstall() async {
  if (Platform.isWindows) throw StateError(_lanReinstall);
  final command = lanUninstallCommand();
  if (command == null) {
    throw StateError('Run this: sudo rm -f ${_shellQuote(lanInstalledPath)}');
  }
  final run = await Process.run(command.first, command.skip(1).toList());
  return run.exitCode == 0;
}

/// On Windows Bodega's installer sets up the rooms' service, and its
/// uninstaller removes it (WR2).
const _lanReinstall =
    "Install Bodega again: its installer sets up the rooms' service.";

/// A player in a room: room address, and how it reaches the creator
/// (`host`, `direct`, `relay` or `unknown`).
typedef LanPlayer = ({String name, String address, String path});

/// What the helper has said of the room so far (LN4, LN9). [code] is the
/// creator's only; [closed] means the creator ended the room; [ended] that
/// the helper is gone, after [error] if one came.
typedef LanState = ({
  String? iface,
  String? code,
  String? address,
  List<LanPlayer> players,
  int dropped,
  String? error,
  bool closed,
  bool ended,
});

const LanState _lanStart = (
  iface: null,
  code: null,
  address: null,
  players: [],
  dropped: 0,
  error: null,
  closed: false,
  ended: false,
);

/// [state] after one line of the helper; unchanged for a line it doesn't
/// know.
LanState lanStateAfter(LanState state, String line) {
  final Object? json;
  try {
    json = jsonDecode(line);
  } on FormatException {
    return state;
  }
  if (json is! Map<String, dynamic>) return state;
  final s = state;
  LanState copy({
    String? iface,
    String? code,
    String? address,
    List<LanPlayer>? players,
    int? dropped,
    String? error,
    bool? closed,
  }) => (
    iface: iface ?? s.iface,
    code: code ?? s.code,
    address: address ?? s.address,
    players: players ?? s.players,
    dropped: dropped ?? s.dropped,
    error: error ?? s.error,
    closed: closed ?? s.closed,
    ended: s.ended,
  );
  return switch (json['event']) {
    'iface' => copy(iface: json['name'] as String?),
    'opened' => copy(
      code: json['code'] as String?,
      address: json['address'] as String?,
    ),
    'joined' => copy(address: json['address'] as String?),
    'players' => copy(
      players: [
        for (final p in (json['players'] as List? ?? const []).cast<Map>())
          (
            name: '${p['name']}',
            address: '${p['address']}',
            path: '${p['path']}',
          ),
      ],
    ),
    'status' => copy(dropped: (json['dropped'] as num?)?.toInt()),
    'closed' => copy(closed: true),
    'error' => copy(error: '${json['error']}'),
    _ => state,
  };
}

/// The room this computer is in, as `<home>/lan/room.json` records it, while
/// its interface still has that address (LN7, LN10); null otherwise, as after
/// a crash.
Future<({String iface, String address})?> lanRoomOf(String home) async {
  final Map<String, dynamic> json;
  try {
    json = jsonDecode(
      File('$home/lan/room.json').readAsStringSync(),
    ) as Map<String, dynamic>;
  } on Object {
    return null;
  }
  final (iface, address) = (json['iface'], json['address']);
  if (iface is! String || address is! String) return null;
  final up = await NetworkInterface.list(type: InternetAddressType.IPv4);
  final live = up.any(
    (device) =>
        device.name == iface &&
        device.addresses.any((a) => a.address == address),
  );
  return live ? (iface: iface, address: address) : null;
}

/// The UDP ports the helper's capture keeps (LN7): those the processes of
/// [bottles] hold, for the bottles with the switch on whose Wine has no
/// patch 0031: Native ones on the Mac, all on Linux.
Set<int> lanPortsOf(
  Iterable<({bool lanPlay, bool mach9, List<ProcessPorts> processes})>
  bottles, {
  required bool mac,
}) => {
  for (final bottle in bottles)
    if (bottle.lanPlay && (bottle.mach9 || !mac))
      for (final process in bottle.processes)
        for (final socket in process.sockets)
          if (socket.protocol == NetProtocol.udp) socket.port,
};

/// [lanPortsOf] for the bottles under [home] now.
Set<int> lanPorts(String home, {bool? windows}) {
  // Windows has no bottles: none (WR5).
  if (windows ?? Platform.isWindows) return const {};
  final mac = hostPlatform is MacPlatform;
  final bottles =
      <({bool lanPlay, bool mach9, List<ProcessPorts> processes})>[];
  final Iterable<Directory> dirs;
  try {
    dirs = Directory('$home/bottles').listSync().whereType<Directory>();
  } on FileSystemException {
    return const {};
  }
  for (final dir in dirs) {
    final name = dir.path.split('/').last;
    if (name.startsWith('.')) continue;
    final lanPlay = _settings(dir.path).lanPlay;
    final mach9 = _bottleRuntimeIn(dir.path) == RuntimeKind.mach9;
    if (!lanPlay || (mac && !mach9)) continue;
    bottles.add((
      lanPlay: lanPlay,
      mach9: mach9,
      processes: bottlePorts(home, name),
    ));
  }
  return lanPortsOf(bottles, mac: mac);
}

/// [lanPorts] on another isolate, off the UI's (AP12). Top-level on purpose:
/// a closure made in a method also holds `this`, and [Isolate.run] fails on
/// whatever that reaches that can't be sent, like a room's [Process].
Future<Set<int>> lanPortsInBackground(String home) =>
    Isolate.run(() => lanPorts(home));

/// A room this computer opened or joined, through the installed helper
/// (LN4). It lasts until [leave], the creator's close, or the helper's end;
/// meanwhile `<home>/lan/room.json` records it for launches (LN7).
class LanRoom {
  LanRoom._(this._home, this._process, FutureOr<Set<int>> Function() ports) {
    _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(_line);
    _process.stderr.drain<void>();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (_reading) return;
      _reading = true;
      try {
        final udp = (await ports()).toList()..sort();
        _send({'cmd': 'ports', 'udp': udp});
      } on Object {
        // Next time.
      } finally {
        _reading = false;
      }
    });
    _process.exitCode.then((_) => _end());
  }

  /// Opens a room named for [name] (LN4).
  static Future<LanRoom> open(
    String home, {
    required String name,
    String? relay,
    String? helper,
    FutureOr<Set<int>> Function()? ports,
  }) => _start(home, helper, ports, {
    'cmd': 'open',
    'name': name,
    'relay': relay ?? lanRelayOf(home),
  });

  /// Joins the room of [code] (LN4).
  static Future<LanRoom> join(
    String home, {
    required String code,
    required String name,
    String? helper,
    FutureOr<Set<int>> Function()? ports,
  }) => _start(home, helper, ports, {
    'cmd': 'join',
    'name': name,
    'code': code.trim(),
  });

  static Future<LanRoom> _start(
    String home,
    String? helper,
    FutureOr<Set<int>> Function()? ports,
    Map<String, Object> first,
  ) async {
    final process = await Process.start(helper ?? lanInstalledPath, const []);
    final room = LanRoom._(home, process, ports ?? () => lanPorts(home));
    room._send(first);
    return room;
  }

  final String _home;
  final Process _process;
  late final Timer _timer;
  var _reading = false;
  final _states = StreamController<LanState>.broadcast();
  LanState _state = _lanStart;

  /// The room as the helper last said, and each change after it.
  LanState get state => _state;
  Stream<LanState> get states => _states.stream;

  /// The room's file, `<home>/lan/room.json`.
  File get _file => File('$_home/lan/room.json');

  void _line(String line) {
    final before = _state;
    _state = lanStateAfter(_state, line);
    if (before == _state) return;
    final (iface, address) = (_state.iface, _state.address);
    if (iface != null && address != null && before.address == null) {
      _file.parent.createSync(recursive: true);
      _file.writeAsStringSync(jsonEncode({'iface': iface, 'address': address}));
    }
    _states.add(_state);
  }

  void _send(Map<String, Object> command) {
    if (_state.ended) return;
    try {
      _process.stdin.writeln(jsonEncode(command));
    } on Object {
      // The helper is gone; [_end] follows.
    }
  }

  void _end() {
    if (_state.ended) return;
    _timer.cancel();
    final s = _state;
    _state = (
      iface: s.iface,
      code: s.code,
      address: s.address,
      players: s.players,
      dropped: s.dropped,
      error: s.error,
      closed: s.closed,
      ended: true,
    );
    try {
      _file.deleteSync();
    } on FileSystemException {
      // Not written, or gone.
    }
    _states
      ..add(_state)
      ..close();
  }

  /// Leaves the room, which ends it for all when this computer opened it.
  /// Closing standard input is the helper's sign; it then removes the
  /// interface.
  Future<void> leave() async {
    _send({'cmd': 'leave'});
    await _process.stdin.close().catchError((_) {});
    await _process.exitCode.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        _process.kill();
        return _process.exitCode;
      },
    );
    _end();
  }
}

/// The arguments of `lan open` and `lan join` (LN11): `[--name N]`, plus
/// `[--relay URL]` for open and the code for join; null for a bad usage.
({String? code, String? name, String? relay})? parseLanRoom(
  List<String> args, {
  required bool join,
}) {
  String? code, name, relay;
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--name' && i + 1 < args.length && name == null) {
      name = args[++i];
    } else if (arg == '--relay' &&
        !join &&
        i + 1 < args.length &&
        relay == null) {
      relay = args[++i];
    } else if (join && !arg.startsWith('--') && code == null) {
      code = arg;
    } else {
      return null;
    }
  }
  if (join && code == null) return null;
  return (code: code, name: name, relay: relay);
}

/// `bodega lan <args>` (LN11), like [switchVerb]: null for a bad usage.
Future<int> Function(String home)? lanVerb(List<String> args, StringSink out) {
  Future<int> room(
    String home,
    ({String? code, String? name, String? relay}) a,
  ) async {
    if (!await lanInstalled()) {
      throw StateError('Install the helper first: bodega lan install');
    }
    final name = a.name ?? Platform.environment['USER'] ?? 'Player';
    final room = a.code == null
        ? await LanRoom.open(home, name: name, relay: a.relay)
        : await LanRoom.join(home, code: a.code!, name: name);
    final stop = ProcessSignal.sigint.watch().listen((_) => room.leave());
    var shown = room.state;
    await for (final state in room.states) {
      if (state.code != null && shown.code == null)
        out.writeln('code: ${state.code}');
      if (state.address != null && shown.address == null) {
        out.writeln('address: ${state.address} on ${state.iface}');
      }
      if (!identical(state.players, shown.players)) {
        out.writeln('players:');
        for (final p in state.players) {
          out.writeln('  ${p.address}  ${p.name}  (${p.path})');
        }
      }
      if (state.dropped != shown.dropped)
        out.writeln('dropped: ${state.dropped}');
      if (state.closed && !shown.closed) out.writeln('The room was closed.');
      if (state.error != null && shown.error == null)
        out.writeln('error: ${state.error}');
      shown = state;
    }
    await stop.cancel();
    return shown.error == null ? 0 : 1;
  }

  return switch (args) {
    ['install'] => (home) async {
      final done = await lanInstall(home);
      out.writeln(done ? 'Installed: $lanInstalledPath' : 'Not installed.');
      return done ? 0 : 1;
    },
    ['uninstall'] => (_) async {
      final done = await lanUninstall();
      out.writeln(done ? 'Removed: $lanInstalledPath' : 'Not removed.');
      return done ? 0 : 1;
    },
    ['open', ...final rest] when parseLanRoom(rest, join: false) != null => (
      home,
    ) => room(home, parseLanRoom(rest, join: false)!),
    ['join', ...final rest] when parseLanRoom(rest, join: true) != null => (
      home,
    ) => room(home, parseLanRoom(rest, join: true)!),
    _ => null,
  };
}
