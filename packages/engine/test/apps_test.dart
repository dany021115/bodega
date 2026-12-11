import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

import '_mac.dart';
import 'backends_test.dart' show fakePe;
import 'engine_test.dart' show fakeRuntime;

/// A `.lnk` with the shape of the real `Steam.lnk`: a local path in LinkInfo,
/// and its strings in UTF-16.
Uint8List lnk(
  String target, {
  String? workingDir,
  String? args,
  bool unicode = true,
  bool idList = false,
}) {
  final out = BytesBuilder();
  final header = ByteData(76)..setUint32(0, 0x4C, Endian.little);
  var flags = 0x02;
  if (idList) flags |= 0x01;
  if (unicode) flags |= 0x80;
  if (workingDir != null) flags |= 0x10;
  if (args != null) flags |= 0x20;
  header.setUint32(20, flags, Endian.little);
  out.add(header.buffer.asUint8List());
  if (idList) {
    final list = ByteData(2 + 6)..setUint16(0, 6, Endian.little);
    out.add(list.buffer.asUint8List());
  }
  final path = [...latin1.encode(target), 0];
  const infoHeader = 28;
  final info = ByteData(infoHeader)
    ..setUint32(0, infoHeader + path.length, Endian.little)
    ..setUint32(4, infoHeader, Endian.little)
    ..setUint32(16, infoHeader, Endian.little);
  out
    ..add(info.buffer.asUint8List())
    ..add(path);
  for (final text in [workingDir, args]) {
    if (text == null) continue;
    final units = unicode ? text.codeUnits : latin1.encode(text);
    final length = ByteData(2)..setUint16(0, text.length, Endian.little);
    out.add(length.buffer.asUint8List());
    if (unicode) {
      final wide = ByteData(units.length * 2);
      for (final (i, unit) in units.indexed) {
        wide.setUint16(i * 2, unit, Endian.little);
      }
      out.add(wide.buffer.asUint8List());
    } else {
      out.add(units);
    }
  }
  return out.toBytes();
}

/// A PE with these icons in its `.rsrc`: side, and the bytes of the image.
Uint8List pe(List<(int, List<int>)> icons) {
  const address = 0x1000, sectionAt = 64 + 24 + 40;
  final groupBytes = BytesBuilder()
    ..add(
      (ByteData(6)
            ..setUint16(2, 1, Endian.little)
            ..setUint16(4, icons.length, Endian.little))
          .buffer
          .asUint8List(),
    );
  for (final (i, (side, data)) in icons.indexed) {
    final row = ByteData(14)
      ..setUint8(0, side == 256 ? 0 : side)
      ..setUint8(1, side == 256 ? 0 : side)
      ..setUint32(8, data.length, Endian.little)
      ..setUint16(12, i + 1, Endian.little);
    groupBytes.add(row.buffer.asUint8List());
  }
  final g = groupBytes.toBytes();

  final images = <int>[for (final (_, data) in icons) ...data];

  // Root, icons by id, group by id, group's languages, and one language per
  // icon, in the tree a linker writes.
  final tree = BytesBuilder();
  void dir(List<(int, int)> rows) {
    final head = ByteData(16)..setUint16(14, rows.length, Endian.little);
    tree.add(head.buffer.asUint8List());
    for (final (id, to) in rows) {
      final row = ByteData(8)
        ..setUint32(0, id, Endian.little)
        ..setUint32(4, to, Endian.little);
      tree.add(row.buffer.asUint8List());
    }
  }

  const sub = 0x80000000;
  final rootSize = 16 + 8 * 2, iconsSize = 16 + 8 * icons.length;
  final groupSize = 16 + 8, groupLang = 16 + 8, langSize = 16 + 8;
  final atIcons = rootSize, atGroup = atIcons + iconsSize;
  final atGroupLang = atGroup + groupSize;
  final atLangs = atGroupLang + groupLang;
  final atData = atLangs + langSize * icons.length;
  final atGroupData = atData;
  final atIconData = atGroupData + 16;
  final dataStart = atIconData + 16 * icons.length;
  dir([(3, atIcons | sub), (14, atGroup | sub)]);
  dir([
    for (var i = 0; i < icons.length; i++)
      (i + 1, (atLangs + langSize * i) | sub),
  ]);
  dir([(1, atGroupLang | sub)]);
  dir([(1033, atGroupData)]);
  for (var i = 0; i < icons.length; i++) {
    dir([(1033, atIconData + 16 * i)]);
  }
  void entry(int at, int size) {
    final row = ByteData(16)
      ..setUint32(0, address + at, Endian.little)
      ..setUint32(4, size, Endian.little);
    tree.add(row.buffer.asUint8List());
  }

  final imageStart = dataStart + g.length;
  entry(dataStart, g.length);
  var running = imageStart;
  for (final (_, data) in icons) {
    entry(running, data.length);
    running += data.length;
  }
  tree
    ..add(g)
    ..add(images);
  final section = tree.toBytes();

  final out = BytesBuilder();
  final dos = ByteData(64)
    ..setUint8(0, 0x4D)
    ..setUint8(1, 0x5A)
    ..setUint32(60, 64, Endian.little);
  final head = ByteData(24)
    ..setUint8(0, 0x50)
    ..setUint8(1, 0x45)
    ..setUint16(6, 1, Endian.little);
  final row = ByteData(40);
  for (final (i, unit) in '.rsrc'.codeUnits.indexed) {
    row.setUint8(i, unit);
  }
  row
    ..setUint32(12, address, Endian.little)
    ..setUint32(16, section.length, Endian.little)
    ..setUint32(20, sectionAt, Endian.little);
  out
    ..add(dos.buffer.asUint8List())
    ..add(head.buffer.asUint8List())
    ..add(row.buffer.asUint8List())
    ..add(section);
  return out.toBytes();
}

/// What happens to the source while a bottle is copied: [during] runs once
/// the copy is made, as a launch from another window would do.
class _Busy extends TestMac {
  _Busy(this.during);

  final void Function(String from, String to) during;

  @override
  Future<void> cloneTree(String from, String to) async {
    await super.cloneTree(from, to);
    during(from, to);
  }
}

/// A disk that fills up while a bottle is copied: some of it is there.
class _FailingClone extends TestMac {
  @override
  Future<void> cloneTree(String from, String to) async {
    Directory('$to/prefix').createSync(recursive: true);
    throw const ProcessFailed('cp', 1, 'No space left on device');
  }
}

/// Runs [during] once `tar` has made its archive, as a bottle started
/// meanwhile would.
class _TarThen extends TestMac {
  _TarThen(this.script);

  final String script;

  @override
  String tool(String name) => name == 'tar' ? script : super.tool(name);
}

/// One entry of [tarball]: a file with [body], a folder, a link to [link], or
/// a hard link to [link] (type `1`).
typedef Entry = ({String name, String type, String link, String body});

Entry file(String name, [String body = '']) =>
    (name: name, type: '0', link: '', body: body);
Entry folder(String name) => (name: name, type: '5', link: '', body: '');
Entry symlink(String name, String to) =>
    (name: name, type: '2', link: to, body: '');
Entry hardlink(String name, String to) =>
    (name: name, type: '1', link: to, body: '');

