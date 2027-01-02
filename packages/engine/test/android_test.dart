// Android (.sdd/android-support, design §4), against a fake engine that
// answers on a real socket.
@TestOn('mac-os')
library;

import 'dart:convert';
import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

void main() {
  late Directory temp;
  late String home;
  final asked = <Map<String, Object?>>[];
  final launched = <List<String>>[];
  ServerSocket? server;

  /// Lines answered to each command; the last is `done` when none is given.
  var answers = <String, List<Map<String, Object?>>>{};

  Future<void> serve() async {
    final path = '${temp.path}/s';
    server = await ServerSocket.bind(
      InternetAddress(path, type: InternetAddressType.unix),
      0,
    );
    File('$home/android/home/state.json')
        .writeAsStringSync(jsonEncode({'pid': 1, 'socket': path}));
    server!.listen((client) async {
      final line = await client
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .first;
      final request = jsonDecode(line) as Map<String, Object?>;
      asked.add(request);
      for (final answer
          in answers[request['cmd']] ??
              [
                {'done': true, 'state': 'running'},
              ]) {
        client.writeln(jsonEncode(answer));
      }
      await client.flush();
      client.destroy();
      if (request['cmd'] == 'quit') {
        // Ending, it takes calls that it no longer answers.
        answers['status'] = [];
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await server!.close();
      }
    });
  }

  void install({bool image = true}) {
    final app = '$home/android/engine/Bodega Android.app/Contents';
    File('$app/MacOS/BodegaAndroid').createSync(recursive: true);
    File('../../android/Info.plist').copySync('$app/Info.plist');
    if (image) {
      File(
        '$home/android/home/Library/Application Support/Avo/images/'
        'android-17-${androidImage.build}/manifest.json',
      ).createSync(recursive: true);
    }
  }

  setUp(() {
    // Short: a socket's path takes 103 bytes at most.
    temp = Directory('/tmp').createTempSync('bda');
    home = '${temp.path}/h';
    Directory('$home/android/home').createSync(recursive: true);
    asked.clear();
    launched.clear();
    answers = {};
    launchAndroid = (_, args) async {
      launched.add(args);
      if (args.contains('--background')) await serve();
    };
  });
  tearDown(() async {
    await server?.close();
    server = null;
    temp.deleteSync(recursive: true);
  });

  test('the pins are those of android/', () {
    final plist = File('../../android/Info.plist').readAsStringSync();
    expect(plist, contains('<string>${androidEngine.version}</string>'));
    expect(plist, contains('<string>${androidEngine.minimumMacos}</string>'));
    expect(androidEngine.file, contains(androidEngine.version));
    expect(androidEngine.release, endsWith('android-${androidEngine.version}'));
    final image =
        (jsonDecode(File('../../android/inputs.json').readAsStringSync())
                as Map)['image']
            as Map;
    expect(image['build'], androidImage.build);
    expect(image['android'], androidImage.android);
    expect(androidImage.file, contains(androidImage.build));
  });

  test('the status tells what is here', () async {
    var status = await androidStatus(home);
    expect(status.engine, isNull);
    expect(status.image, isFalse);
    expect(status.running, isFalse);
    install();
    await serve();
    status = await androidStatus(home);
    expect(status.engine, androidEngine.version);
    expect(status.image, isTrue);
    expect(status.running, isTrue);
    expect(status.bytes, greaterThan(0));
    answers['status'] = [
      {'done': true, 'state': 'stopped'},
    ];
    expect(await androidRunning(home), isFalse);
  });

  test('a state that a crash left is no running Android', () async {
    File('$home/android/home/state.json')
        .writeAsStringSync('{"socket": "${temp.path}/gone"}');
    expect(await androidRunning(home), isFalse);
    File('$home/android/home/state.json').writeAsStringSync('{');
    expect(await androidRunning(home), isFalse);
  });

  test('the apps are known with Android stopped, the last played first', () {
    install();
    expect(androidApps(home), isEmpty);
    final file = File('$home/android/home/apps.json')
      ..writeAsStringSync(
        jsonEncode([
          {'package': 'c.c', 'label': 'chess', 'game': true},
          {'package': 'b.b', 'label': 'Blocks', 'icon': 'icons/b.b.png'},
          {'package': 'a.a', 'label': 'Zone', 'game': true, 'played': 10},
          {'label': 'no package'},
        ]),
      );
    final apps = androidApps(home);
    expect(apps.map((app) => app.label), ['Zone', 'Blocks', 'chess']);
    expect(apps.first.played, DateTime.fromMillisecondsSinceEpoch(10000));
    expect(apps[1].icon, '$home/android/home/icons/b.b.png');
    expect(apps[1].game, isFalse);
    file.writeAsStringSync('[{');
    expect(androidApps(home), isEmpty);
  });

  test('open starts it once, then asks the one that runs', () async {
    expect(() => openAndroid(home), throwsA(isA<AndroidFailed>()));
    install();
    await openAndroid(home, package: 'a.b', language: 'es');
    expect(launched.single, [
      '--home',
      '$home/android/home',
      '--open',
      'a.b',
      '-AppleLanguages',
      '(es)',
    ]);
    await serve();
    await openAndroid(home, package: 'a.b');
    expect(launched, hasLength(1));
    expect(asked.last, {'cmd': 'open', 'package': 'a.b'});
  });

  test('Bodega\'s window: what shows, and going to a place without the '
      'engine\'s own window (AN19)', () async {
    install();
    expect(await androidUi(home), isNull);
    answers['ui'] = [
      {
        'done': true,
        'state': 'running',
        'detail': '',
        'place': 'a.b',
        'turn': 1,
        'screen': '/s',
        'window': false,
        'writing': true,
        'tabs': [
          {'package': 'a.b', 'label': 'A', 'icon': '/a.png'},
        ],
      },
    ];
    await chooseAndroid(home, 'a.b', language: 'es');
    expect(launched.single, [
      '--home',
      '$home/android/home',
      '--background',
      '-AppleLanguages',
      '(es)',
    ]);
    expect(asked.last, {'cmd': 'choose', 'place': 'a.b', 'owner': pid});
    final ui = (await androidUi(home))!;
    expect(
      (ui.state, ui.place, ui.turn, ui.screen),
      ('running', 'a.b', 1, '/s'),
    );
    expect(ui.tabs.single.label, 'A');
    expect((ui.controls, ui.writing), ('$home/controls/a.b.json', true));
    await tellAndroid(home, 'close', package: 'a.b');
    expect(asked.last, {'cmd': 'close', 'package': 'a.b', 'owner': pid});
  });

  test('with nothing running, leaving starts nothing', () async {
    install();
    await tellAndroid(home, 'leave');
    expect(launched, isEmpty);
  });

  test('settings are read, and saved with what changed (AN17)', () async {
    install();
    await serve();
    answers['settings'] = answers['configure'] = [
      {
        'done': true,
        'height': 900,
        'fps': 60,
        'memory': 4096,
        'cores': 4,
        'heights': [720, 900],
        'fpsChoices': [30, 60],
        'memories': [4096],
        'coreChoices': [4],
        'restart': true,
      },
    ];
    final settings = await androidSettings(home);
    expect(asked.last['cmd'], 'settings');
    expect(settings.heights, [720, 900]);
    expect(settings.restart, isTrue);
    await androidSettings(home, height: 720);
    expect(asked.last, {'cmd': 'configure', 'height': 720, 'owner': pid});
  });

  test('an app is installed without opening the window, and a refusal says '
      'why', () async {
    install();
    final apk = File('${temp.path}/a.apk')..writeAsStringSync('');
    answers['install'] = [
      {'phase': 'inspecting', 'fraction': null},
      {'phase': 'transferring', 'fraction': 1},
      {'done': true},
    ];
    final seen = <double?>[];
    await installAndroidApp(home, apk.path, onProgress: seen.add);
    expect(launched.single, contains('--background'));
    expect(asked.last['path'], apk.path);
    expect(seen, [null, 1.0]);
    for (final problem in AndroidProblem.values) {
      answers['install'] = [
        {'error': 'no', 'problem': problem.name},
      ];
      await expectLater(
        installAndroidApp(home, apk.path),
        throwsA(
          isA<AndroidFailed>().having((f) => f.problem, 'problem', problem),
        ),
      );
    }
    expect(
      () => installAndroidApp(home, '${temp.path}/none.apk'),
      throwsA(isA<MissingFile>()),
    );
  });

  test('an engine that ends in the middle is a failure', () async {
    install();
    await serve();
    answers['google-install'] = [
      {'phase': 'downloading', 'fraction': 0.1},
    ];
    await expectLater(
      setAndroidGoogle(home, true),
      throwsA(isA<AndroidFailed>()),
    );
    expect((await androidStatus(home)).google, isFalse);
  });

  test('Google Play is remembered while Android is stopped', () async {
    install();
    await setAndroidGoogle(home, true);
    await stopAndroid(home);
    expect(await androidRunning(home), isFalse);
    expect((await androidStatus(home)).google, isTrue);
    await setAndroidGoogle(home, false);
    expect((await androidStatus(home)).google, isFalse);
  });

  test('stopping waits for an engine that ends without answering', () async {
    install();
    await serve();
    answers['quit'] = [];
    await stopAndroid(home);
    expect(asked.where((a) => a['cmd'] == 'status'), isNotEmpty);
    expect(await androidRunning(home), isFalse);
  });

  test('a wrong image is deleted and nothing changes', () async {
    install(image: false);
    final zip = File('${temp.path}/i.zip')..writeAsStringSync('no');
    await expectLater(
      installAndroidImage(home, zip.path),
      throwsA(isA<ChecksumMismatch>()),
    );
    expect(zip.existsSync(), isFalse);
    expect((await androidStatus(home)).image, isFalse);
  });

  test('an engine that is no app leaves the one before', () async {
    install();
    File('${temp.path}/x/readme').createSync(recursive: true);
    final zip = '${temp.path}/e.zip';
    await Process.run('/usr/bin/ditto', ['-c', '-k', '${temp.path}/x', zip]);
    await expectLater(
      installAndroidEngine(home, zip),
      throwsA(isA<IncompleteArchive>()),
    );
    expect((await androidStatus(home)).engine, androidEngine.version);
    expect(
      Directory('$home/android').listSync().map((e) => e.path.split('/').last),
      unorderedEquals(['engine', 'home']),
    );
  });

  test(
    'removing the engine keeps the games; everything leaves nothing',
    () async {
      install();
      final games = File(
        '$home/android/home/Library/Application Support/Avo/vm/userdata.img',
      )..createSync(recursive: true);
      await serve();
      await removeAndroid(home);
      expect(asked.map((a) => a['cmd']), contains('quit'));
      final status = await androidStatus(home);
      expect((status.engine, status.image), (null, false));
      expect(games.existsSync(), isTrue);
      await removeAndroid(home, everything: true);
      expect(Directory('$home/android').existsSync(), isFalse);
    },
  );

  test('the usage lists the verb, and a bad one is none', () {
    expect(bodegaUsage, contains('bodega android status'));
    for (final args in [
      <String>[],
      ['nope'],
      ['remove', '--every'],
      ['install'],
    ]) {
      expect(androidVerb(args, StringBuffer()), isNull);
    }
  });
}
