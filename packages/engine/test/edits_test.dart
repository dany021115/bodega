import 'dart:convert';
import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

import '_mac.dart';
import 'apps_test.dart' show pe;
import 'engine_test.dart' show fakeRuntime;

const _png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4];

void main() {
  useMac();
  late String tmp, home, dir;

  setUp(() {
    tmp = Directory.systemTemp
        .createTempSync('bodega-edits')
        .resolveSymbolicLinksSync();
    home = bodegaHome({'BODEGA_HOME': '$tmp/home'});
    dir = '$home/bottles/b';
  });
  tearDown(() => Directory(tmp).deleteSync(recursive: true));

  /// Two programs of the same name, as two installers are.
  List<String> twoSetups() {
    for (final game in ['One', 'Two']) {
      File('$dir/prefix/drive_c/$game/setup.exe').createSync(recursive: true);
      addApp(home, 'b', 'setup', '$game/setup.exe', args: ['-own']);
    }
    return [for (final app in bottleApps(home, 'b')) app.key];
  }

  Map<String, dynamic> stored() =>
      jsonDecode(File('$dir/apps.json').readAsStringSync())
          as Map<String, dynamic>;

  InstalledApp appOf(String key) =>
      bottleApps(home, 'b').singleWhere((app) => app.key == key);

  File picture(String name, [List<int> bytes = _png]) =>
      File('$tmp/$name')..writeAsBytesSync(bytes);

  group('AE1 the edit', () {
    test('is the app\'s own, not its file name\'s', () {
      final [one, two] = twoSetups();
      editApp(home, 'b', one, title: 'One', args: ['-x'], env: {'A': '1'});
      final edit = appEdit(home, 'b', one);
      expect(edit.title, 'One');
      expect(edit.args, ['-x']);
      expect(edit.env, {'A': '1'});
      final other = appEdit(home, 'b', two);
      expect(other.title, isNull);
      expect(other.args, isNull);
      expect(other.env, isEmpty);
    });

    test('keeps nothing that equals the app\'s own', () {
      final [one, _] = twoSetups();
      editApp(home, 'b', one, title: ' setup ', args: ['-own']);
      expect(stored(), isNot(contains('edits')));
      editApp(home, 'b', one, title: 'X', args: const [], env: {'A': '1'});
      expect(stored()['edits'], {
        one: {
          'title': 'X',
          'args': <String>[],
          'env': {'A': '1'},
        },
      });
      editApp(home, 'b', one, title: '  ', args: ['-own']);
      expect(stored(), isNot(contains('edits')));
    });

    test('survives every other write of apps.json', () {
      final [one, two] = twoSetups();
      editApp(home, 'b', one, title: 'One');
      setInLibrary(home, 'b', one, false);
      hideApp(home, 'b', two);
      File('$dir/prefix/drive_c/P/a.exe').createSync(recursive: true);
      addApp(home, 'b', 'A', 'P/a.exe');
      expect(appEdit(home, 'b', one).title, 'One');
    });

    test('keeps the picture when the rest changes', () {
      final [one, _] = twoSetups();
      setAppIcon(home, 'b', one, picture('a.png').path);
      editApp(home, 'b', one, title: 'One');
      expect(File(appIcon(home, appOf(one))!).readAsBytesSync(), _png);
      setAppIcon(home, 'b', one, null);
      expect(appEdit(home, 'b', one).title, 'One');
    });

    test('refuses an app the bottle does not have', () {
      twoSetups();
      expect(
        () => editApp(home, 'b', 'none.exe', title: 'X'),
        throwsA(isA<AppNotFound>()),
      );
      expect(
        () => setAppIcon(home, 'b', 'none.exe', picture('a.png').path),
        throwsA(isA<AppNotFound>()),
      );
    });

    test('damaged edits are CorruptData, as the rest of the file', () {
      twoSetups();
      final json = stored()
        ..['edits'] = {
          'x': {'env': 3},
        };
      File('$dir/apps.json').writeAsStringSync(jsonEncode(json));
      expect(() => bottleApps(home, 'b'), throwsA(isA<CorruptData>()));
    });
  });

  test('AE2 a new title does not lose the game\'s configuration', () {
    final fix = gameFixes().firstWhere((fix) => fix.exes.isEmpty);
    File('$dir/prefix/drive_c/P/a.exe').createSync(recursive: true);
    addApp(home, 'b', fix.title, 'P/a.exe');
    final key = bottleApps(home, 'b').single.key;
    editApp(home, 'b', key, title: 'Something else entirely');
    expect(gameFor(appOf(key))?.fix.title, fix.title);
  });

  group('AE4 arguments', () {
    test('replace those of a program', () {
      final [one, _] = twoSetups();
      editApp(home, 'b', one, args: ['-x']);
      expect(editedArgs(appOf(one), appEdit(home, 'b', one)), ['-x']);
      editApp(home, 'b', one, args: const []);
      expect(editedArgs(appOf(one), appEdit(home, 'b', one)), isEmpty);
    });

    test('are added to a Steam game\'s, which stay', () {
      const game = (
        bottle: 'b',
        key: 'steam:620',
        id: 'steam-game',
        title: 'Portal 2',
        exe: 'Program Files (x86)/Steam/steam.exe',
        args: ['-applaunch', '620'],
        inLibrary: true,
        hud: false,
      );
      const edit = (
        title: null,
        args: ['-novid'],
        env: <String, String>{},
        icon: null,
      );
      expect(editedArgs(game, edit), ['-applaunch', '620', '-novid']);
      expect(ownArgs(game), isEmpty);
    });
  });

  group('AE3 openApp', () {
    late String one, two;
    Map<String, String> lastEnv() => {
      for (final line in File('$dir/prefix/last-env').readAsLinesSync())
        line.split('=').first: line.split('=').skip(1).join('='),
    };

    setUp(() async {
      final (engine, hostlibs) = await fakeRuntime(tmp, 'engine');
      await installRuntime(home, engine, hostlibs);
      await createBottle(home, 'b');
      [one, two] = twoSetups();
    });

    test('sends the arguments and variables of that app only', () async {
      editApp(home, 'b', one, args: ['-x', 'two words'], env: {'ONLY': 'one'});
      final log = await openApp(home, 'b', key: one);
      await exitOf(log);
      expect(
        File(log).readAsStringSync(),
        contains(r'C:\one\setup.exe -x two words'.replaceFirst('one', 'One')),
      );
      expect(lastEnv()['ONLY'], 'one');

      final other = await openApp(home, 'b', key: two);
      await exitOf(other);
      expect(File(other).readAsStringSync(), contains(r'setup.exe -own'));
      expect(lastEnv(), isNot(contains('ONLY')));
    });

    test('over the program\'s variables, under this launch\'s', () async {
      File('$dir/prefix/drive_c/P/a.exe').createSync(recursive: true);
      addApp(home, 'b', 'A', 'P/a.exe', env: {'P': 'prog', 'Q': 'prog'});
      final key = bottleApps(home, 'b').last.key;
      editApp(home, 'b', key, env: {'P': 'edit', 'R': 'edit'});
      await exitOf(await openApp(home, 'b', key: key, env: {'R': 'run'}));
      expect(lastEnv()['Q'], 'prog');
      expect(lastEnv()['P'], 'edit');
      expect(lastEnv()['R'], 'run');
    });
  });

  group('AE5 the picture', () {
    late String one;
    setUp(() => one = twoSetups().first);

    test('is told by its bytes, not by its name', () {
      const kinds = {
        'png': _png,
        'jpg': [0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0, 0, 0, 0, 0],
        'gif': [0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0, 0, 0, 0, 0, 0],
        'webp': [
          0x52, 0x49, 0x46, 0x46, 9, 9, 9, 9, 0x57, 0x45, 0x42, 0x50, //
        ],
        'bmp': [0x42, 0x4D, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        'ico': [0, 0, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0],
      };
      for (final MapEntry(key: kind, value: bytes) in kinds.entries) {
        setAppIcon(home, 'b', one, picture('misnamed.txt', bytes).path);
        final path = appIcon(home, appOf(one))!;
        expect(path, endsWith('.$kind'));
        expect(File(path).readAsBytesSync(), bytes, reason: kind);
      }
    });

    test('can be a program\'s icon', () {
      final icon = [40, 0, 0, 0, 32, 0, 0, 0, 64, 0, 0, 0, 9, 9];
      setAppIcon(home, 'b', one, picture('game.exe', pe([(32, icon)])).path);
      final path = appIcon(home, appOf(one))!;
      expect(path, endsWith('.ico'));
      expect(File(path).readAsBytesSync().sublist(22), icon);
    });

    test('a new one has a new path, and the old copy goes', () {
      setAppIcon(home, 'b', one, picture('a.png').path);
      final first = appIcon(home, appOf(one))!;
      setAppIcon(home, 'b', one, picture('b.png', [..._png, 5]).path);
      final second = appIcon(home, appOf(one))!;
      expect(second, isNot(first));
      expect(File(first).existsSync(), isFalse);
      setAppIcon(home, 'b', one, null);
      expect(File(second).existsSync(), isFalse);
      expect(stored(), isNot(contains('edits')));
    });

    test('is a copy: the original may go', () {
      final source = picture('a.png');
      setAppIcon(home, 'b', one, source.path);
      source.deleteSync();
      expect(File(appIcon(home, appOf(one))!).readAsBytesSync(), _png);
    });

    test('what cannot be one is refused, and the old one stays', () {
      setAppIcon(home, 'b', one, picture('a.png').path);
      final kept = appIcon(home, appOf(one));
      final big = picture('big.png');
      big.openSync(mode: FileMode.append)
        ..truncateSync((16 << 20) + 1)
        ..closeSync();
      for (final bad in [
        picture('a.txt', utf8.encode('not a picture at all')),
        picture('short.png', _png.sublist(0, 4)),
        picture('none.exe', [0x4D, 0x5A, ...List.filled(80, 0)]),
        big,
      ]) {
        expect(
          () => setAppIcon(home, 'b', one, bad.path),
          throwsA(
            isA<BadChoice>().having((f) => f.kind, 'kind', ChoiceKind.icon),
          ),
          reason: bad.path,
        );
      }
      expect(
        () => setAppIcon(home, 'b', one, '$tmp/none.png'),
        throwsA(isA<MissingFile>()),
      );
      expect(appIcon(home, appOf(one)), kept);
      expect(File(kept!).existsSync(), isTrue);
    });

    test('a name in apps.json never reaches outside icons/', () {
      final outside = File('$dir/edit-secret.png')..writeAsBytesSync(_png);
      final json = stored()
        ..['edits'] = {
          one: {'icon': 'edit-/../../edit-secret.png'},
        };
      Directory('$dir/icons/edit-').createSync(recursive: true);
      File('$dir/apps.json').writeAsStringSync(jsonEncode(json));
      expect(appIcon(home, appOf(one)), isNot(contains('secret')));
      setAppIcon(home, 'b', one, null);
      expect(outside.existsSync(), isTrue);
    });
  });

  group('AE6', () {
    test('removing the app removes its edit and its picture', () {
      final [one, two] = twoSetups();
      editApp(home, 'b', one, title: 'One');
      setAppIcon(home, 'b', one, picture('a.png').path);
      editApp(home, 'b', two, title: 'Two');
      final icon = appIcon(home, appOf(one))!;
      hideApp(home, 'b', one);
      expect(File(icon).existsSync(), isFalse);
      expect((stored()['edits'] as Map).keys, [two]);
    });

    test('opening it with the Rosetta engine takes the edit along', () async {
      final (engine, hostlibs) = await fakeRuntime(tmp, 'engine');
      await installRuntime(home, engine, hostlibs);
      final exe = File('$tmp/Games/setup.exe')..createSync(recursive: true);
      Directory('$dir/prefix/drive_c').createSync(recursive: true);
      addApp(home, 'b', 'setup', exe.path);
      final key = bottleApps(home, 'b').single.key;
      editApp(home, 'b', key, title: 'My Game', args: ['-x'], env: {'A': '1'});
      setAppIcon(home, 'b', key, picture('a.png').path);

      final target = await openWithRosetta(home, 'b', key);

      expect(target.bottle, 'My-Game');
      final edit = appEdit(home, target.bottle, key);
      expect(edit.title, 'My Game');
      expect(edit.args, ['-x']);
      expect(edit.env, {'A': '1'});
      final moved = bottleApps(home, target.bottle).single;
      final icon = appIcon(home, moved)!;
      expect(icon, startsWith('$home/bottles/My-Game/icons/'));
      expect(File(icon).readAsBytesSync(), _png);
    });
  });
}
