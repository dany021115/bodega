part of 'engine.dart';

// Android games (.sdd/android-support, design §4): an app of ours apart,
// "Bodega Android.app" (`android/` in the repo), that shows a whole Android in
// a window. The engine and Android's image are downloaded when the user asks,
// into `<home>/android`: `engine/` holds the app and `home/` what it writes,
// games included. Bodega talks to it through the socket `home/state.json`
// names.

/// The Android engine this Bodega installs. Its files are in the release
/// `android-<version>`, whose `SHA256SUMS-android` the release key signs.
/// `android/Info.plist` holds the same version.
const androidEngine = (
  version: '0.1.0',
  minimumMacos: '15.0',
  file: 'Bodega-Android-0.1.0.zip',
  release:
      'https://github.com/dany021115/bodega/releases/download/android-0.1.0',
);

/// The Android image, from Google's public build server and nowhere else: not
/// ours to host (design §5). Pinned, as the engine's fixes match exact builds;
/// `android/inputs.json` holds the same build.
const androidImage = (
  android: '17',
  build: '16644040',
  file: 'aosp_cf_arm64_only_phone-img-16644040.zip',
  bytes: 1101174958,
  sha256: 'a9314183f3cf4d15a0a2121a85f8300ca7990788c52474d322c6fe9320b40802',
);

/// What must be free before installing: the image zipped and unpacked, and
/// what the first starts write.
const androidDisk = 6 * 1000 * 1000 * 1000;

/// What MindTheGapps' package takes to download, about, and then on disk, in
/// Android's system and its working copy (AN12).
const androidGoogleBytes = 545 * 1000 * 1000;
const androidGoogleDisk = 4 * 1000 * 1000 * 1000;

/// Why Android did not take an app, or [other].
enum AndroidProblem {
  damaged,
  encrypted,
  only32,
  onlyX86,
  newerAndroid,
  noSpace,
  other,
}

/// What of Android is here. [engine] is the installed version, null for none;
/// [google] says that Google Play was installed (AN12), and [bytes] is what
/// everything takes on disk.
typedef AndroidStatus = ({
  String? engine,
  bool image,
  bool running,
  bool google,
  int bytes,
});

/// An app the user installed in Android. [icon] is a PNG's path, and [played]
/// when it was last in front.
typedef AndroidApp = ({
  String package,
  String label,
  String? icon,
  bool game,
  DateTime? played,
});

/// The kinds of file Android installs (AN5), lower case.
const androidExtensions = ['apk', 'xapk', 'apkm', 'apks'];

String _androidApp(String home) => '$home/android/engine/Bodega Android.app';
String _androidHome(String home) => '$home/android/home';
String _androidExe(String home) =>
    '${_androidApp(home)}/Contents/MacOS/BodegaAndroid';
File _androidGoogle(String home) => File('${_androidHome(home)}/google-apps');

/// Starts the engine's app with [args], apart from this process: a test
/// replaces it.
Future<void> Function(String home, List<String> args) launchAndroid =
    _launchAndroid;

Future<void> _launchAndroid(String home, List<String> args) async {
  // By `open`, so that macOS treats it as an app of its own; `-n`, since two
  // data folders may each have theirs.
  await _run('/usr/bin/open', ['-n', _androidApp(home), '--args', ...args]);
}

/// The installed engine's version, or null.
String? _androidVersion(String home) {
  final plist = File('${_androidApp(home)}/Contents/Info.plist');
  if (!plist.existsSync() || !File(_androidExe(home)).existsSync()) return null;
  return RegExp(
    r'<key>CFBundleShortVersionString</key>\s*<string>([^<]+)</string>',
  ).firstMatch(plist.readAsStringSync())?.group(1);
}

bool _hasAndroidImage(String home) => File(
  '${_androidHome(home)}/Library/Application Support/Avo/images/'
  'android-${androidImage.android}-${androidImage.build}/manifest.json',
).existsSync();

