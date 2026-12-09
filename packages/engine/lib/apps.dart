part of 'engine.dart';

/// One application of a bottle. Registered ones are kept in `apps.json`;
/// detected ones are worked out each time, from what the bottle holds, so that
/// uninstalling something leaves nothing to clean up (design §2).
typedef InstalledApp = ({
  String bottle,
  String key,
  String id,
  String title,
  String exe,
  List<String> args,
  bool inLibrary,
  bool hud,
});

/// [runtime] is the kind the bottle really runs on (MB2).
typedef BottleInfo = ({
  String name,
  bool ready,
  List<InstalledApp> apps,
  RuntimeKind runtime,
});

/// A `.lnk` file's target as Windows sees it, and what it passes.
typedef Lnk = ({String target, String args, String? workingDir});

const _steamExe = 'Program Files (x86)/Steam/steam.exe';
const _steamRedistributables = '228980';
const _maxResources = 64 << 20;

/// What identifies an application in its bottle: `C:\Prog\A.EXE` and
/// `prog/a.exe` are the same one.
String appKey(String exe) {
  final path = exe.replaceAll(r'\', '/');
  final relative = RegExp('^[A-Za-z]:/').hasMatch(path)
      ? path.substring(3)
      : path;
  return relative.toLowerCase();
}

typedef _Store = ({
  List<Map<String, dynamic>> apps,
  List<String> hidden,
  List<String> offLibrary,
  Map<String, AppEdit> edits,
});

/// `apps.json`, or the `app.json` of a bottle from before it existed.
_Store _readStore(String dir) {
  final current = File('$dir/apps.json');
  final file = current.existsSync() ? current : File('$dir/app.json');
  if (!file.existsSync()) {
    return (apps: [], hidden: [], offLibrary: [], edits: {});
  }
  try {
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final _Store store = file.path == current.path
        ? (
            apps: List<Map<String, dynamic>>.from(json['apps'] as List),
            hidden: List<String>.from((json['hidden'] ?? const []) as List),
            // Missing in files from before it existed: every app is in.
            offLibrary: List<String>.from(
              (json['offLibrary'] ?? const []) as List,
            ),
            edits: {
              for (final MapEntry(:key, :value)
                  in ((json['edits'] ?? const <String, dynamic>{}) as Map)
                      .entries)
                key as String: _editOf(value as Map<String, dynamic>),
            },
          )
        : (apps: [json], hidden: [], offLibrary: [], edits: {});
    store.apps.forEach((app) => _appOf('', app, store.offLibrary));
    return store;
  } on Object catch (e) {
    throw CorruptData(file.path, '$e');
  }
}

/// `app.json` goes only once `apps.json` is safely written (M1).
void _writeStore(String dir, _Store store) {
  _writeJson('$dir/apps.json', {
    'apps': store.apps,
    'hidden': store.hidden,
    'offLibrary': store.offLibrary,
    if (store.edits.isNotEmpty)
      'edits': {
        for (final MapEntry(:key, :value) in store.edits.entries)
          key: _editJson(value),
      },
  });
  final legacy = File('$dir/app.json');
  if (legacy.existsSync()) legacy.deleteSync();
}

InstalledApp _appOf(
  String bottle,
  Map<String, dynamic> json,
  List<String> offLibrary,
) {
  final exe = json['exe'] as String;
  final key = appKey(exe);
  return (
    bottle: bottle,
    key: key,
    id: json['id'] as String,
    title: json['title'] as String,
    exe: exe,
    args: List<String>.from(json['args'] as List),
    inLibrary: !offLibrary.contains(key),
    hud: false, // set by _withHud
  );
}

/// [app] with the HUD its program has in the bottle's settings.
InstalledApp _withHud(InstalledApp app, BottleSettings settings) => (
  bottle: app.bottle,
  key: app.key,
  id: app.id,
  title: app.title,
  exe: app.exe,
  args: app.args,
  inLibrary: app.inLibrary,
  hud: settings.programs[_exeKey(app.exe)]?.hud ?? false,
);

void _registerApp(
  String dir,
  String id,
  String title,
  String exe,
  List<String> args,
) {
  final store = _readStore(dir);
  final key = appKey(exe);
  // Installing again over it replaces it.
  store.apps.removeWhere((app) => _appOf('', app, store.offLibrary).key == key);
  store.apps.add({
    'id': id,
    'title': title,
    'exe': exe,
    'args': args,
    'installedAt': DateTime.now().toUtc().toIso8601String(),
  });
  store.hidden.remove(key);
  _writeStore(dir, store);
}

/// Registers the user's own program in the bottle (E8, M6). [exe] is relative
/// to `drive_c`, or an absolute Unix path for a program kept outside the bottle.
/// [env] goes to the program's settings, for every launch of that exe (M11).
void addApp(
  String home,
  String bottle,
  String title,
  String exe, {
  List<String> args = const [],
  Map<String, String> env = const {},
}) {
  final dir = _existing(home, bottle);
  final path = exe.startsWith('/') ? exe : findCI('$dir/prefix/drive_c', exe);
  if (!File(path).existsSync()) throw MissingFile(path);
  final key = appKey(exe);
  final store = _readStore(dir);
  if (store.apps.any(
    (app) => _appOf(bottle, app, store.offLibrary).key == key,
  )) {
    throw AppAlreadyAdded(bottle);
  }
  _registerApp(dir, 'custom', title, exe, args);
  if (env.isNotEmpty) {
    final settings = _settings(dir);
    final program = _exeKey(exe);
    _saveSettings(
      dir,
      _with(
        settings,
        programs: {
          ...settings.programs,
          program: (
            backend: settings.programs[program]?.backend,
            env: {...?settings.programs[program]?.env, ...env},
            hud: settings.programs[program]?.hud ?? false,
          ),
        },
      ),
    );
  }
}

/// Turns the HUD on or off for every launch of the application's program (S4).
/// A Steam game's program is steam.exe, so its games share the setting, as
/// they share the backend.
void setAppHud(String home, String bottle, String key, bool value) {
  final dir = _existing(home, bottle);
  final app = _appsIn(bottle, dir).where((app) => app.key == key).firstOrNull;
  if (app == null) throw AppNotFound(bottle, key);
  final settings = _settings(dir);
  final program = _exeKey(app.exe);
  final current = settings.programs[program];
  _saveSettings(
    dir,
    _with(
      settings,
      programs: {
        ...settings.programs,
        program: (
          backend: current?.backend,
          env: current?.env ?? const <String, String>{},
          hud: value,
        ),
      },
    ),
  );
}

/// The apps Bodega found in [bottle], by its shortcuts and Steam, that the
/// user hid (ES6), in the order its list would show them.
List<InstalledApp> hiddenApps(String home, String bottle) {
  final dir = _existing(home, bottle);
  final store = _readStore(dir);
  final settings = _settings(dir);
  final hidden = store.hidden.toSet();
  final drive = '$dir/prefix/drive_c';
  final seen = <String>{};
  return [
    for (final app in [
      ..._shortcutApps(bottle, drive, store.offLibrary),
      ..._steamGames(bottle, drive, store.offLibrary),
    ])
      if (hidden.contains(app.key) && seen.add(app.key))
        _withHud(app, settings),
  ];
}

/// Brings back [key], an app Bodega found that the user hid (ES6).
void showApp(String home, String bottle, String key) {
  final dir = _existing(home, bottle);
  final store = _readStore(dir);
  if (!store.hidden.remove(key)) throw AppNotFound(bottle, key);
  _writeStore(dir, store);
}

/// Takes the application out of the list. A registered one is forgotten, and
/// also hidden, because its shortcuts would bring it back.
void hideApp(String home, String bottle, String key) {
  final dir = _existing(home, bottle);
  final store = _readStore(dir);
  store.apps.removeWhere(
    (app) => _appOf(bottle, app, store.offLibrary).key == key,
  );
  store.offLibrary.remove(key);
  if (!store.hidden.contains(key)) store.hidden.add(key);
  final edit = store.edits.remove(key);
  _writeStore(dir, store);
  _deleteIcon(dir, edit?.icon);
}

/// ER6, D5: moves the app [key] of the Mach9 bottle [bottle] to the Rosetta
/// engine, for a game FEX cannot run. Its exe must be a host path outside
/// Bodega's bottles, since an installed one lives in that prefix: else
/// [BadChoice]. The target is a Rosetta bottle that already has the app, or a
/// new one named after the title; its backend stays `auto`, which picks
/// D3DMetal for a 64-bit DX12 game where it is installed. The Native entry is
/// hidden, so the library shows the one that runs. Returns the target.
Future<({String bottle, String key})> openWithRosetta(
  String home,
  String bottle,
  String key, {
  void Function(BottleStep step)? onStep,
}) async {
  final app =
      bottleApps(home, bottle).where((app) => app.key == key).firstOrNull ??
      (throw AppNotFound(bottle, key));
  if (!app.exe.startsWith('/') || app.exe.startsWith('$home/')) {
    throw BadChoice(ChoiceKind.app, key);
  }
  final bottles = listBottles(home);
  final target =
      bottles
          .where((b) => b.runtime == RuntimeKind.bodega && b.ready)
          .where((b) => b.apps.any((other) => other.key == key))
          .map((b) => b.name)
          .firstOrNull ??
      await () async {
        final names = {for (final b in bottles) b.name};
        final edit = appEdit(home, bottle, key);
        final base = rosettaBottleName(edit.title ?? app.title);
        var name = base;
        for (var n = 2; names.contains(name); n++) {
          name = '$base-$n';
        }
        await createBottle(home, name, onStep: onStep);
        addApp(home, name, app.title, app.exe, args: app.args);
        editApp(
          home,
          name,
          key,
          title: edit.title,
          args: edit.args,
          env: edit.env,
        );
        if (_iconFile('$home/bottles/$bottle', edit.icon) case final icon?
            when icon.existsSync()) {
          setAppIcon(home, name, key, icon.path);
        }
        return name;
      }();
  hideApp(home, bottle, key);
  return (bottle: target, key: key);
}

/// A bottle name (R8) from an app's [title]: letters, digits, `_` and `-`,
/// at most 60 characters, starting with a letter or digit.
String rosettaBottleName(String title) {
  final clean = title
      .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '-')
      .replaceAll(RegExp(r'^[-_]+|[-_]+$'), '');
  final name = clean.isEmpty ? 'Game' : clean;
  return name.length > 60 ? name.substring(0, 60) : name;
}

