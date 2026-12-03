part of 'engine.dart';

/// Where the fixes come from. A test replaces it; the app never does.
String fixesSource = fixesJson;

/// Where Bodega's own fixes come from (D7). A test replaces it; the app never
/// does.
String bodegaFixesSource = bodegaFixesJson;

/// The highball-db commit the data comes from.
const fixesSourceCommit = fixesCommit;

/// One thing a fix does (F2). [platforms] says where it was verified, and a host
/// applies only its own: `env` sets a variable, `registry` writes a value,
/// `dlloverride` adds to WINEDLLOVERRIDES, `ini` sets [name] in [section]
/// of [file] to [data], and `file` makes [data] the whole of [file], a path
/// under the prefix's `drive_c`; those two when the user accepts them (D8, D9,
/// GF7). [source] names the data file, for its errors.
class FixStep {
  FixStep.fromJson(Map<String, dynamic> json, [String source = _generated])
    : type = json['type'] as String,
      name = json['name'] as String?,
      value = json['value'] as String?,
      key = json['key'] as String?,
      valueType = json['valueType'] as String?,
      data = json['data'] as String?,
      file = json['file'] as String?,
      section = json['section'] as String?,
      platforms = List<String>.from(json['platforms'] as List) {
    if (!const {
      'env',
      'registry',
      'dlloverride',
      'ini',
      'file',
    }.contains(type)) {
      throw CorruptData(source, 'unknown step type: $type');
    }
    if (type == 'file' && (data == null || !_plainPath(file))) {
      throw CorruptData(
        source,
        'a file step needs data and a path under drive_c, with / and no '
        '.. segment: $file',
      );
    }
    if (type == 'ini' &&
        (section == null ||
            name == null ||
            data == null ||
            !(file ?? '').toUpperCase().startsWith(r'%USERPROFILE%\'))) {
      throw CorruptData(
        source,
        r'an ini step needs a file under %USERPROFILE%\, a section, a name '
        'and data: $file',
      );
    }
  }

  final String type;
  final String? name, value, key, valueType, data, file, section;
  final List<String> platforms;

  bool get applies => platforms.contains(hostPlatform.id);

  /// A change to the game's own files, which the user applies once and a
  /// launch never does (D9, GF8).
  bool get byUser => type == 'ini' || type == 'file';

  /// An `env` step for Rosetta, D3DMetal, DXVK, MoltenVK, the Metal HUD or
  /// CrossOver's Wine tree, none of which a Mach9 bottle has (PE6, P5, GF7).
  bool get forRosettaOnly =>
      type == 'env' &&
      const [
        'ROSETTA_',
        'D3DM_',
        'DXVK_',
        'MVK_',
        'MTL_HUD_',
        'CX_',
      ].any((prefix) => name!.startsWith(prefix));
}

/// A relative path with `/`, and no empty, `.` or `..` segment (GF7).
bool _plainPath(String? path) =>
    path != null &&
    !path.contains(r'\') &&
    path.split('/').every((part) => !const ['', '.', '..'].contains(part));

/// [steps] as a bottle of [kind] runs them: a Mach9 bottle leaves out the
/// Rosetta-only ones (PE6).
List<FixStep> _stepsFor(RuntimeKind kind, List<FixStep> steps) =>
    kind == RuntimeKind.mach9
    ? [
        for (final step in steps)
          if (!step.forRosettaOnly) step,
      ]
    : steps;

const _generated = 'fixes_data.dart', _bodegas = 'bodega_fixes_data.dart';

/// What a game needs to run well (F1): its Steam app id or the names of its
/// exe, the steps, the runtimes it needs, and what upstream wrote about it.
/// Notes and known issues stay in English.
class GameFix {
  GameFix.fromJson(Map<String, dynamic> json, [String source = _generated])
    : id = json['id'] as String,
      title = json['title'] as String,
      steam = json['steam'] as int?,
      exes = List<String>.from((json['exes'] ?? const <String>[]) as List),
      requires = List<String>.from(
        (json['requires'] ?? const <String>[]) as List,
      ),
      optIn = json['optIn'] as bool,
      steps = [
        for (final step in json['steps'] as List)
          FixStep.fromJson(step as Map<String, dynamic>, source),
      ],
      notes = List<String>.from(json['notes'] as List),
      knownIssues = [
        for (final issue in json['knownIssues'] as List)
          (
            symptom: issue['symptom'] as String,
            cause: issue['cause'] as String,
            fix: issue['fix'] as String,
          ),
      ],
      source = json['source'] as String,
      verified = json['verified'] == null
          ? null
          : Map<String, String?>.from(json['verified'] as Map),
      status = (json['status'] ?? 'community') as String,
      backends = Map<String, String>.from(
        (json['backends'] ?? const <String, String>{}) as Map,
      ),
      antiCheat = switch (json['antiCheat']) {
        null => null,
        final cheat => (
          names: List<String>.from(cheat['names'] as List),
          verdict: cheat['verdict'] as String,
        ),
      },
      reports = switch (json['reports']) {
        null => null,
        final reports => (
          count: reports['count'] as int,
          median: reports['median'] as int,
          last: reports['last'] as String,
        ),
      },
      nativeMac = (json['nativeMac'] ?? false) as bool,
      leftOut = List<String>.from(
        (json['leftOut'] ?? const <String>[]) as List,
      ) {
    if (!const {'verified', 'community', 'blocked'}.contains(status)) {
      throw CorruptData(source, '$id: unknown status $status');
    }
    if (antiCheat case (verdict: final verdict, names: _)
        when verdict != 'warning' && verdict != 'blocked') {
      throw CorruptData(source, '$id: unknown anti-cheat verdict $verdict');
    }
  }

  final String id, title, source;

  /// `verified` (on Bodega), `community` (from highball-db's players) or
  /// `blocked` (anti-cheat or its publisher keeps it from working).
  final String status;

  /// The backend that worked, by platform id: highball-db's are the Mac's.
  final Map<String, String> backends;

  /// The anti-cheat's names and highball-db's verdict for the Mac: `warning`
  /// or `blocked`.
  final ({List<String> names, String verdict})? antiCheat;

  /// How many players reported a rating from 1 to 5, its median and the day
  /// of the last report.
  final ({int count, int median, String last})? reports;

  /// Whether the game also has a native Mac version.
  final bool nativeMac;

  /// The backend this host gets: only one it has.
  String? get backend => switch (backends[hostPlatform.id]) {
    final name? when backendNames.contains(name) => name,
    _ => null,
  };

  /// `blocked`, or from the reports' median: `works` (4 or 5), `playable` (3)
  /// or `broken` (1 or 2); null with no reports.
  String? get rating => status == 'blocked'
      ? 'blocked'
      : switch (reports?.median) {
          null => null,
          >= 4 => 'works',
          3 => 'playable',
          _ => 'broken',
        };

  /// Null for a game that is matched by its exe's name instead (D7).
  final int? steam;

  /// Lowercase exe file names: an application whose key ends in one of them
  /// gets this fix (D7).
  final List<String> exes;

  /// Ids of [dependencyTable] that the game needs (D5).
  final List<String> requires;

  /// An optional fix is shown but never applied by itself: it costs something.
  final bool optIn;
  final List<FixStep> steps;
  final List<String> notes;
  final List<({String symptom, String cause, String fix})> knownIssues;
  final Map<String, String?>? verified;

  /// The recipe steps the importer could not keep, by a short label: a
  /// variable's name, `copy <file>` or a step type (GF5, GF12).
  final List<String> leftOut;

  /// Some recipe step was left out, so the entry is not whole (ES1): its opt-in
  /// fix is never offered.
  bool get partial => leftOut.isNotEmpty;

  /// Whether the user may turn this opt-in fix on (ES2).
  bool get optInOffered => optIn && !partial;

  /// The steps this host applies at launch (F3, ES2): an opt-in fix's only when
  /// it is offered and [optedIn]. An `ini` or `file` step is never one: the
  /// user applies it once (D9, GF8).
  List<FixStep> stepsFor({required bool optedIn}) =>
      optIn && !(optedIn && optInOffered)
      ? const []
      : [
          for (final step in steps)
            if (step.applies && !step.byUser) step,
        ];

  /// The steps of a launch that did not opt in.
  List<FixStep> get active => stepsFor(optedIn: false);

  /// Whether some step must be in the game's environment: variables and DLL
  /// overrides, which only a Steam that starts with them can pass on.
  bool needsLaunchEnv({bool optedIn = false}) =>
      stepsFor(optedIn: optedIn).any((step) => step.type != 'registry');
}

/// The parsed data, kept while both sources stay the same strings.
({String fixes, String bodegas, List<GameFix> all})? _parsed;

List<GameFix> _allFixes() {
  if (_parsed case final parsed?
      when identical(parsed.fixes, fixesSource) &&
          identical(parsed.bodegas, bodegaFixesSource)) {
    return parsed.all;
  }
  final all = [
    for (final json in jsonDecode(fixesSource) as List)
      GameFix.fromJson(json as Map<String, dynamic>),
  ];
  // Bodega's own entry, verified here, replaces highball-db's of that id.
  final ids = <String>{};
  for (final json in jsonDecode(bodegaFixesSource) as List) {
    final fix = GameFix.fromJson(json as Map<String, dynamic>, _bodegas);
    if (!ids.add(fix.id)) {
      throw CorruptData(_bodegas, 'the id ${fix.id} is there twice');
    }
    all.removeWhere((other) => other.id == fix.id);
    for (final id in fix.requires) {
      if (!dependencyTable.any((row) => row.id == id)) {
        throw CorruptData(_bodegas, '${fix.id} requires $id, which is unknown');
      }
    }
    all.add(fix);
  }
  _parsed = (
    fixes: fixesSource,
    bodegas: bodegaFixesSource,
    all: List.unmodifiable(all),
  );
  return _parsed!.all;
}

/// The fixes in file order, the generated ones and then Bodega's (D7),
/// filtered by [query] on id and title.
List<GameFix> gameFixes([String query = '']) {
  final text = query.toLowerCase();
  return _allFixes().where((fix) {
    return fix.id.contains(text) || fix.title.toLowerCase().contains(text);
  }).toList();
}

/// The fix of a Steam game, or null if there is none. Bodega's own come
/// first.
GameFix? fixForSteamApp(int appid) =>
    _matchOrder().where((fix) => fix.steam == appid).firstOrNull;

/// A fix by id or by Steam app id.
GameFix gameFix(String idOrApp) =>
    gameFixes()
        .where(
          (fix) =>
              fix.id == idOrApp ||
              (fix.steam != null && '${fix.steam}' == idOrApp),
        )
        .firstOrNull ??
    (throw BadChoice(ChoiceKind.fix, idOrApp));

/// How [gameFor] matched an app (G3).
enum MatchKind { steam, exe, title }

typedef GameMatch = ({GameFix fix, MatchKind by});

/// Bodega's own fixes, verified here, before highball-db's.
Iterable<GameFix> _matchOrder() {
  final all = _allFixes();
  return [
    ...all.where((fix) => fix.source == 'bodega'),
    ...all.where((fix) => fix.source != 'bodega'),
  ];
}

/// [title] lowercased, without trademark signs, with every run of other
/// characters than letters and digits as one space.
String normalTitle(String title) => title
    .toLowerCase()
    .replaceAll(RegExp('[™®©]'), '')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

/// The configuration of [app] (G3): a Steam game's by its app id only; any
/// other by its exe's file name, and else by its title.
GameMatch? gameFor(InstalledApp app) {
  if (app.key.startsWith('steam:')) {
    final id = int.tryParse(app.key.substring('steam:'.length));
    final fix = id == null ? null : fixForSteamApp(id);
    return fix == null ? null : (fix: fix, by: MatchKind.steam);
  }
  final fixes = _matchOrder();
  final exe = app.exe.split(RegExp(r'[/\\]')).last.toLowerCase();
  if (fixes.where((fix) => fix.exes.contains(exe)).firstOrNull
      case final fix?) {
    return (fix: fix, by: MatchKind.exe);
  }
  final title = normalTitle(app.title);
  if (title.isEmpty) return null;
  final fix = fixes.where((fix) => normalTitle(fix.title) == title).firstOrNull;
  return fix == null ? null : (fix: fix, by: MatchKind.title);
}

/// [app]'s configuration in the bottle at [dir], unless the user turned it
/// off (G6).
GameMatch? _gameIn(String dir, InstalledApp app) =>
    _settings(dir).configOff.contains(app.key) ? null : gameFor(app);

InstalledApp _appWithKey(String home, String bottle, String key) =>
    _appsIn(
      bottle,
      _existing(home, bottle),
    ).where((app) => app.key == key).firstOrNull ??
    (throw AppNotFound(bottle, key));

/// What a launch of an app gets from its game's configuration and from auto
/// (G7). [openApp] launches from the same match, so what is shown is what
/// runs.
typedef GamePlan = ({
  InstalledApp app,

  /// The app's game, or null with no entry. It stays when the user turns the
  /// configuration off, so the switch can turn it back on.
  GameMatch? match,

  /// False when the user turned the configuration off: then nothing below
  /// comes from it.
  bool on,
  ({String name, String origin}) backend,

  /// What auto read in the exe, when auto chose.
  ExeGraphics? graphics,
  Map<String, String> env,
  List<String> overrides,
  List<FixStep> registry,

  /// The steps that change the game's own files, `ini` and `file`, which the
  /// user applies (D9, GF11).
  List<FixStep> files,
  List<String> requires,
  String? verdict,

  /// The app took its game's opt-in fix, and it is offered (ES3).
  bool optIn,
});

/// The program [openApp] starts for [app].
String _appProgram(InstalledApp app) =>
    app.exe.startsWith('/') ? app.exe : 'C:\\${app.exe.replaceAll('/', r'\')}';

Future<GamePlan> gamePlan(String home, String bottle, String key) async {
  final app = _appWithKey(home, bottle, key);
  final dir = _existing(home, bottle);
  final settings = _settings(dir);
  final on = !settings.configOff.contains(key);
  final match = gameFor(app);
  final fix = on ? match?.fix : null;
  final optedIn = (fix?.optInOffered ?? false) && settings.optIn.contains(key);
  final program = _appProgram(app);
  final (exe: _, cwd: _, :scan) = _programPaths('$dir/prefix/drive_c', program);
  final backend = await resolveBackend(
    home,
    dir,
    program,
    scan,
    config: fix?.backend,
  );
  final steps = _stepsFor(
    _bottleRuntimeIn(dir),
    fix?.stepsFor(optedIn: optedIn) ?? const <FixStep>[],
  );
  return (
    app: app,
    match: match,
    on: on,
    backend: backend,
    graphics: backend.origin == 'auto' && scan != null
        ? await exeGraphics(scan)
        : null,
    env: {
      for (final step in steps)
        if (step.type == 'env')
          if (fixValue(step.value!) case final value?) step.name!: value,
    },
    overrides: [
      for (final step in steps)
        if (step.type == 'dlloverride') step.value!,
    ],
    registry: [
      for (final step in steps)
        if (step.type == 'registry') step,
    ],
    files: [
      for (final step in fix?.steps ?? const <FixStep>[])
        if (step.byUser && step.applies) step,
    ],
    requires: fix?.requires ?? const [],
    verdict: settings.verdicts[key],
    optIn: optedIn,
  );
}

/// Turns [key]'s game configuration on or off (G6). Off first deletes the
/// registry values it writes at launch; on writes them again at the next one.
Future<void> setGameConfig(
  String home,
  String bottle,
  String key, {
  required bool on,
}) async {
  final app = _appWithKey(home, bottle, key);
  final dir = _existing(home, bottle);
  if (!on) {
    for (final step
        in gameFor(app)?.fix
                .stepsFor(optedIn: true)
                .where((step) => step.type == 'registry') ??
            const <FixStep>[]) {
      final log = await _launchIn(home, bottle, 'reg', [
        'delete',
        step.key!,
        '/v',
        step.name!,
        '/f',
      ], backend: 'wine');
      final code = await exitOf(log);
      // 1: the value is not there, which is what off wants.
      if (code != 0 && code != 1) throw WineToolFailed(WineTool.reg, code, log);
    }
  }
  final settings = _settings(dir);
  _saveSettings(
    dir,
    _with(
      settings,
      configOff: on
          ? ({...settings.configOff}..remove(key))
          : {...settings.configOff, key},
    ),
  );
}

/// Takes [key]'s opt-in fix, or leaves it (ES3). Off first deletes the
/// registry values it writes; on writes them at the next launch. A fix that is
/// not offered (not opt-in, or partial) cannot be taken.
Future<void> setGameOptIn(
  String home,
  String bottle,
  String key, {
  required bool on,
}) async {
  final app = _appWithKey(home, bottle, key);
  final dir = _existing(home, bottle);
  final fix = gameFor(app)?.fix;
  if (on && !(fix?.optInOffered ?? false)) {
    throw BadChoice(ChoiceKind.fix, fix?.id ?? key);
  }
  if (!on && fix != null) {
    for (final step
        in fix
            .stepsFor(optedIn: true)
            .where((step) => step.type == 'registry')) {
      final log = await _launchIn(home, bottle, 'reg', [
        'delete',
        step.key!,
        '/v',
        step.name!,
        '/f',
      ], backend: 'wine');
      final code = await exitOf(log);
      // 1: the value is not there, which is what off wants.
      if (code != 0 && code != 1) throw WineToolFailed(WineTool.reg, code, log);
    }
  }
  final settings = _settings(dir);
  _saveSettings(
    dir,
    _with(
      settings,
      optIn: on ? {...settings.optIn, key} : ({...settings.optIn}..remove(key)),
    ),
  );
}

/// Saves what the user said of [key]'s game, one of [gameVerdicts], or clears
/// it with null (G6).
void setGameVerdict(String home, String bottle, String key, String? verdict) {
  _appWithKey(home, bottle, key);
  if (verdict != null) _checkVerdict(verdict);
  final dir = _existing(home, bottle);
  final settings = _settings(dir);
  final verdicts = {...settings.verdicts}..remove(key);
  if (verdict != null) verdicts[key] = verdict;
  _saveSettings(dir, _with(settings, verdicts: verdicts));
}

/// [value] with highball-db's `${memoryMB*0.375}` worked out for this host, or
/// null if it holds a placeholder Bodega does not know, or the memory can't be
/// read: then the step is left out, rather than passed on as text.
String? fixValue(String value) {
  // With the memory unknown, a budget of 0 would be worse than none.
  if (value.contains(r'${memoryMB') && hostPlatform.memoryMB <= 0) return null;
  final sized = value.replaceAllMapped(
    RegExp(r'\$\{memoryMB\*([0-9.]+)\}'),
    (match) => '${(hostPlatform.memoryMB * double.parse(match[1]!)).round()}',
  );
  return sized.contains(r'${') ? null : sized;
}

/// The note that goes in the log when a fix could not reach the game; [hintsIn]
/// reads it back as [LogHint.fixNotApplied].
const fixNotApplied = 'fix not applied: Steam was already open';

/// [fixNotApplied], by a name that [LogHint.fixNotApplied] does not hide inside
/// its enum.
const _fixNote = fixNotApplied;

/// Whether Steam runs in the bottle. With no wineserver nothing does, which
/// takes no time to know (design §5); else `tasklist` tells, without a window.
Future<bool> _steamRunning(String home, String bottle) async {
  final dir = _existing(home, bottle);
  final prefix = '$dir/prefix';
  final wait = await Process.start(
    '${runtimeDir(home, _bottleRuntimeIn(dir))}/engine/bin/wineserver',
    ['-w'],
    environment: wineEnv(prefix, Platform.environment),
    includeParentEnvironment: false,
  );
  final idle = await wait.exitCode
      .then((_) => true)
      .timeout(
        const Duration(milliseconds: 500),
        onTimeout: () {
          wait.kill();
          return false;
        },
      );
  if (idle) return false;
  final log = await _launchIn(
    home,
    bottle,
    'tasklist',
    const [],
    backend: 'wine',
    label: 'tasklist',
  );
  await exitOf(log);
  return File(log)
      .readAsLinesSync(encoding: latin1)
      .any((line) => line.toLowerCase().startsWith('steam.exe '));
}

/// Writes the registry values of [fix] into the bottle, which a variable cannot do (F3).
Future<void> _applyFixRegistry(
  String home,
  String bottle,
  GameFix fix, {
  bool optedIn = false,
}) async {
  for (final step
      in fix
          .stepsFor(optedIn: optedIn)
          .where((step) => step.type == 'registry')) {
    final log = await _launchIn(home, bottle, 'reg', [
      'add',
      step.key!,
      '/v',
      step.name!,
      '/t',
      step.valueType!,
      '/d',
      step.data!,
      '/f',
    ], backend: 'wine');
    final code = await exitOf(log);
    if (code != 0) throw WineToolFailed(WineTool.reg, code, log);
  }
}

/// D8: [text] with [name] in [section] set to [value], and nothing else
/// changed: the section and the key match without case, the line ends stay. A
/// key missing from its section goes after the section's last line; a missing
/// section goes at the end, with the text's own line end.
String setIniValue(String text, String section, String name, String value) {
  final end = text.contains('\r\n') ? '\r\n' : '\n';
  final lines = text.split('\n');
  final header = RegExp(r'^\s*\[(.*)\]\s*$');
  int? start, last;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].replaceFirst(RegExp(r'\r$'), '');
    if (header.firstMatch(line) case final match?) {
      if (start != null) break;
      if (match[1]!.trim().toLowerCase() == section.toLowerCase()) start = i;
      continue;
    }
    if (start == null) continue;
    if (line.trim().isNotEmpty) last = i;
    final at = line.indexOf('=');
    if (at > 0 &&
        line.substring(0, at).trim().toLowerCase() == name.toLowerCase()) {
      final cr = lines[i].endsWith('\r') ? '\r' : '';
      lines[i] = '${line.substring(0, at + 1)}$value$cr';
      return lines.join('\n');
    }
  }
  final cr = end == '\r\n' ? '\r' : '';
  if (start == null) {
    final body = text.isEmpty || text.endsWith('\n') ? text : '$text$end';
    return '$body[$section]$end$name=$value$end';
  }
  final at = (last ?? start) + 1;
  if (at < lines.length) {
    lines.insert(at, '$name=$value$cr');
  } else {
    // The section ends a text with no line end after it: it gets one, and the
    // new line ends the text as the old one did.
    lines[at - 1] = '${lines[at - 1]}$cr';
    lines.add('$name=$value');
  }
  return lines.join('\n');
}

/// The host path of an `ini` step's file (D9): `%USERPROFILE%` is the profile
/// of the bottle's Windows user, or of the host's.
String _settingsPath(String dir, FixStep step) {
  final saved = _settings(dir).user;
  final user = saved.isEmpty ? hostUser : saved;
  final rest = step.file!
      .substring('%USERPROFILE%'.length)
      .replaceAll(r'\', '/');
  return '$dir/prefix/drive_c/users/$user$rest';
}

/// [path] if it is there, its real place being in the bottle's prefix or under
/// [env]'s HOME; null if it is not there. The profile's `Documents` is a link
/// to the host's own folder, which the game itself writes through; a link
/// that leads anywhere else is refused (D9).
String? _settingsFile(String dir, String path, Map<String, String> env) {
  if (FileSystemEntity.typeSync(path) != FileSystemEntityType.file) return null;
  final real = File(path).resolveSymbolicLinksSync();
  final prefix = Directory('$dir/prefix').resolveSymbolicLinksSync();
  final homes = [
    if (env['HOME'] case final home? when Directory(home).existsSync())
      Directory(home).resolveSymbolicLinksSync(),
  ];
  if (![prefix, ...homes].any((root) => real.startsWith('$root/'))) {
    throw UnexpectedLink(path);
  }
  return real;
}

/// The folder of a `file` step under the prefix's `drive_c`, as the data
/// names it.
String _gameFolderPath(String dir, FixStep step) {
  final parts = step.file!.split('/');
  return '$dir/prefix/drive_c/${parts.sublist(0, parts.length - 1).join('/')}';
}

/// Where a `file` step writes (GF9): each segment found without case, as Steam
/// games are found. Null when its folder is not there. A folder or file whose
/// real place is out of the bottle's prefix is [UnexpectedLink]: the game's
/// files are never anywhere else.
String? _gameFile(String dir, FixStep step) {
  final drive = '$dir/prefix/drive_c';
  final parts = step.file!.split('/');
  final folder = findCI(drive, parts.sublist(0, parts.length - 1).join('/'));
  if (!Directory(folder).existsSync()) return null;
  final prefix = Directory('$dir/prefix').resolveSymbolicLinksSync();
  if (!Directory(folder).resolveSymbolicLinksSync().startsWith('$prefix/')) {
    throw UnexpectedLink(folder);
  }
  final file = findCI(folder, parts.last);
  if (FileSystemEntity.typeSync(file, followLinks: false) ==
          FileSystemEntityType.link &&
      !(FileSystemEntity.typeSync(file) == FileSystemEntityType.file &&
          File(file).resolveSymbolicLinksSync().startsWith('$prefix/'))) {
    throw UnexpectedLink(file);
  }
  return file;
}

/// Whether the game file of `file` step [step] has the copy Apply kept of the
/// game's own one (GF10), which the app names after Apply (user test F-11).
bool _gameFileBackedUp(String dir, FixStep step) {
  final file = _gameFile(dir, step);
  return file != null && File('$file.bodega-backup').existsSync();
}

/// Whether [file] holds exactly [bytes].
bool _holds(File file, List<int> bytes) =>
    file.existsSync() &&
    latin1.decode(file.readAsBytesSync()) == latin1.decode(bytes);

/// Where an `ini` or `file` step of a fix stands in the bottle (D9, GF9). For
/// a `file` step, [SettingState.noFile] means its folder is not there yet: the
/// game is not installed. [env] stands for this process's environment, whose
/// HOME bounds where an `ini` file may be.
SettingState fixStepState(
  String home,
  String bottle,
  FixStep step, [
  Map<String, String>? env,
]) {
  final dir = _existing(home, bottle);
  if (step.type == 'file') {
    final file = _gameFile(dir, step);
    if (file == null) return SettingState.noFile;
    return _holds(File(file), utf8.encode(step.data!))
        ? SettingState.applied
        : SettingState.notApplied;
  }
  final file = _settingsFile(
    dir,
    _settingsPath(dir, step),
    env ?? Platform.environment,
  );
  if (file == null) return SettingState.noFile;
  final text = latin1.decode(File(file).readAsBytesSync());
  return setIniValue(text, step.section!, step.name!, step.data!) == text
      ? SettingState.applied
      : SettingState.notApplied;
}

/// D9, GF10: applies the `ini` and `file` steps of fix [fixId] that this host
/// applies, once, at the user's word: never at launch. Refused while the bottle
/// runs, since the game writes its files again when it exits. An `ini` file
/// not there yet is [MissingFile], since the game makes it on its first run; a
/// `file` step's folder not there is [MissingFile] of the folder, since the
/// game is not installed. Every step is checked before any file is written. A
/// `file` step replaces a file with other contents, which is first kept as
/// `<file>.bodega-backup` unless a backup is there already: the first one is
/// the user's. Files are read and written as bytes, through a temporary file
/// renamed over each one.
Future<void> applyFixSettings(
  String home,
  String bottle,
  String fixId, [
  Map<String, String>? env,
]) async {
  final fix = gameFix(fixId);
  final steps = [
    for (final step in fix.steps)
      if (step.byUser && step.applies) step,
  ];
  if (steps.isEmpty) return;
  final dir = _existing(home, bottle);
  if (_installedRuntime(home, dir) case final rt?
      when await _serverRunning(rt, dir)) {
    throw BottleOpen(bottle);
  }
  final writes = <String, List<int>>{};
  final texts = <String, String>{};
  final backups = <String>{};
  for (final step in steps) {
    if (step.type == 'file') {
      final file =
          _gameFile(dir, step) ??
          (throw MissingFile(_gameFolderPath(dir, step)));
      final bytes = utf8.encode(step.data!);
      if (_holds(File(file), bytes)) continue;
      if (File(file).existsSync()) backups.add(file);
      writes[file] = bytes;
      continue;
    }
    final path = _settingsPath(dir, step);
    final file =
        _settingsFile(dir, path, env ?? Platform.environment) ??
        (throw MissingFile(path));
    // Two steps in one file: the second edits what the first left.
    final text = texts[file] ??= latin1.decode(File(file).readAsBytesSync());
    final changed = setIniValue(text, step.section!, step.name!, step.data!);
    if (changed == text) continue;
    texts[file] = changed;
    writes[file] = latin1.encode(changed);
  }
  for (final MapEntry(key: file, value: bytes) in writes.entries) {
    final backup = File('$file.bodega-backup');
    if (backups.contains(file) && !backup.existsSync()) {
      File(file).copySync(backup.path);
    }
    final tmp = File('$file.bodega-tmp')..writeAsBytesSync(bytes, flush: true);
    tmp.renameSync(file);
  }
}

/// The app's English words for a game's rating, status, anti-cheat and
/// reports, by their keys in `app_en.arb`: the engine has no ARBs, so they
/// are copied, and a test keeps them equal (GL2).
const gameWords = {
  'gamesRatingWorks': 'Works',
  'gamesRatingPlayable': 'Playable',
  'gamesRatingBroken': 'Broken',
  'gamesRatingBlocked': 'Blocked',
  'gamesRatingNone': 'No reports',
  'gamesStatusVerified': 'Tested on Bodega',
  'gamesStatusCommunity': 'Community',
  'gamesStatusBlocked': "Won't run",
  'gamesAntiCheatBlocked': "{names}: online play won't work on the Mac.",
  'gamesAntiCheatWarning': '{names}: online play may not work on the Mac.',
  'gamesReportsSource':
      "From Highball's players, on other Wine builds than Bodega's.",
  'gamesNativeMac': 'It also has a native Mac version, which needs no Wine.',
};

/// `docs/games.md`: every game Bodega has a configuration for, sorted by
/// title without case, in the app's words (GL1–GL3). `bodega fix markdown`
/// prints it.
String gamesMarkdown() {
  String word(String key) => gameWords[key]!;
  // What Markdown would read in a table cell or a link's text.
  String cell(String text) => text.replaceAllMapped(
    RegExp(r'[\\|\[\]*_<>`]'),
    (match) => '\\${match[0]}',
  );
  final games = gameFixes()
    ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  String rating(GameFix game) => switch (game.rating) {
    'works' => word('gamesRatingWorks'),
    'playable' => word('gamesRatingPlayable'),
    'broken' => word('gamesRatingBroken'),
    'blocked' => word('gamesRatingBlocked'),
    _ => word('gamesRatingNone'),
  };
  String status(GameFix game) => switch (game.status) {
    'verified' => word('gamesStatusVerified'),
    'blocked' => word('gamesStatusBlocked'),
    _ => word('gamesStatusCommunity'),
  };
  String antiCheat(GameFix game) => switch (game.antiCheat) {
    null => '',
    (:final names, :final verdict) => word(
      verdict == 'blocked' ? 'gamesAntiCheatBlocked' : 'gamesAntiCheatWarning',
    ).replaceFirst('{names}', cell(names.join(', '))),
  };
  final rows = [
    for (final game in games)
      [
        if (game.steam case final steam?)
          '[${cell(game.title)}](https://store.steampowered.com/app/$steam/)'
        else
          cell(game.title),
        rating(game),
        status(game),
        antiCheat(game),
        if (game.reports case (:final count, :final last, median: _))
          '$count, the last on $last'
        else
          '',
        game.nativeMac ? 'Yes' : '',
      ].join(' | '),
  ];
  final commit = fixesSourceCommit.substring(0, 7);
  return '''
<!-- Generated by `bodega fix markdown`: don't edit by hand. -->

# Games

The ${games.length} games Bodega has a configuration for, as the app shows them. Use your browser's find (⌘F) to search.

They come from [highball-db](https://github.com/gauthierpiarrette/highball-db) (CC0) at commit `$commit`, thanks to Highball's players, and from Bodega's own tests.

All of it was seen on the Mac: the players' reports and Bodega's tests alike. On Linux nobody has tested these games with Bodega yet, and the configurations' steps, made on the Mac, are not applied there.

- **Rating**: what the players' reports say, by their median: ${word('gamesRatingWorks')}, ${word('gamesRatingPlayable')} or ${word('gamesRatingBroken')}; ${word('gamesRatingBlocked')} when anti-cheat or the publisher keeps the game from running; ${word('gamesRatingNone')}. ${word('gamesReportsSource')}
- **Status**: ${word('gamesStatusVerified')}, ${word('gamesStatusCommunity')} (from highball-db's players, not tested on Bodega) or ${word('gamesStatusBlocked')}.
- **Anti-cheat**: its names, and what that means for online play.
- **Reports**: how many players reported the game, and the day of the last report.
- **Mac version**: ${word('gamesNativeMac')}

| Game | Rating | Status | Anti-cheat | Reports | Mac version |
|---|---|---|---|---|---|
${rows.map((row) => '| $row |').join('\n')}
''';
}