Future<AndroidStatus> androidStatus(String home) async {
  final dir = '$home/android';
  var bytes = 0;
  if (Directory(dir).existsSync()) {
    // Never follows links. A file that goes meanwhile makes it end badly, and
    // the sum is still good.
    final du = await Process.run('/usr/bin/du', ['-sk', dir]);
    bytes = (int.tryParse('${du.stdout}'.split('\t').first) ?? 0) * 1024;
  }
  return (
    engine: _androidVersion(home),
    image: _hasAndroidImage(home),
    running: await androidRunning(home),
    google: _androidGoogle(home).existsSync(),
    bytes: bytes,
  );
}

/// The installed apps, the last played first and then by name, as the engine
/// left them in `home/apps.json`: Android need not run (AN7).
List<AndroidApp> androidApps(String home) {
  final List<Object?> list;
  try {
    list = jsonDecode(
      File('${_androidHome(home)}/apps.json').readAsStringSync(),
    ) as List<Object?>;
  } on Object {
    // Android has not started yet, or not since this file exists.
    return const [];
  }
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  return [
    for (final app in list.whereType<Map<String, Object?>>())
      if (app case {
        'package': final String package,
        'label': final String label,
      })
        (
          package: package,
          label: label,
          icon: app['icon'] is String
              ? '${_androidHome(home)}/${app['icon']}'
              : null,
          game: app['game'] == true,
          played: app['played'] is int
              ? DateTime.fromMillisecondsSinceEpoch(
                  (app['played']! as int) * 1000,
                )
              : null,
        ),
  ]..sort((a, b) {
    final byDate = (b.played ?? epoch).compareTo(a.played ?? epoch);
    return byDate != 0
        ? byDate
        : a.label.toLowerCase().compareTo(b.label.toLowerCase());
  });
}

/// Whether Android runs or starts, with its window open or not.
Future<bool> androidRunning(String home) async =>
    !const [null, 'stopped'].contains(await _androidState(home));

/// What the engine says of Android, or null when none runs. One that does not
/// answer, since it is ending or busy, still runs: `ending`.
Future<String?> _androidState(String home) async {
  try {
    final status = await _askAndroid(home, {
      'cmd': 'status',
    }).timeout(const Duration(seconds: 5));
    return status == null ? null : '${status['state']}';
  } on Object {
    return 'ending';
  }
}

/// Asks the running engine [request] and gives its last answer; null when none
/// runs. The answers before it go to [onEvent]. What it refuses is thrown.
Future<Map<String, Object?>?> _askAndroid(
  String home,
  Map<String, Object?> request, {
  void Function(Map<String, Object?> event)? onEvent,
}) async {
  final Socket socket;
  try {
    final state = File('${_androidHome(home)}/state.json').readAsStringSync();
    final path = (jsonDecode(state) as Map)['socket'] as String;
    socket = await Socket.connect(
      InternetAddress(path, type: InternetAddressType.unix),
      0,
    );
  } on Object {
    // No state, or one that a crash left: nobody listens there.
    return null;
  }
  try {
    socket.writeln(jsonEncode(request));
    Map<String, Object?>? last;
    await for (final line
        in socket
            .cast<List<int>>()
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      last = jsonDecode(line) as Map<String, Object?>;
      if (last['done'] == true || last['error'] != null) break;
      onEvent?.call(last);
    }
    if (last?['error'] case final String error) {
      throw AndroidFailed(
        AndroidProblem.values.asNameMap()[last!['problem']] ??
            AndroidProblem.other,
        error,
      );
    }
    if (last?['done'] != true) {
      throw const AndroidFailed(AndroidProblem.other, 'it ended');
    }
    return last;
  } finally {
    socket.destroy();
  }
}