/// Puts the application in the library, or takes it out. It stays installed
/// and launchable either way.
void setInLibrary(String home, String bottle, String key, bool value) {
  final dir = _existing(home, bottle);
  if (!_appsIn(bottle, dir).any((app) => app.key == key)) {
    throw AppNotFound(bottle, key);
  }
  final store = _readStore(dir);
  store.offLibrary.remove(key);
  if (!value) store.offLibrary.add(key);
  _writeStore(dir, store);
}

/// Registered applications first, then the detected ones by title (M4, M5).
List<InstalledApp> bottleApps(String home, String bottle) =>
    _appsIn(bottle, _existing(home, bottle));

/// The keys of [bottle]'s apps whose exe is an ARM64 or ARM64EC Windows
/// program (AA1), which only the Native engine runs. Read from the files, once
/// per bottle, for a list that shows it before a launch fails; a path that
/// cannot be resolved, as one on an external disk that is not plugged in,
/// counts as not ARM64.
Set<String> arm64Apps(String home, String bottle) {
  final dir = _existing(home, bottle);
  final drive = '$dir/prefix/drive_c';
  final keys = <String>{};
  for (final app in _appsIn(bottle, dir)) {
    final String? scan;
    try {
      scan = _programPaths(drive, _appProgram(app)).scan;
    } on EngineFailure {
      continue;
    } on FileSystemException {
      // The whole library failed with it: every bottle said "0 apps".
      continue;
    }
    if (scan != null && isArm64Program(scan)) keys.add(app.key);
  }
  return keys;
}

