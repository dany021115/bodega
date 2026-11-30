import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

import '_mac.dart';
import 'engine_test.dart' show fakeRuntime, fakeWine;

/// What `mount` printed on a Mac on 2026-11-28, with a disk image, a share, a
/// volume inside another one and one with odd characters added.
const _mounts = '''
/dev/disk3s1s1 on / (apfs, sealed, local, read-only, journaled)
devfs on /dev (devfs, local, nobrowse)
/dev/disk3s5 on /System/Volumes/Data (apfs, local, journaled, nobrowse, protect, root data)
map auto_home on /System/Volumes/Data/home (autofs, automounted, nobrowse)
/dev/disk6s1 on /Volumes/My Disk (exfat, local, nodev, nosuid, noowners, noatime, fskit)
/dev/disk8s1 on /Volumes/Bodega 1.7.0 (hfs, local, nodev, nosuid, read-only, noowners, quarantine, mounted by q)
//q@nas/games on /Volumes/games (smbfs, nodev, nosuid, mounted by q)
/dev/disk9s1 on /Volumes/My Disk/Inner (hfs, local, read-only)
/dev/disk7s1 on /Volumes/Games on SSD (2) (apfs, local, nodev)
''';

void main() {
  group('VD1 volumeIn', () {
    String? on(String path) => volumeIn(_mounts, path);

    test('the disk that holds the path', () {
      expect(on('/Volumes/My Disk/Games/setup.exe'), '/Volumes/My Disk');
    });

    test('a name with " on " and parentheses', () {
      expect(
        on('/Volumes/Games on SSD (2)/a.exe'),
        '/Volumes/Games on SSD (2)',
      );
    });

    test('never a disk whose name only starts the same', () {
      expect(on('/Volumes/My Disk 2/a.exe'), isNull);
    });

    test('never a read-only disk image, a share or the startup disk', () {
      expect(on('/Volumes/Bodega 1.7.0/a.exe'), isNull);
      expect(on('/Volumes/games/a.exe'), isNull);
      expect(on('/Users/q/Downloads/a.exe'), isNull);
    });

    test('the innermost volume decides, also against its parent', () {
      expect(on('/Volumes/My Disk/Inner/a.exe'), isNull);
      // Whatever order mount lists them in.
      final reversed = _mounts.trim().split('\n').reversed.join('\n');
      expect(volumeIn(reversed, '/Volumes/My Disk/Inner/a.exe'), isNull);
    });
  });

  group('VD2–VD6 a launch', () {
    late String tmp, home, volume, exe, drives;

    setUp(() async {
      tmp = Directory.systemTemp
          .createTempSync('bodega-drives')
          .resolveSymbolicLinksSync();
      home = bodegaHome({'BODEGA_HOME': '$tmp/home'});
      volume = '$tmp/My Disk';
      exe = '$volume/Games/game.exe';
      File(exe).createSync(recursive: true);
      hostPlatform = TestMac(volume: volume);
      final (engine, hostlibs) = await fakeRuntime(tmp, 'engine');
      await installRuntime(home, engine, hostlibs);
      await createBottle(home, 'b');
      drives = '$home/bottles/b/prefix/dosdevices';
      Directory(drives).createSync();
      Link('$drives/c:').createSync('../drive_c');
      Link('$drives/z:').createSync('/');
      // What the program finds when it starts.
      File('$home/runtimes/current/engine/bin/wine').writeAsStringSync(
        fakeWine.replaceFirst(
          '*) env >',
          r'*) ls "$WINEPREFIX/dosdevices" >"$WINEPREFIX/last-drives"; env >',
        ),
      );
    });

    tearDown(() {
      hostPlatform = HostPlatform.detect();
      Directory(tmp).deleteSync(recursive: true);
    });

    Future<String> launch([String? program]) async {
      final log = await runInBottle(home, 'b', program ?? exe, const []);
      await exitOf(log);
      return File(log).readAsStringSync();
    }

    Map<String, String> links() => {
      for (final link in Directory(drives).listSync(followLinks: false))
        link.path.split('/').last: (link as Link).targetSync(),
    };

    test('gives the disk a letter before the program starts', () async {
      final log = await launch();
      expect(links(), {'c:': '../drive_c', 's:': volume, 'z:': '/'});
      expect(log, contains('# drive s: $volume\n'));
      expect(File('$home/bottles/b/prefix/last-drives').readAsLinesSync(), [
        'c:',
        's:',
        'z:',
      ]);
    });

    test('the second launch keeps it', () async {
      await launch();
      expect(await launch(), contains('# drive s: $volume\n'));
      expect(links().keys, unorderedEquals(['c:', 's:', 'z:']));
    });

    test('a letter that already points to the disk is enough', () async {
      Link('$drives/e:').createSync(volume);
      expect(await launch(), contains('# drive e: $volume\n'));
      expect(links().keys, unorderedEquals(['c:', 'e:', 'z:']));
    });

    test('a device entry of the disk is not a drive', () async {
      Link('$drives/e::').createSync(volume);
      await launch();
      expect(links()['s:'], volume);
    });

    test('taken letters are left as they are, dangling ones too', () async {
      Link('$drives/s:').createSync('/Volumes/Unplugged');
      Link('$drives/t::').createSync('/dev/rdisk8s1');
      await launch();
      expect(links(), {
        'c:': '../drive_c',
        's:': '/Volumes/Unplugged',
        't::': '/dev/rdisk8s1',
        'u:': volume,
        'z:': '/',
      });
    });

    test('an upper-case entry takes its letter too', () async {
      Link('$drives/S:').createSync('/Volumes/Other');
      await launch();
      expect(links()['t:'], volume);
      expect(links()['S:'], '/Volumes/Other');
    });

    test('with no letter free it starts all the same', () async {
      for (final letter in 'stuvwxy'.split('')) {
        Link('$drives/$letter:').createSync('/Volumes/$letter');
      }
      final before = links();
      final log = await launch();
      expect(log, contains('# drive: no letter free\n'));
      expect(log, contains('# exit=7'));
      expect(links(), before);
    });

    test('a running session gets none until it ends', () async {
      final hang = File('$home/bottles/b/prefix/hang')..createSync();
      expect(await launch(), contains('# drive waits for the next session\n'));
      expect(links().keys, unorderedEquals(['c:', 'z:']));
      hang.deleteSync();
      await launch();
      expect(links()['s:'], volume);
    });

    test('a failure is logged, and the program starts', () async {
      Process.runSync('/bin/chmod', ['555', drives]);
      addTearDown(() => Process.runSync('/bin/chmod', ['755', drives]));
      final log = await launch();
      expect(log, contains('# drive: '));
      expect(log, contains('# exit=7'));
      expect(links().keys, unorderedEquals(['c:', 'z:']));
    });

    test('programs elsewhere get none', () async {
      File('$tmp/else/game.exe').createSync(recursive: true);
      File('$home/bottles/b/prefix/drive_c/P/a.exe')
          .createSync(recursive: true);
      expect(await launch('$tmp/else/game.exe'), isNot(contains('# drive')));
      expect(await launch(r'C:\P\a.exe'), isNot(contains('# drive')));
      expect(await launch('reg'), isNot(contains('# drive')));
      expect(links().keys, unorderedEquals(['c:', 'z:']));
    });

    test('deleting the bottle leaves the disk alone', () async {
      await launch();
      expect(links()['s:'], volume);
      await removeBottle(home, 'b');
      expect(Directory('$home/bottles/b').existsSync(), isFalse);
      expect(File(exe).existsSync(), isTrue);
    });
  });
}