/// [_askAndroid], after starting the engine without its window when none runs.
/// [language], `en` or `es`, is then the window's, if it is ever shown.
Future<Map<String, Object?>> _askStartedAndroid(
  String home,
  Map<String, Object?> request, {
  String? language,
  void Function(Map<String, Object?> event)? onEvent,
}) async {
  _requireAndroid(home);
  if (await _androidState(home) == null) {
    await launchAndroid(home, [
      '--home',
      _androidHome(home),
      '--background',
      if (language != null) ...['-AppleLanguages', '($language)'],
    ]);
    for (var i = 0; await _androidState(home) == null; i++) {
      if (i == 60) {
        throw const AndroidFailed(AndroidProblem.other, 'it did not start');
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }
  final answer = await _askAndroid(home, request, onEvent: onEvent);
  if (answer == null) {
    throw const AndroidFailed(AndroidProblem.other, 'it ended');
  }
  return answer;
}

/// An app open in Android, as a tab.
typedef AndroidTab = ({String package, String label, String icon});

/// What Bodega's own window shows of the running engine (AN19).
typedef AndroidUi = ({
  /// The engine's word: `stopped`, `starting`, `running`…
  String state,
  String detail,

  /// `home` for Bodega's, `android` for Android's own, or a package.
  String place,
  List<AndroidTab> tabs,

  /// How Android turned its picture, in quarters.
  int turn,

  /// The socket its picture is read from, once there is one.
  String? screen,

  /// Its own window is open.
  bool window,

  /// The file of the shown game's controls (AN6).
  String? controls,

  /// Android's keyboard is up.
  bool writing,
});

/// Null when no engine runs. The engine ends with this process, unless its own
/// window is open.
Future<AndroidUi?> androidUi(String home) async {
  final ui = await _askAndroid(home, {
    'cmd': 'ui',
    'owner': pid,
  }).timeout(const Duration(seconds: 5));
  if (ui == null) return null;
  final screen = '${ui['screen'] ?? ''}';
  final place = '${ui['place']}';
  final controls = screen.isEmpty ? null : _androidControls(home, place);
  return (
    state: '${ui['state']}',
    detail: '${ui['detail'] ?? ''}',
    place: place,
    tabs: [
      for (final tab in (ui['tabs']! as List).cast<Map<String, Object?>>())
        (
          package: '${tab['package']}',
          label: '${tab['label']}',
          icon: '${tab['icon']}',
        ),
    ],
    turn: (ui['turn'] as int?) ?? 0,
    screen: screen.isEmpty ? null : screen,
    window: ui['window'] == true,
    controls: controls,
    writing: ui['writing'] == true,
  );
}

/// The file of a game's controls, which `Controls.swift` reads and saves.
/// Bodega's home, the whole Android and the system's own apps have none.
String? _androidControls(String home, String place) =>
    !RegExp(r'^\w+(\.\w+)+$').hasMatch(place) ||
        place.startsWith('com.android.') ||
        place.startsWith('com.google.')
    ? null
    : '$home/controls/$place.json';

/// Goes to [place] (see [AndroidUi.place]), starting what does not run.
Future<void> chooseAndroid(String home, String place, {String? language}) =>
    _askStartedAndroid(home, {
      'cmd': 'choose',
      'place': place,
      'owner': pid,
    }, language: language);

/// `close` or `uninstall` a [package]; `recent`, `rotate`, `folder`, `trim`; `leave` when the
/// user goes elsewhere in Bodega and `back`; `hide` its own window; `restart`.
/// Without a running engine only `uninstall` has something to do.
Future<void> tellAndroid(String home, String order, {String? package}) {
  final request = {'cmd': order, 'package': ?package, 'owner': pid};
  return order == 'uninstall'
      ? _askStartedAndroid(home, request)
      : _askAndroid(home, request);
}

/// Saves Android's picture in its shared folder, and says where.
Future<String> androidScreenshot(String home) async =>
    '${(await _askStartedAndroid(home, {'cmd': 'screenshot'}))['path']}';

/// Android's settings and the values each may take (AN17). [memory] is in MiB.
typedef AndroidSettings = ({
  int height,
  int fps,
  int memory,
  int cores,
  List<int> heights,
  List<int> fpsChoices,
  List<int> memories,
  List<int> coreChoices,

  /// Something saved waits for Android's next start.
  bool restart,
});

/// Reads them, after saving those given.
Future<AndroidSettings> androidSettings(
  String home, {
  int? height,
  int? fps,
  int? memory,
  int? cores,
}) async {
  final changes = {
    'height': ?height,
    'fps': ?fps,
    'memory': ?memory,
    'cores': ?cores,
  };
  final said = await _askStartedAndroid(home, {
    'cmd': changes.isEmpty ? 'settings' : 'configure',
    'owner': pid,
    ...changes,
  });
  List<int> list(String key) => (said[key]! as List).cast<int>();
  return (
    height: said['height']! as int,
    fps: said['fps']! as int,
    memory: said['memory']! as int,
    cores: said['cores']! as int,
    heights: list('heights'),
    fpsChoices: list('fpsChoices'),
    memories: list('memories'),
    coreChoices: list('coreChoices'),
    restart: said['restart'] == true,
  );
}

void _requireAndroid(String home) {
  if (_androidVersion(home) == null || !_hasAndroidImage(home)) {
    throw const AndroidFailed(AndroidProblem.other, 'it is not installed');
  }
}

/// Puts the engine of [zip] in place of any before it (AN2). The caller has
/// checked [zip] against the signed checksums. Android is stopped first.
Future<void> installAndroidEngine(String home, String zip) async {
  await stopAndroid(home);
  final dir = Directory('$home/android')..createSync(recursive: true);
  final tmp = dir.createTempSync('.tmp-engine-');
  try {
    await _run('/usr/bin/ditto', ['-x', '-k', zip, tmp.path]);
    final app = '${tmp.path}/Bodega Android.app';
    if (!File('$app/Contents/MacOS/BodegaAndroid').existsSync()) {
      throw IncompleteArchive(zip, 'Bodega Android.app');
    }
    await _run('/usr/bin/codesign', ['--verify', '--deep', '--strict', app]);
    final engine = Directory('${dir.path}/engine');
    if (engine.existsSync()) engine.deleteSync(recursive: true);
    tmp.renameSync(engine.path);
  } finally {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  }
}

/// A link to the image's zip that works for some minutes, asked by the engine
/// to Google's build server.
Future<String> androidImageUrl(String home) async =>
    (await _run(_androidExe(home), [
      '--home',
      _androidHome(home),
      '--image-url',
      androidImage.build,
      androidImage.file,
    ])).trim();

/// Checks [zip] against the pinned SHA-256 and unpacks it; a wrong file is
/// deleted and nothing changes (AN2).
Future<void> installAndroidImage(
  String home,
  String zip, {
  void Function(double fraction)? onProgress,
}) async {
  if (await sha256Of(zip) != androidImage.sha256) {
    File(zip).deleteSync();
    throw ChecksumMismatch(zip);
  }
  final process = await Process.start(_androidExe(home), [
    '--home',
    _androidHome(home),
    '--import',
    zip,
  ]);
  final said = process.stderr.transform(utf8.decoder).join();
  await for (final line
      in process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
    if (double.tryParse(line) case final fraction?) onProgress?.call(fraction);
  }
  final code = await process.exitCode;
  if (code != 0 || !_hasAndroidImage(home)) {
    throw ProcessFailed('BodegaAndroid --import', code, await said);
  }
}

/// Shows Android's window, starting what does not run, and opens [package] in
/// it. [language], `en` or `es`, is the window's.
Future<void> openAndroid(
  String home, {
  String? package,
  String? language,
}) async {
  _requireAndroid(home);
  final asked = await _askAndroid(home, {'cmd': 'open', 'package': ?package});
  if (asked != null) return;
  await launchAndroid(home, [
    '--home',
    _androidHome(home),
    if (package != null) ...['--open', package],
    if (language != null) ...['-AppleLanguages', '($language)'],
  ]);
}

/// Installs the app at [path] (AN5). [onProgress] takes the fraction, null
/// while it cannot be told.
Future<void> installAndroidApp(
  String home,
  String path, {
  void Function(double? fraction)? onProgress,
}) {
  final file = File(path).absolute.path;
  if (!File(file).existsSync()) throw MissingFile(path);
  return _askStartedAndroid(
    home,
    {'cmd': 'install', 'path': file},
    onEvent: (event) =>
        onProgress?.call((event['fraction'] as num?)?.toDouble()),
  );
}

/// Installs Google Play from its packagers' own release, which the engine
/// checks against its digest (AN12), or takes it away.
Future<void> setAndroidGoogle(
  String home,
  bool on, {
  void Function(double? fraction)? onProgress,
}) async {
  await _askStartedAndroid(
    home,
    {'cmd': on ? 'google-install' : 'google-remove'},
    onEvent: (event) =>
        onProgress?.call((event['fraction'] as num?)?.toDouble()),
  );
  final mark = _androidGoogle(home);
  if (on) {
    mark.writeAsStringSync('');
  } else if (mark.existsSync()) {
    mark.deleteSync();
  }
}

/// Stops a Google Play install that has not changed Android yet.
Future<void> cancelAndroidGoogle(String home) =>
    _askAndroid(home, {'cmd': 'google-cancel'});

/// Android writes what it has, powers off, and its app ends (AN8).
Future<void> stopAndroid(String home) async {
  try {
    if (await _askAndroid(home, {'cmd': 'quit'}) == null) return;
  } on Object {
    // It may end before it answers: what counts is that it ends.
  }
  for (var i = 0; await _androidState(home) != null; i++) {
    if (i == 100) {
      throw const AndroidFailed(AndroidProblem.other, 'it did not stop');
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
}

/// Stops Android and takes the engine and its image away; with [everything],
/// also the games and their data, so that nothing stays (AN9).
Future<void> removeAndroid(String home, {bool everything = false}) async {
  await stopAndroid(home);
  for (final path in [
    if (everything) ...[
      '$home/android',
    ] else ...[
      '$home/android/engine',
      '${_androidHome(home)}/Library/Application Support/Avo/images',
    ],
  ]) {
    final dir = Directory(path);
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}

/// `bodega android <args>`, like [switchVerb]: null for a bad usage. The
/// engine itself is installed from the app, which checks its signature.
Future<int> Function(String home)? androidVerb(
  List<String> args,
  StringSink out,
) => switch (args) {
  ['status'] => (home) async {
    final status = await androidStatus(home);
    out
      ..writeln('engine: ${status.engine ?? 'not installed'}')
      ..writeln('android: ${status.image ? androidImage.android : 'none'}')
      ..writeln('google play: ${status.google ? 'installed' : 'no'}')
      ..writeln(status.running ? 'running' : 'stopped')
      ..writeln('${status.bytes ~/ 1000000} MB');
    return 0;
  },
  ['apps'] => (home) async {
    for (final app in androidApps(home)) {
      out.writeln('${app.package}\t${app.label}');
    }
    return 0;
  },
  ['open'] => (home) async {
    await openAndroid(home);
    return 0;
  },
  ['open', final package] => (home) async {
    await openAndroid(home, package: package);
    return 0;
  },
  ['install', final file] => (home) async {
    await installAndroidApp(home, file);
    return 0;
  },
  ['stop'] => (home) async {
    await stopAndroid(home);
    return 0;
  },
  ['remove'] => (home) async {
    await removeAndroid(home);
    return 0;
  },
  ['remove', '--all'] => (home) async {
    await removeAndroid(home, everything: true);
    return 0;
  },
  _ => null,
};