/// A `.tar.gz` of [entries] written byte by byte, so that a test can make the
/// archives `tar` itself would not: a `..` path, an absolute one.
void tarball(String path, List<Entry> entries) {
  final out = BytesBuilder();
  List<int> field(String text, int size) =>
      utf8.encode(text).followedBy(List.filled(size, 0)).take(size).toList();
  for (final e in entries) {
    final body = utf8.encode(e.body);
    final header = Uint8List(512)
      ..setRange(0, 100, field(e.name, 100))
      ..setRange(100, 108, field('0000755', 8))
      ..setRange(108, 116, field('0000000', 8))
      ..setRange(116, 124, field('0000000', 8))
      ..setRange(
        124,
        136,
        field(body.length.toRadixString(8).padLeft(11, '0'), 12),
      )
      ..setRange(136, 148, field('00000000000', 12))
      ..setRange(148, 156, List.filled(8, 0x20))
      ..[156] = e.type.codeUnitAt(0)
      ..setRange(157, 257, field(e.link, 100))
      ..setRange(257, 265, field('ustar', 6) + field('00', 2));
    final sum = header.fold<int>(0, (a, b) => a + b);
    header.setRange(
      148,
      156,
      field('${sum.toRadixString(8).padLeft(6, '0')}\u0000 ', 8),
    );
    out.add(header);
    out.add(body);
    out.add(List.filled((512 - body.length % 512) % 512, 0));
  }
  out.add(List.filled(1024, 0));
  File(path).writeAsBytesSync(GZipCodec().encode(out.toBytes()));
}