List<InstalledApp> _appsIn(String bottle, String dir) {
  final store = _readStore(dir);
  final settings = _settings(dir);
  final registered = [
    for (final app in store.apps)
      _withHud(_appOf(bottle, app, store.offLibrary), settings),
  ];
  final seen = {...registered.map((app) => app.key), ...store.hidden};
  final drive = '$dir/prefix/drive_c';
  final detected =
      [
            ..._shortcutApps(bottle, drive, store.offLibrary),
            ..._steamGames(bottle, drive, store.offLibrary),
          ]
          .where((app) => seen.add(app.key))
          .map((app) => _withHud(app, settings))
          .toList();
  detected.sort(
    (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
  );
  return [...registered, ...detected];
}

bool _isRealDirectory(String path) =>
    FileSystemEntity.typeSync(path, followLinks: false) ==
    FileSystemEntityType.directory;

/// `users/<user>/Documents` and others point to the Mac's own folders, and
/// `dosdevices/z:` to `/`: nothing here may follow a link.
List<File> _shortcutFiles(String drive) {
  final users = findCI(drive, 'users');
  final roots = [
    if (_isRealDirectory(users))
      for (final user in Directory(
        users,
      ).listSync().whereType<Directory>()) ...[
        findCI(user.path, 'Desktop'),
        findCI(
          user.path,
          'AppData/Roaming/Microsoft/Windows/Start Menu/Programs',
        ),
      ],
    findCI(drive, 'ProgramData/Microsoft/Windows/Start Menu/Programs'),
  ];
  return [
    for (final root in roots)
      if (_isRealDirectory(root))
        for (final file in Directory(
          root,
        ).listSync(recursive: true, followLinks: false).whereType<File>())
          if (file.path.toLowerCase().endsWith('.lnk')) file,
  ];
}

Iterable<InstalledApp> _shortcutApps(
  String bottle,
  String drive,
  List<String> offLibrary,
) sync* {
  for (final file in _shortcutFiles(drive)) {
    final lnk = readLnk(file.path);
    if (lnk == null || !lnk.target.toLowerCase().startsWith(r'c:\')) continue;
    final exe = lnk.target.substring(3).replaceAll(r'\', '/');
    final name = exe.split('/').last.toLowerCase();
    if (!name.endsWith('.exe') || name.startsWith('unins')) continue;
    if (!File(findCI(drive, exe)).existsSync()) continue;
    // ponytail: the working folder is the exe's, not the shortcut's; a game
    // that needs another one won't start until `workingDir` reaches _launchIn.
    final key = appKey(exe);
    yield (
      bottle: bottle,
      key: key,
      inLibrary: !offLibrary.contains(key),
      id: 'detected',
      title: file.path
          .split('/')
          .last
          .replaceFirst(RegExp(r'\.lnk$', caseSensitive: false), ''),
      exe: exe,
      args: [
        for (final match in RegExp(r'"([^"]*)"|(\S+)').allMatches(lnk.args))
          match[1] ?? match[2]!,
      ],
      hud: false, // set by _withHud
    );
  }
}

/// The `steamapps` folders of the other libraries [apps], the prefix's own,
/// lists in `libraryfolders.vdf` (M17). A drive letter other than `C:` is
/// where `dosdevices/<letter>:` points, as Wine finds it: that link is read to
/// reach the folder Steam named, and nothing under it is followed.
Iterable<String> _steamLibraries(String drive, String apps) sync* {
  final list = File(findCI(apps, 'libraryfolders.vdf'));
  if (!list.existsSync()) return;
  final text = utf8.decode(list.readAsBytesSync(), allowMalformed: true);
  final paths = RegExp(r'"path"\s+"([^"]*)"', caseSensitive: false);
  for (final match in paths.allMatches(text)) {
    final path = RegExp(
      r'^([a-z]):\\(.*)$',
      caseSensitive: false,
    ).firstMatch(match[1]!.replaceAll(r'\\', r'\'));
    if (path == null) continue;
    final letter = path[1]!.toLowerCase();
    var root = drive;
    if (letter != 'c') {
      final devices = '${Directory(drive).parent.path}/dosdevices';
      final link = Link('$devices/$letter:');
      if (!FileSystemEntity.isLinkSync(link.path)) continue;
      final target = link.targetSync();
      root = target.startsWith('/') ? target : '$devices/$target';
    }
    final folder = path[2]!.replaceAll(r'\', '/');
    final library = findCI(
      // `z:` is `/`: no double slash.
      root == '/' ? '' : root,
      folder.isEmpty ? 'steamapps' : '$folder/steamapps',
    );
    if (_isRealDirectory(library)) yield library;
  }
}

/// Games installed by the Steam of this bottle (M5), in any of its libraries
/// (M17). They open through it, and so with its backend (design §4).
Iterable<InstalledApp> _steamGames(
  String bottle,
  String drive,
  List<String> offLibrary,
) sync* {
  final apps = findCI(drive, 'Program Files (x86)/Steam/steamapps');
  if (!File(findCI(drive, _steamExe)).existsSync() || !_isRealDirectory(apps)) {
    return;
  }
  final manifest = RegExp(r'/appmanifest_\d+\.acf$');
  final files = [
    ...Directory(apps).listSync().whereType<File>(),
    // A disk that cannot be read now only leaves its games out.
    for (final library in _steamLibraries(drive, apps)) ..._listOrNone(library),
  ];
  final seen = <String>{};
  for (final file in files) {
    if (!manifest.hasMatch(file.path)) continue;
    final text = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
    String? field(String name) => RegExp(
      '"$name"\\s+"([^"]*)"',
      caseSensitive: false,
    ).firstMatch(text)?.group(1);
    final id = field('appid'), title = field('name');
    final flags = int.tryParse(field('StateFlags') ?? '');
    if (id == null || title == null || flags == null) continue;
    if (flags & 4 == 0 || id == _steamRedistributables) continue;
    // The prefix's own library is one of those listed.
    if (!seen.add(id)) continue;
    final key = 'steam:$id';
    yield (
      bottle: bottle,
      key: key,
      inLibrary: !offLibrary.contains(key),
      id: 'steam-game',
      title: title,
      exe: _steamExe,
      args: ['-applaunch', id],
      hud: false, // set by _withHud
    );
  }
}

/// The files in [folder], links left out; none when it cannot be listed.
List<File> _listOrNone(String folder) {
  try {
    return Directory(folder)
        .listSync(followLinks: false)
        .whereType<File>()
        .toList();
  } on FileSystemException {
    return const [];
  }
}

/// Every bottle by name, with its applications (E2).
List<BottleInfo> listBottles(String home) {
  // A dot names a folder Bodega is still making, as a copy (M13).
  final bottles = Directory('$home/bottles').listSync().whereType<Directory>();
  return [
    for (final dir in bottles)
      if (!dir.path.split('/').last.startsWith('.')) _bottleInfo(dir.path),
  ]..sort((a, b) => a.name.compareTo(b.name));
}

BottleInfo _bottleInfo(String dir) {
  final name = dir.split('/').last;
  return (
    name: name,
    ready: _ready('$dir/prefix'),
    apps: _appsIn(name, dir),
    runtime: _bottleRuntimeIn(dir),
  );
}

/// The applications of every bottle (I8).
List<InstalledApp> installedApps(String home) => [
  for (final bottle in listBottles(home)) ...bottle.apps,
];

/// Launches an application of the bottle like [runInBottle] (I9): the one with
/// that [key], or else the first, which is the bottle's own if it has one (M6).
Future<String> openApp(
  String home,
  String bottle, {
  String? key,
  String? backend,
  bool hud = false,
  Map<String, String> env = const {},
  bool? avx,
}) async {
  final apps = bottleApps(home, bottle);
  if (apps.isEmpty) throw AppNotFound(bottle);
  await _prepareBottle(home, bottle);
  final app = key == null
      ? apps.first
      : apps.where((app) => app.key == key).firstOrNull ??
            (throw AppNotFound(bottle, key));
  final fix = _gameIn(_existing(home, bottle), app)?.fix;
  final optedIn = _settings(_existing(home, bottle)).optIn.contains(app.key);
  // HE2: an anti-cheat stays known with the game's configuration turned off.
  final antiCheat = gameFor(app)?.fix.antiCheat != null;
  // A Steam already open starts the game with its own environment, so the
  // fix's variables would not reach it: the log says so instead of hiding it.
  final missed =
      fix != null &&
      fix.needsLaunchEnv(optedIn: optedIn) &&
      await _steamRunning(home, bottle);
  if (fix != null) {
    await _applyFixRegistry(home, bottle, fix, optedIn: optedIn);
  }
  final edit = appEdit(home, bottle, app.key);
  return _launchIn(
    home,
    bottle,
    _appProgram(app),
    editedArgs(app, edit),
    backend: backend,
    hud: hud,
    env: {...edit.env, ...env},
    avx: avx,
    fix: fix,
    antiCheat: antiCheat,
    note: missed ? fixNotApplied : null,
    appKey: app.key,
  );
}

/// The pid of the run whose `.pid` file is [pidFile], or null when it has
/// exited, its pid is gone, or the pid now runs another command.
int? _runPid(String pidFile) {
  final file = File(pidFile);
  if (!file.existsSync()) return null;
  if (File(pidFile.replaceFirst(RegExp(r'\.pid$'), '.exit')).existsSync()) {
    return null;
  }
  final pid = int.tryParse(file.readAsLinesSync().firstOrNull ?? '');
  if (pid == null || !_alive(pid)) return null;
  final log = pidFile.replaceFirst(RegExp(r'\.pid$'), '.log');
  final command =
      Process.runSync('ps', ['-p', '$pid', '-o', 'command=']).stdout as String;
  return command.contains(log) ? pid : null;
}

/// Whether [pid] still runs. A zombie, which has ended and nobody has reaped,
/// does not, though `kill -0` says it does: with Dart 3.14 on macOS a detached
/// start stays our child, so a stopped run is one until Bodega quits.
bool _alive(int pid) {
  final state =
      Process.runSync('ps', ['-o', 'stat=', '-p', '$pid']).stdout as String;
  return state.trim().isNotEmpty && !state.trim().startsWith('Z');
}

/// Ends the run of [log] and its whole process group, never the bottle's
/// wineserver: SIGTERM, up to 5 s for the leader to die, then SIGKILL.
Future<void> stopApp(String log) async {
  final pid = _runPid(log.replaceFirst(RegExp(r'\.log$'), '.pid'));
  if (pid == null) {
    if (_runDied(log)) _markExit(log, 137);
    return;
  }
  // Detached starts do not make the shell its own group leader, so the group
  // is read from the live shell, before it can exit.
  final group = int.tryParse(
    (Process.runSync('ps', ['-o', 'pgid=', '-p', '$pid']).stdout as String)
        .trim(),
  );
  if (group == null) return;
  await Process.run('kill', ['-TERM', '--', '-$group']);
  for (var i = 0; i < 20 && _alive(pid); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  await Process.run('kill', ['-KILL', '--', '-$group']);
  _markExit(log, 143);
}

/// Writes the `.exit` of a run whose shell was killed before it could, as that
/// shell does: [exitOf] waits for it, and with it the app's Running mark. One
/// already written stays.
void _markExit(String log, int code) {
  final exit = File(log.replaceFirst(RegExp(r'\.log$'), '.exit'));
  if (exit.existsSync()) return;
  File(log).writeAsStringSync('# exit=$code\n', mode: FileMode.append);
  File('$log.killed')
    ..writeAsStringSync('$code\n')
    ..renameSync(exit.path);
}

/// Whether the run of [log] has a `.pid` whose process is gone, or now is
/// another program, and no `.exit`.
bool _runDied(String log) {
  final pidFile = log.replaceFirst(RegExp(r'\.log$'), '.pid');
  final lines = File(pidFile).existsSync()
      ? File(pidFile).readAsLinesSync()
      : const <String>[];
  // Being written still: the launch fills it just after the process starts.
  if (lines.isEmpty || int.tryParse(lines.first) == null) return false;
  if (File(log.replaceFirst(RegExp(r'\.log$'), '.exit')).existsSync()) {
    return false;
  }
  return _runPid(pidFile) == null;
}

/// The apps of [bottle] with a run still alive, by their key and log (M6).
List<({String key, String log})> runningApps(String home, String bottle) {
  final logs = Directory('${bottleDir(home, bottle)}/logs');
  if (!logs.existsSync()) return [];
  return [
    for (final file in logs.listSync().whereType<File>())
      if (file.path.endsWith('.pid') && _runPid(file.path) != null)
        if (file.readAsLinesSync() case [_, final key, ...])
          (key: key, log: file.path.replaceFirst(RegExp(r'\.pid$'), '.log')),
  ];
}

/// What a `.lnk` points to (MS-SHLLINK), or null for anything else: a shortcut
/// to a URL, a truncated file, or one that isn't a shortcut at all.
Lnk? readLnk(String path) {
  try {
    final bytes = File(path).readAsBytesSync();
    final data = ByteData.sublistView(bytes);
    if (data.getUint32(0, Endian.little) != 0x4C) return null;
    final flags = data.getUint32(20, Endian.little);
    var at = 76;
    if (flags & 0x01 != 0) at += 2 + data.getUint16(at, Endian.little);

    String? target;
    if (flags & 0x02 != 0) {
      final base = at + data.getUint32(at + 16, Endian.little);
      final end = bytes.indexOf(0, base);
      if (end < 0) return null;
      target = latin1.decode(bytes.sublist(base, end));
      at += data.getUint32(at, Endian.little);
    }
    if (target == null || target.isEmpty) return null;

    // Name, relative path, working folder, arguments and icon, in that order,
    // each one only if its flag says so.
    final unicode = flags & 0x80 != 0;
    String? workingDir, args;
    for (final flag in const [0x04, 0x08, 0x10, 0x20, 0x40]) {
      if (flags & flag == 0) continue;
      final length = data.getUint16(at, Endian.little);
      at += 2;
      final size = unicode ? length * 2 : length;
      final text = unicode
          ? String.fromCharCodes(
              Uint16List.sublistView(
                Uint8List.fromList(bytes.sublist(at, at + size)),
              ),
            )
          : latin1.decode(bytes.sublist(at, at + size));
      at += size;
      if (flag == 0x10) workingDir = text;
      if (flag == 0x20) args = text;
    }
    return (target: target, args: args ?? '', workingDir: workingDir);
  } on Object {
    return null;
  }
}

/// A picture of the application, or null: never an error, because a card can
/// always show the initial instead (M7). It reads little of the exe, but may
/// take long on a huge one, so a UI should call it off its main thread.
String? appIcon(String home, InstalledApp app) {
  try {
    final dir = bottleDir(home, app.bottle);
    final chosen = _iconFile(dir, appEdit(home, app.bottle, app.key).icon);
    if (chosen != null && chosen.existsSync()) return chosen.path;
    if (_isSteamGame(app.key)) {
      return _steamIcon(dir, app.key.substring('steam:'.length));
    }
    final exe = File(
      app.exe.startsWith('/')
          ? app.exe
          : findCI('$dir/prefix/drive_c', app.exe),
    );
    final icon = File('$dir/icons/${_keyHash(app.key)}.ico');
    // An empty file remembers that this exe has no icon.
    if (icon.existsSync() &&
        !icon.lastModifiedSync().isBefore(exe.lastModifiedSync())) {
      return icon.lengthSync() == 0 ? null : icon.path;
    }
    final bytes = _peIcon(exe.path);
    icon.parent.createSync(recursive: true);
    File('${icon.path}.tmp')
      ..writeAsBytesSync(bytes ?? const [])
      ..renameSync(icon.path);
    return bytes == null ? null : icon.path;
  } on Object {
    return null;
  }
}

String _keyHash(String key) => key.codeUnits
    .fold<int>(
      0xcbf29ce484222325,
      (hash, unit) => (hash ^ unit) * 0x100000001b3,
    )
    .toUnsigned(64)
    .toRadixString(16);

/// Steam keeps a small icon named by its hash, beside its other pictures.
String? _steamIcon(String dir, String id) {
  final cache = Directory(
    findCI(
      '$dir/prefix/drive_c',
      'Program Files (x86)/Steam/appcache/librarycache/$id',
    ),
  );
  if (!cache.existsSync()) return null;
  final hashed = RegExp(r'/[0-9a-f]{40}\.jpg$');
  final files = cache.listSync(followLinks: false).whereType<File>();
  final icon = files.where((file) => hashed.hasMatch(file.path)).firstOrNull;
  if (icon != null) return icon.path;
  final logo = File('${cache.path}/logo.png');
  return logo.existsSync() ? logo.path : null;
}

/// The largest icon of a PE as an `.ico` of one image, valid for the PNG and
/// the DIB icons alike (design §3), or null if it has none.
Uint8List? _peIcon(String path) {
  final file = File(path).openSync();
  try {
    final dos = file.readSync(64);
    if (dos.length < 64 || dos[0] != 0x4D || dos[1] != 0x5A) return null;
    final pe = ByteData.sublistView(dos).getUint32(60, Endian.little);
    file.setPositionSync(pe);
    final header = ByteData.sublistView(file.readSync(24));
    final sections = header.getUint16(6, Endian.little);
    final optional = header.getUint16(20, Endian.little);
    file.setPositionSync(pe + 24 + optional);
    final table = file.readSync(40 * sections);
    for (var i = 0; i < sections; i++) {
      final row = table.sublist(i * 40, i * 40 + 40);
      if (latin1.decode(row.sublist(0, 5)) != '.rsrc') continue;
      final fields = ByteData.sublistView(row);
      final size = fields.getUint32(16, Endian.little);
      if (size > _maxResources) return null;
      file.setPositionSync(fields.getUint32(20, Endian.little));
      return _iconIn(file.readSync(size), fields.getUint32(12, Endian.little));
    }
    return null;
  } finally {
    file.closeSync();
  }
}

Uint8List? _iconIn(Uint8List resources, int address) {
  final data = ByteData.sublistView(resources);

  List<(int, int)> entries(int at) {
    final count =
        data.getUint16(at + 12, Endian.little) +
        data.getUint16(at + 14, Endian.little);
    return [
      for (var i = 0; i < count; i++)
        (
          data.getUint32(at + 16 + 8 * i, Endian.little),
          data.getUint32(at + 20 + 8 * i, Endian.little),
        ),
    ];
  }

  Uint8List leaf(int offset) {
    var at = offset;
    while (at & 0x80000000 != 0) {
      at = entries(at & 0x7fffffff).first.$2;
    }
    final start = data.getUint32(at, Endian.little) - address;
    return resources.sublist(
      start,
      start + data.getUint32(at + 4, Endian.little),
    );
  }

  const iconType = 3, groupType = 14;
  final types = entries(0);
  final group = types.where((type) => type.$1 == groupType).firstOrNull;
  final icons = types.where((type) => type.$1 == iconType).firstOrNull;
  if (group == null || icons == null) return null;

  final directory = leaf(entries(group.$2 & 0x7fffffff).first.$2);
  final rows = ByteData.sublistView(directory).getUint16(4, Endian.little);
  var best = -1, bestSide = -1;
  for (var i = 0; i < rows; i++) {
    final width = directory[6 + 14 * i];
    final side = width == 0 ? 256 : width;
    if (side > bestSide) {
      bestSide = side;
      best = 6 + 14 * i;
    }
  }
  if (best < 0) return null;

  final id = ByteData.sublistView(directory)
      .getUint16(best + 12, Endian.little);
  final icon = leaf(
    entries(icons.$2 & 0x7fffffff).firstWhere((entry) => entry.$1 == id).$2,
  );
  final out = Uint8List(22 + icon.length);
  final head = ByteData.sublistView(out)
    ..setUint16(2, 1, Endian.little)
    ..setUint16(4, 1, Endian.little);
  out.setRange(6, 18, directory, best);
  head
    ..setUint32(14, icon.length, Endian.little)
    ..setUint32(18, 22, Endian.little);
  out.setRange(22, out.length, icon);
  return out;
}

/// Turns [option] on or off for the app [key] of [bottle] (PE7). It is kept in
/// a bottle of either runtime; only a Mach9 launch sends it.
void setNativeOption(
  String home,
  String bottle,
  String key,
  NativeOption option, {
  required bool on,
}) {
  final dir = _existing(home, bottle);
  _appWithKey(home, bottle, key);
  final settings = _settings(dir);
  final names = {...?settings.native[key]};
  on ? names.add(option.name) : names.remove(option.name);
  _saveSettings(
    dir,
    _with(
      settings,
      native: {
        for (final MapEntry(key: app, :value) in settings.native.entries)
          if (app != key) app: value,
        if (names.isNotEmpty) key: names.toList()..sort(),
      },
    ),
  );
}

/// The native options the app [key] of [bottle] has on (PE7).
Set<NativeOption> nativeOptions(String home, String bottle, String key) => {
  for (final name
      in _settings(_existing(home, bottle)).native[key] ?? const <String>[])
    NativeOption.values.byName(name),
};