void main() {
  useMac();
  late String tmp, home;

  setUp(() {
    tmp = Directory.systemTemp
        .createTempSync('bodega-apps')
        .resolveSymbolicLinksSync();
    home = bodegaHome({'BODEGA_HOME': '$tmp/home'});
  });

  tearDown(() => Directory(tmp).deleteSync(recursive: true));

  String bottle(String name) {
    final drive = '$home/bottles/$name/prefix/drive_c';
    Directory(drive).createSync(recursive: true);
    return drive;
  }

  File touch(String path) => File(path)..createSync(recursive: true);

  void legacy(String name, Map<String, Object> app) =>
      File('$home/bottles/$name/app.json').writeAsStringSync(jsonEncode(app));

  const steamApp = {
    'id': 'steam',
    'title': 'Steam',
    'exe': 'Program Files (x86)/Steam/steam.exe',
    'args': <String>[],
    'installedAt': '2026-11-03T19:30:01Z',
  };

  group('apps.json', () {
    test('a bottle from before lists its application', () {
      bottle('steam');
      legacy('steam', steamApp);
      final apps = bottleApps(home, 'steam');
      expect(apps.single.title, 'Steam');
      expect(apps.single.id, 'steam');
      expect(apps.single.key, 'program files (x86)/steam/steam.exe');
      expect(File('$home/bottles/steam/app.json').existsSync(), isTrue);
    });

    test('adding another keeps both, and app.json goes', () {
      final drive = bottle('steam');
      legacy('steam', steamApp);
      touch('$drive/Game/g.exe');
      addApp(home, 'steam', 'Game', 'Game/g.exe');
      expect(bottleApps(home, 'steam').map((a) => a.title), ['Steam', 'Game']);
      expect(File('$home/bottles/steam/app.json').existsSync(), isFalse);
      expect(File('$home/bottles/steam/apps.json').existsSync(), isTrue);
    });

    test('an ARM64 program is told apart from the rest (AA1)', () {
      final drive = bottle('arm');
      Directory('$drive/Games').createSync();
      fakePe('$drive/Games/arm.exe', 0xAA64, '');
      fakePe('$drive/Games/x64.exe', 0x8664, '');
      fakePe('$drive/Games/ec.exe', 0xA641, '');
      addApp(home, 'arm', 'Arm', 'Games/arm.exe');
      addApp(home, 'arm', 'X64', 'Games/x64.exe');
      addApp(home, 'arm', 'Ec', 'Games/ec.exe');
      final keys = {
        for (final app in bottleApps(home, 'arm')) app.title: app.key,
      };
      expect(arm64Apps(home, 'arm'), {keys['Arm'], keys['Ec']});
    });

    test('an app on a disk that is not plugged in is not ARM64', () {
      final drive = bottle('arm');
      Directory('$drive/Games').createSync();
      fakePe('$drive/Games/arm.exe', 0xAA64, '');
      addApp(home, 'arm', 'Arm', 'Games/arm.exe');
      final away = Directory.systemTemp.createTempSync('disk');
      fakePe('${away.path}/x.exe', 0xAA64, '');
      addApp(home, 'arm', 'Away', '${away.path}/x.exe');
      away.deleteSync(recursive: true);
      final keys = {
        for (final app in bottleApps(home, 'arm')) app.title: app.key,
      };
      expect(arm64Apps(home, 'arm'), {keys['Arm']});
    });

    test('a broken one is an error with its path', () {
      bottle('a');
      final store = '$home/bottles/a/apps.json';
      final corrupt = throwsA(
        isA<CorruptData>().having((f) => f.source, 'source', store),
      );
      File(store).writeAsStringSync('{broken');
      expect(() => bottleApps(home, 'a'), corrupt);
      File(store).writeAsStringSync('{"apps": [{}]}');
      expect(() => bottleApps(home, 'a'), corrupt);
    });
  });

  test('appKey', () {
    expect(appKey(r'C:\Program Files\X\A.EXE'), 'program files/x/a.exe');
    expect(appKey('Program Files/X/a.exe'), 'program files/x/a.exe');
    expect(appKey('/Users/q/Games/A.exe'), '/users/q/games/a.exe');
  });

  group('readLnk', () {
    Lnk? read(Uint8List bytes) {
      final file = File('$tmp/x.lnk')..writeAsBytesSync(bytes);
      return readLnk(file.path);
    }

    test('the shape of the real Steam.lnk', () {
      final link = read(
        lnk(
          r'C:\Program Files (x86)\Steam\steam.exe',
          workingDir: r'C:\Program Files (x86)\Steam',
          idList: true,
        ),
      )!;
      expect(link.target, r'C:\Program Files (x86)\Steam\steam.exe');
      expect(link.workingDir, r'C:\Program Files (x86)\Steam');
      expect(link.args, '');
    });

    test('arguments, in UTF-16 and in ANSI', () {
      expect(
        read(lnk(r'C:\a.exe', args: '-one "two three"'))!.args,
        '-one "two three"',
      );
      expect(
        read(lnk(r'C:\a.exe', args: '-one', unicode: false))!.args,
        '-one',
      );
    });

    test('anything else is null, not an error', () {
      final good = lnk(r'C:\a.exe', args: '-one');
      expect(read(Uint8List(0)), isNull);
      expect(
        read(
          Uint8List.fromList(utf8.encode('not a shortcut, and long enough')),
        ),
        isNull,
      );
      expect(read(good.sublist(0, 40)), isNull);
      expect(read(good.sublist(0, good.length - 3)), isNull);
      expect(readLnk('$tmp/missing.lnk'), isNull);
    });
  });

  group('bottleApps', () {
    void shortcut(String path, String target, {String? args}) =>
        touch(path).writeAsBytesSync(lnk(target, args: args));

    test('three shortcuts to one exe are one application', () {
      final drive = bottle('b');
      touch('$drive/Prog/a.exe');
      const target = r'C:\Prog\a.exe';
      shortcut('$drive/users/Public/Desktop/A.lnk', target);
      shortcut(
        '$drive/users/q/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/A/A.lnk',
        target,
      );
      shortcut(
        '$drive/ProgramData/Microsoft/Windows/Start Menu/Programs/A.lnk',
        target,
      );
      final app = bottleApps(home, 'b').single;
      expect(app.title, 'A');
      expect(app.id, 'detected');
      expect(app.exe, 'Prog/a.exe');
    });

    test('one to a registered exe does not repeat it, and that one wins', () {
      final drive = bottle('b');
      touch('$drive/Prog/a.exe');
      addApp(home, 'b', 'My name', 'Prog/a.exe');
      shortcut('$drive/users/Public/Desktop/Other name.lnk', r'C:\PROG\A.EXE');
      expect(bottleApps(home, 'b').single.title, 'My name');
    });

    test('registered first, then detected by title, with their arguments', () {
      final drive = bottle('b');
      for (final name in ['z', 'y', 'x']) {
        touch('$drive/Prog/$name.exe');
      }
      addApp(home, 'b', 'Zeta', 'Prog/z.exe');
      shortcut(
        '$drive/users/Public/Desktop/Beta.lnk',
        r'C:\Prog\y.exe',
        args: '-one "two three"',
      );
      shortcut('$drive/users/Public/Desktop/alpha.lnk', r'C:\Prog\x.exe');
      final apps = bottleApps(home, 'b');
      expect(apps.map((a) => a.title), ['Zeta', 'alpha', 'Beta']);
      expect(apps.last.args, ['-one', 'two three']);
    });

    test('what is not an application stays out', () {
      final drive = bottle('b');
      touch('$drive/Prog/unins000.exe');
      touch('$drive/Prog/Uninstall.exe');
      touch('$drive/Prog/manual.pdf');
      const desktop = 'users/Public/Desktop';
      shortcut('$drive/$desktop/Remove.lnk', r'C:\Prog\unins000.exe');
      shortcut('$drive/$desktop/Remove2.lnk', r'C:\Prog\Uninstall.exe');
      shortcut('$drive/$desktop/Manual.lnk', r'C:\Prog\manual.pdf');
      shortcut('$drive/$desktop/Gone.lnk', r'C:\Prog\deleted.exe');
      shortcut('$drive/$desktop/Outside.lnk', r'Z:\Users\q\a.exe');
      touch('$drive/$desktop/broken.lnk').writeAsStringSync('nothing');
      touch('$drive/$desktop/notes.txt');
      expect(bottleApps(home, 'b'), isEmpty);
    });

    test('links are not followed, as in a real bottle', () {
      final drive = bottle('b');
      touch('$drive/Prog/a.exe');
      // users/<user>/Documents and such point to the Mac's own folders.
      final mac = Directory('$tmp/mac')..createSync();
      shortcut('${mac.path}/Trap.lnk', r'C:\Prog\a.exe');
      Directory('$drive/users/q').createSync(recursive: true);
      Link('$drive/users/q/Desktop').createSync(mac.path);
      const programs = 'ProgramData/Microsoft/Windows/Start Menu/Programs';
      Directory('$drive/$programs').createSync(recursive: true);
      Link('$drive/$programs/link').createSync(mac.path);
      Link('$drive/users/other').createSync(mac.path);
      expect(bottleApps(home, 'b'), isEmpty);
    });

    test('a bottle without a prefix has none', () {
      Directory('$home/bottles/broken').createSync();
      expect(bottleApps(home, 'broken'), isEmpty);
    });
  });

  group('steam games', () {
    String manifest(String id, String name, int flags) =>
        '"AppState"\n{\n\t"appid"\t\t"$id"\n\t"name"\t\t"$name"\n'
        '\t"StateFlags"\t\t"$flags"\n\t"LauncherPath"\t\t"C:\\\\x"\n}\n';

    String steam(String name) {
      final drive = bottle(name);
      touch('$drive/Program Files (x86)/Steam/steam.exe');
      return '$drive/Program Files (x86)/Steam/steamapps';
    }

    test('an installed game shows; the redistributables do not', () {
      final apps = steam('s');
      touch('$apps/appmanifest_1625450.acf')
          .writeAsStringSync(manifest('1625450', 'Muck', 4));
      touch('$apps/appmanifest_228980.acf').writeAsStringSync(
        manifest('228980', 'Steamworks Common Redistributables', 4),
      );
      touch('$apps/libraryfolders.vdf').writeAsStringSync('"appid" "1"');
      final game = bottleApps(home, 's').single;
      expect(game.key, 'steam:1625450');
      expect(game.title, 'Muck');
      expect(game.exe, 'Program Files (x86)/Steam/steam.exe');
      expect(game.args, ['-applaunch', '1625450']);
    });

    test('one half installed does not show', () {
      final apps = steam('s');
      touch('$apps/appmanifest_1.acf')
          .writeAsStringSync(manifest('1', 'Halfway', 2));
      touch('$apps/appmanifest_2.acf')
          .writeAsStringSync(manifest('2', 'Updating', 6));
      touch('$apps/appmanifest_3.acf').writeAsStringSync('garbage');
      expect(bottleApps(home, 's').single.title, 'Updating');
    });

    String vdf(List<String> paths) => [
      '"libraryfolders"\n{',
      for (final (i, path) in paths.indexed)
        '\t"$i"\n\t{\n\t\t"path"\t\t"${path.replaceAll(r'\', r'\\')}"\n\t}',
      '}\n',
    ].join('\n');

    void install(String library, String id, String name) =>
        touch('$library/steamapps/appmanifest_$id.acf')
            .writeAsStringSync(manifest(id, name, 4));

    void drive(String bottle, String letter, String target) =>
        Link('$home/bottles/$bottle/prefix/dosdevices/$letter:')
            .createSync(target, recursive: true);

    test('games in the libraries Steam lists show too', () {
      final apps = steam('s');
      touch('$apps/libraryfolders.vdf').writeAsStringSync(
        vdf([
          r'C:\Program Files (x86)\Steam',
          r'D:\SteamLibrary',
          r'e:\games',
          r'C:\Second',
        ]),
      );
      drive('s', 'd', '$tmp/disk');
      // A relative target, as `c:` has.
      drive('s', 'e', '../drive_c/mapped');
      final c = '$home/bottles/s/prefix/drive_c';
      install('$c/Program Files (x86)/Steam', '1', 'Inside');
      install('$tmp/disk/steamlibrary', '2', 'On the disk');
      install('$c/mapped/games', '3', 'Mapped');
      install('$c/Second', '4', 'Second on C');
      // The same game twice shows once.
      install('$c/Second', '2', 'On the disk');

      expect(bottleApps(home, 's').map((app) => app.title), [
        'Inside',
        'Mapped',
        'On the disk',
        'Second on C',
      ]);
    });

    test('a library on z:, which is the whole disk', () {
      final apps = steam('s');
      final path = 'Z:${'$tmp/zlib'.replaceAll('/', r'\')}';
      touch('$apps/libraryfolders.vdf').writeAsStringSync(vdf([path]));
      drive('s', 'z', '/');
      install('$tmp/zlib', '5', 'On z');
      expect(bottleApps(home, 's').single.title, 'On z');
    });

    test('a library that is not there adds nothing', () {
      final apps = steam('s');
      touch('$apps/libraryfolders.vdf').writeAsStringSync(
        vdf([r'D:\SteamLibrary', r'E:\gone', 'nonsense', r'C:\nothing']),
      );
      drive('s', 'e', '$tmp/disk');
      expect(bottleApps(home, 's'), isEmpty);
    });

    test('a linked manifest in a library is not read', () {
      final apps = steam('s');
      touch('$apps/libraryfolders.vdf')
          .writeAsStringSync(vdf([r'D:\lib']));
      drive('s', 'd', '$tmp/disk');
      touch('$tmp/elsewhere.acf').writeAsStringSync(manifest('9', 'No', 4));
      Directory('$tmp/disk/lib/steamapps').createSync(recursive: true);
      Link('$tmp/disk/lib/steamapps/appmanifest_9.acf')
          .createSync('$tmp/elsewhere.acf');
      expect(bottleApps(home, 's'), isEmpty);
    });

    test('without Steam there are none', () {
      final drive = bottle('s');
      touch('$drive/Program Files (x86)/Steam/steamapps/appmanifest_1.acf')
          .writeAsStringSync(manifest('1', 'X', 4));
      expect(bottleApps(home, 's'), isEmpty);
    });
  });

  group('with a runtime', () {
    setUp(() async {
      final (engine, hostlibs) = await fakeRuntime(tmp, 'engine');
      await installRuntime(home, engine, hostlibs);
    });

    test('addApp admits several, and refuses the same exe', () async {
      await createBottle(home, 'b');
      final drive = '$home/bottles/b/prefix/drive_c';
      touch('$drive/P/a.exe');
      touch('$drive/P/b.exe');
      addApp(home, 'b', 'A', 'P/a.exe');
      addApp(home, 'b', 'B', 'P/b.exe');
      expect(bottleApps(home, 'b').map((a) => a.title), ['A', 'B']);
      expect(
        () => addApp(home, 'b', 'Another', 'p/A.EXE'),
        throwsA(isA<AppAlreadyAdded>().having((f) => f.bottle, 'bottle', 'b')),
      );
      expect(
        () => addApp(home, 'b', 'Nothing', 'P/c.exe'),
        throwsA(
          isA<MissingFile>().having((f) => f.path, 'path', '$drive/P/c.exe'),
        ),
      );
    });

    test('openApp opens the one asked, and by default the first', () async {
      await createBottle(home, 'b');
      final drive = '$home/bottles/b/prefix/drive_c';
      touch('$drive/P/a.exe');
      touch('$drive/P/b.exe');
      addApp(home, 'b', 'A', 'P/a.exe');
      addApp(home, 'b', 'B', 'P/b.exe');

      final first = await openApp(home, 'b');
      await exitOf(first);
      expect(File(first).readAsStringSync(), contains(r'C:\P\a.exe'));

      final second = await openApp(home, 'b', key: 'p/b.exe');
      await exitOf(second);
      expect(File(second).readAsStringSync(), contains(r'C:\P\b.exe'));

      await expectLater(
        openApp(home, 'b', key: 'p/c.exe'),
        throwsA(
          isA<AppNotFound>()
              .having((f) => f.bottle, 'bottle', 'b')
              .having((f) => f.key, 'key', 'p/c.exe'),
        ),
      );
    });

    test('openApp on a Steam game passes through Steam', () async {
      await createBottle(home, 'b');
      final drive = '$home/bottles/b/prefix/drive_c';
      touch('$drive/Program Files (x86)/Steam/steam.exe');
      touch('$drive/Program Files (x86)/Steam/steamapps/appmanifest_9.acf')
          .writeAsStringSync('"appid" "9"\n"name" "Game"\n"StateFlags" "4"');
      final log = await openApp(home, 'b', key: 'steam:9');
      await exitOf(log);
      final text = File(log).readAsStringSync();
      expect(text, contains(r'Steam\steam.exe'));
      expect(text, contains('-applaunch'));
      expect(text, contains('9'));
    });

    test('a bottle from before still opens the same, with no key', () async {
      await createBottle(home, 'steam');
      touch(
        '$home/bottles/steam/prefix/drive_c/Program Files (x86)/Steam/steam.exe',
      );
      legacy('steam', steamApp);
      final log = await openApp(home, 'steam');
      await exitOf(log);
      expect(File(log).readAsStringSync(), contains(r'Steam\steam.exe'));
    });

    group('gamepads', () {
      List<String> regLogs(String name) => [
        for (final log in bottleLogs(home, name))
          if (log.name.endsWith('-pads.log')) log.path,
      ];

      test('a new bottle takes them straight from macOS', () async {
        await createBottle(home, 'b');
        final logs = regLogs('b');
        expect(logs, hasLength(2));
        final text = logs.map((log) => File(log).readAsStringSync()).join();
        expect(
          text,
          contains(r'HKLM\System\CurrentControlSet\Services\WineBus'),
        );
        expect(text, contains('Enable SDL'));
        expect(text, contains('DisableInput'));
        expect(bottleSettings(home, 'b').gamepads, 1);
      });

      test('a bottle from before gets it once, on its next launch', () async {
        await createBottle(home, 'b');
        File('$home/bottles/b/settings.json').deleteSync();
        for (final log in regLogs('b')) {
          File(log).deleteSync();
        }
        touch('$home/bottles/b/prefix/drive_c/P/a.exe');
        addApp(home, 'b', 'A', 'P/a.exe');

        await exitOf(await openApp(home, 'b'));
        expect(regLogs('b'), hasLength(2));
        await exitOf(await runInBottle(home, 'b', 'cmd', ['/c', 'exit']));
        await exitOf(await openApp(home, 'b'));
        expect(regLogs('b'), hasLength(2));
      });

      test('with SDL2 in the runtime, the bottle goes back to SDL', () async {
        await createBottle(home, 'b');
        expect(bottleSettings(home, 'b').gamepads, 1);
        final sdl = File(
          '$home/runtimes/current/engine/lib/wine/x86_64-unix/'
          'libSDL2-2.0.0.dylib',
        )..createSync(recursive: true);
        expect(hasSdl(home), isTrue);

        await exitOf(await runInBottle(home, 'b', 'cmd', ['/c', 'exit']));
        final reg = File('$home/bottles/b/prefix/reg.log')
            .readAsLinesSync()
            .where((l) => l.contains('WineBus'))
            .toList();
        expect(reg.skip(2), [
          allOf(contains('Enable SDL'), endsWith('/d 1 /f')),
          allOf(contains('DisableInput'), endsWith('/d 0 /f')),
        ]);
        expect(bottleSettings(home, 'b').gamepads, 2);

        // Once is enough; and without SDL it goes back to the raw way.
        await exitOf(await runInBottle(home, 'b', 'cmd', ['/c', 'exit']));
        expect(regLogs('b'), hasLength(4));
        sdl.deleteSync();
        await exitOf(await runInBottle(home, 'b', 'cmd', ['/c', 'exit']));
        expect(bottleSettings(home, 'b').gamepads, 1);
      });

      test('the bottle keeps it when other settings change', () async {
        await createBottle(home, 'b');
        setBackend(home, 'b', 'wine');
        await setSync(home, 'b', 'none');
        expect(bottleSettings(home, 'b').gamepads, 1);
      });
    });

    test('an empty bottle says what to do', () async {
      await createBottle(home, 'b');
      await expectLater(
        openApp(home, 'b'),
        throwsA(
          isA<AppNotFound>()
              .having((f) => f.bottle, 'bottle', 'b')
              .having((f) => f.key, 'key', isNull),
        ),
      );
    });
  });

  group('hideApp', () {
    test('a detected one stays hidden, and adding it shows it again', () {
      final drive = bottle('b');
      touch('$drive/P/a.exe');
      touch('$drive/users/Public/Desktop/A.lnk')
          .writeAsBytesSync(lnk(r'C:\P\a.exe'));
      hideApp(home, 'b', 'p/a.exe');
      expect(bottleApps(home, 'b'), isEmpty);
      hideApp(home, 'b', 'p/a.exe');
      expect(
        jsonDecode(
          File('$home/bottles/b/apps.json').readAsStringSync(),
        )['hidden'],
        ['p/a.exe'],
      );
      addApp(home, 'b', 'A', 'P/a.exe');
      expect(bottleApps(home, 'b').single.id, 'custom');
    });

    test('a registered one does not come back through its shortcut', () {
      final drive = bottle('b');
      touch('$drive/P/a.exe');
      touch('$drive/users/Public/Desktop/A.lnk')
          .writeAsBytesSync(lnk(r'C:\P\a.exe'));
      addApp(home, 'b', 'A', 'P/a.exe');
      hideApp(home, 'b', 'p/a.exe');
      expect(bottleApps(home, 'b'), isEmpty);
    });

    test('a Steam game too', () {
      final drive = bottle('b');
      touch('$drive/Program Files (x86)/Steam/steam.exe');
      touch('$drive/Program Files (x86)/Steam/steamapps/appmanifest_9.acf')
          .writeAsStringSync('"appid" "9"\n"name" "J"\n"StateFlags" "4"');
      expect(bottleApps(home, 'b').single.key, 'steam:9');
      hideApp(home, 'b', 'steam:9');
      expect(bottleApps(home, 'b'), isEmpty);
    });
  });

  group('setInLibrary', () {
    test('every app is in the library until it is taken out', () {
      final drive = bottle('b');
      touch('$drive/P/a.exe');
      addApp(home, 'b', 'A', 'P/a.exe');
      expect(bottleApps(home, 'b').single.inLibrary, isTrue);

      setInLibrary(home, 'b', 'p/a.exe', false);
      expect(bottleApps(home, 'b').single.inLibrary, isFalse);
      expect(
        jsonDecode(
          File('$home/bottles/b/apps.json').readAsStringSync(),
        )['offLibrary'],
        ['p/a.exe'],
      );

      setInLibrary(home, 'b', 'p/a.exe', true);
      expect(bottleApps(home, 'b').single.inLibrary, isTrue);
      expect(
        jsonDecode(
          File('$home/bottles/b/apps.json').readAsStringSync(),
        )['offLibrary'],
        isEmpty,
      );
    });

    test('a detected one can be taken out too', () {
      final drive = bottle('b');
      touch('$drive/P/a.exe');
      touch('$drive/users/Public/Desktop/A.lnk')
          .writeAsBytesSync(lnk(r'C:\P\a.exe'));
      setInLibrary(home, 'b', 'p/a.exe', false);
      expect(bottleApps(home, 'b').single.inLibrary, isFalse);
    });

    test('a bottle from before apps.json reads as all in', () {
      bottle('steam');
      legacy('steam', steamApp);
      expect(bottleApps(home, 'steam').single.inLibrary, isTrue);

      setInLibrary(home, 'steam', 'program files (x86)/steam/steam.exe', false);
      expect(bottleApps(home, 'steam').single.inLibrary, isFalse);
      expect(File('$home/bottles/steam/app.json').existsSync(), isFalse);
    });

    test('an app the bottle does not have is an error', () {
      bottle('b');
      expect(
        () => setInLibrary(home, 'b', 'p/none.exe', false),
        throwsA(isA<AppNotFound>().having((f) => f.key, 'key', 'p/none.exe')),
      );
    });

    test('hideApp takes the app out of the off list', () {
      final drive = bottle('b');
      touch('$drive/P/a.exe');
      addApp(home, 'b', 'A', 'P/a.exe');
      setInLibrary(home, 'b', 'p/a.exe', false);
      hideApp(home, 'b', 'p/a.exe');
      expect(
        jsonDecode(
          File('$home/bottles/b/apps.json').readAsStringSync(),
        )['offLibrary'],
        isEmpty,
      );
    });
  });

  group('setAppHud', () {
    test('an app has no HUD until it is turned on', () {
      final drive = bottle('b');
      touch('$drive/P/a.exe');
      addApp(home, 'b', 'A', 'P/a.exe');
      expect(bottleApps(home, 'b').single.hud, isFalse);
    });

    test('on and off are kept in the bottle settings', () {
      final drive = bottle('b');
      touch('$drive/P/a.exe');
      addApp(home, 'b', 'A', 'P/a.exe');
      setAppHud(home, 'b', 'p/a.exe', true);
      expect(bottleApps(home, 'b').single.hud, isTrue);
      expect(
        jsonDecode(
          File('$home/bottles/b/settings.json').readAsStringSync(),
        )['programs'],
        {
          'a.exe': {'hud': true},
        },
      );

      setAppHud(home, 'b', 'p/a.exe', false);
      expect(bottleApps(home, 'b').single.hud, isFalse);
    });

    test('a detected app keeps it too', () {
      final drive = bottle('b');
      touch('$drive/P/a.exe');
      touch('$drive/users/Public/Desktop/A.lnk')
          .writeAsBytesSync(lnk(r'C:\P\a.exe'));
      setAppHud(home, 'b', 'p/a.exe', true);
      expect(bottleApps(home, 'b').single.hud, isTrue);
    });

    test('an app the bottle does not have is an error', () {
      bottle('b');
      expect(
        () => setAppHud(home, 'b', 'p/none.exe', true),
        throwsA(isA<AppNotFound>().having((f) => f.key, 'key', 'p/none.exe')),
      );
    });

    group('a launch', () {
      setUp(() async {
        final (engine, hostlibs) = await fakeRuntime(tmp, 'engine');
        await installRuntime(home, engine, hostlibs);
      });

      test('gets the HUD its program has, and not once it is off', () async {
        await createBottle(home, 'b');
        touch('$home/bottles/b/prefix/drive_c/P/a.exe');
        addApp(home, 'b', 'A', 'P/a.exe');
        final env = File('$home/bottles/b/prefix/last-env');

        setAppHud(home, 'b', 'p/a.exe', true);
        await exitOf(await openApp(home, 'b'));
        expect(env.readAsStringSync(), contains('MTL_HUD_ENABLED=1'));

        setAppHud(home, 'b', 'p/a.exe', false);
        await exitOf(await openApp(home, 'b'));
        expect(env.readAsStringSync(), isNot(contains('MTL_HUD_ENABLED')));
      });
    });
  });

  group('renameBottle', () {
    setUp(() async {
      final (engine, hostlibs) = await fakeRuntime(tmp, 'engine');
      await installRuntime(home, engine, hostlibs);
      await createBottle(home, 'b');
    });

    test('moves the folder, and a z: link stays a link', () async {
      final dosdevices = '$home/bottles/b/prefix/dosdevices';
      Directory(dosdevices).createSync();
      Link('$dosdevices/z:').createSync('/');
      await renameBottle(home, 'b', 'c');
      expect(Directory('$home/bottles/b').existsSync(), isFalse);
      expect(File('$home/bottles/c/prefix/system.reg').existsSync(), isTrue);
      final z = '$home/bottles/c/prefix/dosdevices/z:';
      expect(
        FileSystemEntity.typeSync(z, followLinks: false),
        FileSystemEntityType.link,
      );
      expect(Link(z).targetSync(), '/');
    });

    test(
      'refuses a name that exists, an invalid one or a missing bottle',
      () async {
        await createBottle(home, 'c');
        await expectLater(
          renameBottle(home, 'b', 'c'),
          throwsA(isA<BottleExists>().having((f) => f.bottle, 'bottle', 'c')),
        );
        await expectLater(
          renameBottle(home, 'b', 'a b'),
          throwsA(isA<BadBottleName>().having((f) => f.name, 'name', 'a b')),
        );
        await expectLater(
          renameBottle(home, 'none', 'x'),
          throwsA(
            isA<BottleNotFound>().having((f) => f.bottle, 'bottle', 'none'),
          ),
        );
        expect(Directory('$home/bottles/b').existsSync(), isTrue);
      },
    );

    test('refuses an open bottle, and leaves it where it is', () async {
      final hang = File('$home/bottles/b/prefix/hang')..writeAsStringSync('');
      await expectLater(
        renameBottle(home, 'b', 'c'),
        throwsA(isA<BottleOpen>().having((f) => f.bottle, 'bottle', 'b')),
      );
      hang.deleteSync();
      expect(Directory('$home/bottles/b').existsSync(), isTrue);
    });
  });

  group('duplicateBottle', () {
    late String dosdevices;

    setUp(() async {
      final (engine, hostlibs) = await fakeRuntime(tmp, 'engine');
      await installRuntime(home, engine, hostlibs);
      await createBottle(home, 'b');
      dosdevices = '$home/bottles/b/prefix/dosdevices';
      Directory(dosdevices).createSync();
      Link('$dosdevices/z:').createSync('/');
      File('$home/bottles/b/settings.json')
          .writeAsStringSync('{"sync":"msync"}');
    });

    String linkOf(String path) => Link(path).targetSync();

    test('copies the bottle, links stay links, the copy is its own', () async {
      await duplicateBottle(home, 'b', 'c');
      final z = '$home/bottles/c/prefix/dosdevices/z:';
      expect(
        FileSystemEntity.typeSync(z, followLinks: false),
        FileSystemEntityType.link,
      );
      expect(linkOf(z), '/');
      expect(File('$home/bottles/c/prefix/system.reg').existsSync(), isTrue);
      expect(bottleSettings(home, 'c').sync, 'msync');
      // Neither side sees the other's changes.
      File('$home/bottles/c/prefix/only-c').writeAsStringSync('');
      File('$home/bottles/b/prefix/only-b').writeAsStringSync('');
      expect(File('$home/bottles/b/prefix/only-c').existsSync(), isFalse);
      expect(File('$home/bottles/c/prefix/only-b').existsSync(), isFalse);
      expect(Directory('$home/bottles/b').existsSync(), isTrue);
      expect([for (final b in listBottles(home)) b.name], ['b', 'c']);
    });

    test("the copy has none of the source's run logs", () async {
      String name(FileSystemEntity e) => e.path.split('/').last;
      final logs = Directory('$home/bottles/b/logs');
      final source = [for (final e in logs.listSync()) name(e)];
      expect(source, isNotEmpty);
      await duplicateBottle(home, 'b', 'c');
      final copy = [
        for (final e in Directory('$home/bottles/c/logs').listSync()) name(e),
      ];
      expect(copy.toSet().intersection(source.toSet()), isEmpty);
      expect([for (final e in logs.listSync()) name(e)], source);
    });

    test('refuses an open bottle, and touches nothing', () async {
      final hang = File('$home/bottles/b/prefix/hang')..writeAsStringSync('');
      await expectLater(
        duplicateBottle(home, 'b', 'c'),
        throwsA(isA<BottleOpen>().having((f) => f.bottle, 'bottle', 'b')),
      );
      expect(hang.existsSync(), isTrue);
      expect([for (final b in listBottles(home)) b.name], ['b']);
      expect(Directory('$home/bottles').listSync(), hasLength(1));
    });

    test('with stop it closes the bottle first', () async {
      File('$home/bottles/b/prefix/hang').writeAsStringSync('');
      await duplicateBottle(home, 'b', 'c', stop: true);
      expect(File('$home/bottles/b/prefix/hang').existsSync(), isFalse);
      expect([for (final b in listBottles(home)) b.name], ['b', 'c']);
    });

    test(
      'refuses a name that exists, an invalid one or a missing bottle, and touches nothing',
      () async {
        await createBottle(home, 'c');
        await expectLater(
          duplicateBottle(home, 'b', 'c'),
          throwsA(isA<BottleExists>().having((f) => f.bottle, 'bottle', 'c')),
        );
        await expectLater(
          duplicateBottle(home, 'b', 'a b'),
          throwsA(isA<BadBottleName>().having((f) => f.name, 'name', 'a b')),
        );
        await expectLater(
          duplicateBottle(home, 'none', 'x'),
          throwsA(
            isA<BottleNotFound>().having((f) => f.bottle, 'bottle', 'none'),
          ),
        );
      },
    );

    test('two copies at once do not share a folder', () async {
      await Future.wait([
        duplicateBottle(home, 'b', 'c'),
        duplicateBottle(home, 'b', 'd'),
      ]);
      expect([for (final b in listBottles(home)) b.name], ['b', 'c', 'd']);
      for (final name in ['c', 'd']) {
        expect(
          File('$home/bottles/$name/prefix/system.reg').existsSync(),
          isTrue,
        );
      }
      expect(
        Directory('$home/bottles').listSync().map((e) => e.path.split('/').last),
        isNot(contains(startsWith('.'))),
      );
    });

    test('a bottle folder that is a link is refused, and its logs stay', () async {
      final real = Directory('$tmp/elsewhere')..createSync();
      Directory('$home/bottles/b').renameSync('${real.path}/b');
      Link('$home/bottles/b').createSync('${real.path}/b');
      final logs = Directory('${real.path}/b/logs').listSync().length;
      await expectLater(
        duplicateBottle(home, 'b', 'c'),
        throwsA(isA<UnexpectedLink>()),
      );
      expect(Directory('${real.path}/b/logs').listSync(), hasLength(logs));
      expect(Directory('$home/bottles/c').existsSync(), isFalse);
    });

    test('a bottle started during the copy throws the copy away', () async {
      hostPlatform = _Busy(
        (from, to) => File('$from/prefix/hang').writeAsStringSync(''),
      );
      await expectLater(
        duplicateBottle(home, 'b', 'c'),
        throwsA(isA<BottleOpen>()),
      );
      File('$home/bottles/b/prefix/hang').deleteSync();
      expect(Directory('$home/bottles').listSync(), hasLength(1));
    });

    test('a registry Wine saved during the copy throws it away', () async {
      hostPlatform = _Busy(
        (from, to) => File('$from/prefix/system.reg')
            .setLastModifiedSync(DateTime.now().add(const Duration(hours: 1))),
      );
      await expectLater(
        duplicateBottle(home, 'b', 'c'),
        throwsA(isA<BottleOpen>()),
      );
      expect(Directory('$home/bottles').listSync(), hasLength(1));
    });

    test('a name taken during the copy is a clear error', () async {
      hostPlatform = _Busy(
        (from, to) => Directory('$home/bottles/c').createSync(),
      );
      await expectLater(
        duplicateBottle(home, 'b', 'c'),
        throwsA(isA<BottleExists>().having((f) => f.bottle, 'bottle', 'c')),
      );
      expect(Directory('$home/bottles').listSync(), hasLength(2));
    });

    test('a copy that fails leaves nothing behind', () async {
      hostPlatform = _FailingClone();
      await expectLater(
        duplicateBottle(home, 'b', 'c'),
        throwsA(isA<ProcessFailed>()),
      );
      expect(
        Directory('$home/bottles').listSync().map((e) => e.path.split('/').last),
        ['b'],
      );
    });

    test('a copy cut short is cleaned a day later, and is not listed', () async {
      final old = Directory('$home/bottles/.tmp-duplicate-old/bottle/prefix')
        ..createSync(recursive: true);
      Process.runSync('touch', [
        '-t',
        '202001010000',
        '$home/bottles/.tmp-duplicate-old',
      ]);
      // One that is being made now stays: another copy may be writing to it.
      Directory('$home/bottles/.tmp-duplicate-now').createSync();
      expect([for (final b in listBottles(home)) b.name], ['b']);
      await duplicateBottle(home, 'b', 'c');
      expect(old.existsSync(), isFalse);
      expect(Directory('$home/bottles/.tmp-duplicate-now').existsSync(), isTrue);
    });

    test('the usage lists the verb', () {
      expect(bodegaUsage, contains('bodega duplicate <bottle> <new-name>'));
    });
  });

  group('exportBottle and importBottle', () {
    late String archive;

    List<String> bottlesDir() => [
      for (final e in Directory('$home/bottles').listSync())
        e.path.split('/').last,
    ]..sort();

    setUp(() async {
      final (engine, hostlibs) = await fakeRuntime(tmp, 'engine');
      await installRuntime(home, engine, hostlibs);
      await createBottle(home, 'b');
      final dosdevices = '$home/bottles/b/prefix/dosdevices';
      Directory(dosdevices).createSync();
      Link('$dosdevices/z:').createSync('/');
      File('$home/bottles/b/settings.json')
          .writeAsStringSync('{"sync":"msync"}');
      File('$home/bottles/b/icons/edit-1.png')
        ..parent.createSync()
        ..writeAsStringSync('png');
      archive = '$tmp/b.tar.gz';
    });

    Future<List<String>> listing(String file) async => (await Process.run(
      '/usr/bin/tar',
      ['-tzf', file],
    )).stdout.toString().trim().split('\n');

    test(
      'a round trip keeps z:, the settings and the icons, not the logs',
      () async {
        File('$home/bottles/b/logs/old.log').writeAsStringSync('log');
        await exportBottle(home, 'b', archive);
        expect(await listing(archive), isNot(contains(startsWith('b/logs/'))));

        final other = bodegaHome({'BODEGA_HOME': '$tmp/other'});
        expect(await importBottle(other, archive), 'b');
        final z = '$other/bottles/b/prefix/dosdevices/z:';
        expect(
          FileSystemEntity.typeSync(z, followLinks: false),
          FileSystemEntityType.link,
        );
        expect(Link(z).targetSync(), '/');
        expect(bottleSettings(other, 'b').sync, 'msync');
        expect(
          File('$other/bottles/b/icons/edit-1.png').readAsStringSync(),
          'png',
        );
        expect(Directory('$other/bottles/b/logs').listSync().isEmpty, isTrue);
        expect([for (final b in listBottles(other)) b.name], ['b']);
        expect(
          Directory('$other/bottles')
              .listSync()
              .map((e) => e.path.split('/').last),
          ['b'],
        );
      },
    );

    test('a name that is taken gets -2, then -3', () async {
      await exportBottle(home, 'b', archive);
      expect(await importBottle(home, archive), 'b-2');
      expect(await importBottle(home, archive), 'b-3');
      expect([for (final b in listBottles(home)) b.name], ['b', 'b-2', 'b-3']);
    });

    test('a long name keeps room for its number', () async {
      final long = 'a' * 64;
      tarball(archive, [folder('$long/'), folder('$long/prefix/')]);
      expect(await importBottle(home, archive), long);
      final second = await importBottle(home, archive);
      expect(second, '${'a' * 62}-2');
      expect(second.length, 64);
    });

    test('export refuses an open bottle, and with stop it closes it', () async {
      final hang = File('$home/bottles/b/prefix/hang')..writeAsStringSync('');
      await expectLater(
        exportBottle(home, 'b', archive),
        throwsA(isA<BottleOpen>()),
      );
      expect(hang.existsSync(), isTrue);
      expect(File(archive).existsSync(), isFalse);
      await exportBottle(home, 'b', archive, stop: true);
      expect(hang.existsSync(), isFalse);
      expect(File(archive).existsSync(), isTrue);
    });

    test(
      'export of a missing bottle or into a missing folder leaves nothing',
      () async {
        await expectLater(
          exportBottle(home, 'none', archive),
          throwsA(isA<BottleNotFound>()),
        );
        await expectLater(
          exportBottle(home, 'b', '$tmp/nowhere/b.tar.gz'),
          throwsA(isA<MissingFile>()),
        );
        expect(
          Directory(tmp).listSync().map((e) => e.path.split('/').last),
          isNot(contains(endsWith('.part'))),
        );
      },
    );

    test(
      'export replaces a file that was there, whole or not at all',
      () async {
        File(archive).writeAsStringSync('old');
        await exportBottle(home, 'b', archive);
        expect(await listing(archive), contains('b/prefix/'));
        // A bottle that is a link is refused, and the old file stays.
        Link('$home/bottles/l').createSync('$home/bottles/b');
        File(archive).writeAsStringSync('old');
        await expectLater(
          exportBottle(home, 'l', archive),
          throwsA(isA<UnexpectedLink>()),
        );
        expect(File(archive).readAsStringSync(), 'old');
      },
    );

    test(
      'a bottle started while it is archived throws the archive away',
      () async {
        final script = File('$tmp/tar-then-start')
          ..writeAsStringSync(
            '#!/bin/sh\n/usr/bin/tar "\$@"\nstatus=\$?\n'
            'touch "$home/bottles/b/prefix/hang"\nexit \$status\n',
          );
        await Process.run('/bin/chmod', ['+x', script.path]);
        hostPlatform = _TarThen(script.path);
        await expectLater(
          exportBottle(home, 'b', archive),
          throwsA(isA<BottleOpen>()),
        );
        expect(
          Directory(tmp).listSync().map((e) => e.path.split('/').last),
          isNot(anyOf(contains('b.tar.gz'), contains(endsWith('.part')))),
        );
      },
    );

    group('import refuses what is not safe, and leaves nothing', () {
      final bad = <String, List<Entry>>{
        'two folders': [
          folder('a/'),
          folder('a/prefix/'),
          folder('c/'),
          folder('c/prefix/'),
        ],
        'a path with ..': [
          folder('a/'),
          folder('a/prefix/'),
          file('a/../../escape', 'x'),
        ],
        'an absolute path': [
          folder('a/'),
          folder('a/prefix/'),
          file('/tmp/escape', 'x'),
        ],
        'a hard link': [
          folder('a/'),
          folder('a/prefix/'),
          hardlink('a/prefix/h', '/etc/hosts'),
        ],
        'something under one of its own links': [
          folder('a/'),
          folder('a/prefix/'),
          symlink('a/prefix/out', '/tmp'),
          file('a/prefix/out/escape', 'x'),
        ],
        'a link as its folder': [symlink('a', '/tmp'), file('a/prefix/x', 'x')],
        'an empty archive': [],
      };
      for (final MapEntry(key: why, value: entries) in bad.entries) {
        test(why, () async {
          tarball(archive, entries);
          final before = bottlesDir();
          await expectLater(
            importBottle(home, archive),
            throwsA(isA<BadBottleArchive>()),
          );
          expect(bottlesDir(), before);
          expect(File('/tmp/escape').existsSync(), isFalse);
        });
      }

      // The Mac's disk ignores case, so `x` is the link `X`: only tar sees it.
      test('something under a link that differs only in case', () async {
        final outside = Directory('$tmp/outside')..createSync();
        tarball(archive, [
          folder('a/'),
          folder('a/prefix/'),
          symlink('a/prefix/X', outside.path),
          file('a/prefix/x/escape', 'x'),
        ]);
        await expectLater(
          importBottle(home, archive),
          throwsA(isA<BadBottleArchive>()),
        );
        expect(outside.listSync(), isEmpty);
        expect(bottlesDir(), ['b']);
      }, testOn: 'mac-os');

      test('a file that is not an archive', () async {
        File(archive).writeAsStringSync('not a tarball');
        await expectLater(
          importBottle(home, archive),
          throwsA(isA<BadBottleArchive>()),
        );
        expect(bottlesDir(), ['b']);
      });

      test('a folder without prefix', () async {
        tarball(archive, [folder('a/'), file('a/settings.json', '{}')]);
        await expectLater(
          importBottle(home, archive),
          throwsA(isA<IncompleteArchive>()),
        );
        expect(bottlesDir(), ['b']);
      });

      test('a folder that is not a bottle name', () async {
        tarball(archive, [folder('.hidden/'), folder('.hidden/prefix/')]);
        await expectLater(
          importBottle(home, archive),
          throwsA(isA<BadBottleName>()),
        );
        expect(bottlesDir(), ['b']);
      });

      test('a file that is not there', () async {
        await expectLater(
          importBottle(home, '$tmp/none.tar.gz'),
          throwsA(isA<MissingFile>()),
        );
      });
    });

    test('a leading ./ is fine', () async {
      tarball(archive, [
        folder('./'),
        folder('./a/'),
        folder('./a/prefix/'),
        file('./a/prefix/system.reg'),
      ]);
      expect(await importBottle(home, archive), 'a');
      expect(File('$home/bottles/a/prefix/system.reg').existsSync(), isTrue);
    });

    test('an import a crash cut short is cleared by the next one', () async {
      final old = Directory('$home/bottles/.tmp-import-old')..createSync();
      await Process.run('touch', ['-t', '202001010000', old.path]);
      Directory('$home/bottles/.tmp-import-now').createSync();
      await exportBottle(home, 'b', archive);
      await importBottle(home, archive);
      expect(old.existsSync(), isFalse);
      expect(Directory('$home/bottles/.tmp-import-now').existsSync(), isTrue);
    });

    test('the usage lists both verbs', () {
      expect(bodegaUsage, contains('bodega export <bottle> <file.tar.gz>'));
      expect(bodegaUsage, contains('bodega import <file.tar.gz>'));
    });
  });

  group('appIcon', () {
    final png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3];
    final dib = [40, 0, 0, 0, 32, 0, 0, 0, 64, 0, 0, 0, 9, 9];

    InstalledApp app(String drive, List<int> bytes) {
      touch('$drive/P/a.exe').writeAsBytesSync(bytes);
      addApp(home, 'b', 'A', 'P/a.exe');
      return bottleApps(home, 'b').single;
    }

    test('takes the largest icon, whether PNG or DIB', () {
      final drive = bottle('b');
      final path = appIcon(
        home,
        app(drive, pe([(32, dib), (256, png), (48, dib)])),
      )!;
      final ico = File(path).readAsBytesSync();
      expect(path, endsWith('.ico'));
      expect(ico.sublist(0, 6), [0, 0, 1, 0, 1, 0]);
      expect(ico[6], 0, reason: '0 means 256 in an .ico');
      expect(ico.sublist(22), png);
      final head = ByteData.sublistView(ico);
      expect(head.getUint32(14, Endian.little), png.length);
      expect(head.getUint32(18, Endian.little), 22);
    });

    test('a DIB alone also comes out', () {
      final drive = bottle('b');
      final ico = File(appIcon(home, app(drive, pe([(32, dib)])))!)
          .readAsBytesSync();
      expect(ico[6], 32);
      expect(ico.sublist(22), dib);
    });

    test('no .rsrc, not a PE, or missing: null, not an error', () {
      final drive = bottle('b');
      expect(
        appIcon(
          home,
          app(
            drive,
            Uint8List(200)
              ..[0] = 0x4D
              ..[1] = 0x5A,
          ),
        ),
        isNull,
      );
      touch('$drive/P/n.exe').writeAsStringSync('not an exe');
      addApp(home, 'b', 'N', 'P/n.exe');
      expect(appIcon(home, bottleApps(home, 'b').last), isNull);
      File('$drive/P/n.exe').deleteSync();
      expect(
        appIcon(home, (
          bottle: 'b',
          key: 'p/n.exe',
          id: 'custom',
          title: 'N',
          exe: 'P/n.exe',
          args: const <String>[],
          inLibrary: true,
          hud: false,
        )),
        isNull,
      );
    });

    test('a truncated one is null too', () {
      final drive = bottle('b');
      final whole = pe([(256, png)]);
      expect(
        appIcon(home, app(drive, whole.sublist(0, whole.length - 8))),
        isNull,
      );
    });

    test('the second time it uses the cache, until the exe changes', () {
      final drive = bottle('b');
      final item = app(drive, pe([(32, dib)]));
      final exe = File('$drive/P/a.exe')..setLastModifiedSync(DateTime(2020));
      final path = appIcon(home, item)!;
      File(path).writeAsStringSync('mark');
      expect(appIcon(home, item), path);
      expect(File(path).readAsStringSync(), 'mark');

      exe.setLastModifiedSync(DateTime.now().add(const Duration(hours: 1)));
      appIcon(home, item);
      expect(File(path).readAsStringSync(), isNot('mark'));
    });

    test('an exe without an icon is remembered', () {
      final drive = bottle('b');
      final item = app(drive, Uint8List(10));
      File('$drive/P/a.exe').setLastModifiedSync(DateTime(2020));
      expect(appIcon(home, item), isNull);
      expect(
        Directory('$home/bottles/b/icons').listSync().single.statSync().size,
        0,
      );
      expect(appIcon(home, item), isNull);
    });

    test('a Steam game uses what Steam keeps', () {
      final drive = bottle('b');
      final cache = '$drive/Program Files (x86)/Steam/appcache/librarycache/9';
      const game = (
        bottle: 'b',
        key: 'steam:9',
        id: 'steam-game',
        title: 'J',
        exe: 'x',
        args: <String>[],
        inLibrary: true,
        hud: false,
      );
      expect(appIcon(home, game), isNull);
      touch('$cache/header.jpg');
      expect(appIcon(home, game), isNull);
      touch('$cache/logo.png');
      expect(appIcon(home, game), endsWith('logo.png'));
      final hash = 'a123e3d10527fbdf3fea7ea235e11b41da3754dc.jpg';
      touch('$cache/$hash');
      expect(appIcon(home, game), endsWith(hash));
    });
  });

  group('x86Slice', () {
    Uint8List fat(List<(int, List<int>)> parts, {bool wide = false}) {
      final entry = wide ? 32 : 20;
      final head = 8 + entry * parts.length;
      final out = BytesBuilder();
      final header = ByteData(head)
        ..setUint32(0, wide ? 0xcafebabf : 0xcafebabe)
        ..setUint32(4, parts.length);
      var offset = head;
      for (final (i, (cpu, data)) in parts.indexed) {
        final at = 8 + entry * i;
        header.setUint32(at, cpu);
        if (wide) {
          header
            ..setUint64(at + 8, offset)
            ..setUint64(at + 16, data.length);
        } else {
          header
            ..setUint32(at + 8, offset)
            ..setUint32(at + 12, data.length);
        }
        offset += data.length;
      }
      out.add(header.buffer.asUint8List());
      for (final (_, data) in parts) {
        out.add(data);
      }
      return out.toBytes();
    }

    const x86 = 0x01000007, arm = 0x0100000c;

    test('takes the x86_64 part of a universal binary', () {
      expect(
        x86Slice(
          fat([
            (arm, [1, 1]),
            (x86, [2, 3, 4]),
          ]),
        ),
        [2, 3, 4],
      );
      expect(
        x86Slice(
          fat([
            (x86, [5]),
          ], wide: true),
        ),
        [5],
      );
    });

    test('a thin one is itself if x86_64', () {
      final thin = Uint8List(16);
      ByteData.sublistView(thin)
        ..setUint32(0, 0xfeedfacf, Endian.little)
        ..setUint32(4, x86, Endian.little);
      expect(x86Slice(thin), thin);
      ByteData.sublistView(thin).setUint32(4, arm, Endian.little);
      expect(x86Slice(thin), isNull);
    });

    test('anything else is null', () {
      expect(
        x86Slice(
          fat([
            (arm, [1]),
          ]),
        ),
        isNull,
      );
      expect(x86Slice(Uint8List(4)), isNull);
      final cut = fat([
        (x86, [1, 2, 3]),
      ]);
      expect(x86Slice(cut.sublist(0, cut.length - 1)), isNull);
    });
  });

  test('parseOpen takes an optional key', () {
    expect(parseOpen(['steam'])?.key, isNull);
    expect(parseOpen(['steam', 'steam:9'])?.key, 'steam:9');
    expect(parseOpen(['--hud', 'steam', 'x'])?.hud, isTrue);
    expect(parseOpen(['a', 'b', 'c']), isNull);
    expect(parseOpen([]), isNull);
  });
}
