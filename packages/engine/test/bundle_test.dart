import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

void _write(String path, String text) {
  File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(text);
}

List<String> _names(String dir) =>
    Directory(dir).listSync().map((entity) => entity.path).toList()..sort();

void main() {
  late String tmp, bundle, home;
  late Map<String, String> env;

  setUp(() {
    tmp = Directory.systemTemp
        .createTempSync('bodega-bundle')
        .resolveSymbolicLinksSync();
    bundle = '$tmp/bundle';
    home = '$tmp/home';
    env = {'BODEGA_HOME': home, 'HOME': tmp};
    _write('$bundle/runtime/wine-x/engine/bin/wine', 'wine');
    _write('$bundle/backends/dxvk/wine/x64/d3d11.dll', 'dll');
  });

  tearDown(() {
    hostPlatform = HostPlatform.detect();
    Directory(tmp).deleteSync(recursive: true);
  });

  test('a Mac bundle is copied into the home, not linked', () {
    hostPlatform = MacPlatform(bundle: bundle);
    final dir = bodegaHome(env);

    expect(File('$dir/runtimes/wine-x/engine/bin/wine').existsSync(), isTrue);
    expect(FileSystemEntity.isLinkSync('$dir/runtimes/wine-x'), isFalse);
    expect(
      Directory('$dir/runtimes/current').resolveSymbolicLinksSync(),
      Directory('$dir/runtimes/wine-x').resolveSymbolicLinksSync(),
    );
    expect(File('$dir/backends/dxvk/wine/x64/d3d11.dll').existsSync(), isTrue);
    expect(FileSystemEntity.isLinkSync('$dir/backends/dxvk'), isFalse);
  });

  test(
    'a Linux bundle is linked into the home',
    () {
      hostPlatform = LinuxPlatform(bundle: bundle);
      final dir = bodegaHome(env);

      expect(File('$dir/runtimes/wine-x/engine/bin/wine').existsSync(), isTrue);
      expect(FileSystemEntity.isLinkSync('$dir/runtimes/wine-x'), isTrue);
      expect(
        File('$dir/backends/dxvk/wine/x64/d3d11.dll').existsSync(),
        isTrue,
      );
    },
    skip: Platform.environment.containsKey('APPIMAGE')
        ? 'APPIMAGE is set, so the bundle is copied'
        : false,
  );

  test('a missing bundle leaves runtimes empty and does not throw', () {
    hostPlatform = MacPlatform(bundle: '$tmp/nope');
    final dir = bodegaHome(env);

    expect(_names('$dir/runtimes'), isEmpty);
  });

  test('an update keeps the bottles, D3DMetal and the runtime in use (A5)', () {
    hostPlatform = MacPlatform(bundle: bundle);
    final dir = bodegaHome(env);
    _write('$dir/bottles/games/settings.json', '{"backend": "d3dmetal"}');
    _write('$dir/bottles/games/prefix/drive_c/Game/save.sav', 'level 9');
    _write('$dir/backends/d3dmetal/external/libd3dshared.dylib', 'mine');
    final before = {
      for (final file in Directory(dir).listSync(recursive: true))
        if (file is File) file.path: file.readAsStringSync(),
    };

    // The next version brings another Wine, a newer dxvk and dxmt.
    final next = '$tmp/next';
    _write('$next/runtime/wine-y/engine/bin/wine', 'new wine');
    _write('$next/backends/dxvk/wine/x64/d3d11.dll', 'new dll');
    _write('$next/backends/dxmt/wine/x64/d3d11.dll', 'dxmt');
    hostPlatform = MacPlatform(bundle: next);
    bodegaHome(env);

    for (final MapEntry(:key, :value) in before.entries) {
      expect(File(key).readAsStringSync(), value, reason: key);
    }
    expect(
      Directory('$dir/runtimes/current').resolveSymbolicLinksSync(),
      Directory('$dir/runtimes/wine-x').resolveSymbolicLinksSync(),
    );
    expect(File('$dir/runtimes/wine-y/engine/bin/wine').existsSync(), isTrue);
    expect(File('$dir/backends/dxmt/wine/x64/d3d11.dll').existsSync(), isTrue);
  });

  group('an update moves current to the engine it ships (A5)', () {
    const old = 'engine-wine-11.0-20261030T202616Z-primer-build';
    const shipped = 'engine-wine-11.0-20261218T030926Z-release';
    late String next;

    setUp(() {
      _write('$home/runtimes/$old/engine/bin/wine', 'old wine');
      next = '$tmp/next';
      _write('$next/runtime/$shipped/engine/bin/wine', 'new wine');
      hostPlatform = MacPlatform(bundle: next);
    });

    String current() => Link('$home/runtimes/current').targetSync();

    test('from an older engine of Bodega\'s, which stays installed', () {
      Link('$home/runtimes/current').createSync(old);
      bodegaHome(env);
      expect(current(), shipped);
      expect(File('$home/runtimes/$old/engine/bin/wine').existsSync(), isTrue);
    });

    test('not from a runtime of the user\'s, nor from a newer engine', () {
      _write('$home/runtimes/mine/engine/bin/wine', 'wine');
      Link('$home/runtimes/current').createSync('mine');
      bodegaHome(env);
      expect(current(), 'mine');

      const newer = 'engine-wine-11.0-20270101T000000Z-release';
      _write('$home/runtimes/$newer/engine/bin/wine', 'wine');
      Link('$home/runtimes/current').updateSync(newer);
      bodegaHome(env);
      expect(current(), newer);
    });

    test('not while a wineserver of the older engine runs', () async {
      Link('$home/runtimes/current').createSync(old);
      final server = '$home/runtimes/$old/engine/bin/wineserver';
      _write(server, '#!/bin/sh\nsleep 30\n');
      Process.runSync('chmod', ['+x', server]);
      final running = await Process.start(server, []);
      addTearDown(running.kill);
      await Future<void>.delayed(const Duration(milliseconds: 300));

      bodegaHome(env);
      expect(current(), old);

      running.kill();
      await running.exitCode;
      bodegaHome(env);
      expect(current(), shipped);
    });
  });

  test("the bundle's SDL2 goes into the runtime in use when it differs", () {
    const sdl = 'engine/lib/wine/x86_64-unix/libSDL2-2.0.0.dylib';
    _write('$bundle/runtime/wine-x/$sdl', 'sdl 2.30.12');
    hostPlatform = MacPlatform(bundle: bundle);
    final dir = bodegaHome(env);
    final installed = File('$dir/runtimes/current/$sdl');
    expect(installed.readAsStringSync(), 'sdl 2.30.12');

    // A runtime from a tarball has none, an older one another version.
    installed.deleteSync();
    bodegaHome(env);
    expect(installed.readAsStringSync(), 'sdl 2.30.12');
    installed.writeAsStringSync('sdl 2.32.10');
    bodegaHome(env);
    expect(installed.readAsStringSync(), 'sdl 2.30.12');

    final before = installed.lastModifiedSync();
    bodegaHome(env);
    expect(installed.lastModifiedSync(), before);
  });

  test('sha256Of', () async {
    _write('$tmp/abc', 'abc');
    expect(
      await sha256Of('$tmp/abc'),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });

  test('a second bodegaHome changes nothing', () {
    hostPlatform = MacPlatform(bundle: bundle);
    final first = bodegaHome(env);
    final runtimes = _names('$first/runtimes');
    final backends = _names('$first/backends');

    final second = bodegaHome(env);

    expect(second, first);
    expect(_names('$second/runtimes'), runtimes);
    expect(_names('$second/backends'), backends);
    expect(
      File('$second/runtimes/wine-x/engine/bin/wine').existsSync(),
      isTrue,
    );
  });

  test('Mach9 runtimes are never touched by the bundle (MR12)', () {
    hostPlatform = MacPlatform(bundle: bundle);
    final dir = bodegaHome(env);
    _write('$dir/runtimes/mach9-0.4.0/runtime.json', '{"version":"0.4.0"}');
    Link('$dir/runtimes/mach9').createSync('mach9-0.4.0');
    final before = {
      for (final file in Directory(
        '$dir/runtimes/mach9-0.4.0',
      ).listSync(recursive: true))
        if (file is File) file.path: file.readAsStringSync(),
    };

    bodegaHome(env);

    expect(Link('$dir/runtimes/mach9').targetSync(), 'mach9-0.4.0');
    for (final MapEntry(:key, :value) in before.entries) {
      expect(File(key).readAsStringSync(), value, reason: key);
    }
    expect(
      Directory('$dir/runtimes/current').resolveSymbolicLinksSync(),
      Directory('$dir/runtimes/wine-x').resolveSymbolicLinksSync(),
    );
  });

  test('a current without x86_64 unix modules takes no SDL2 (MB4)', () async {
    const sdl = 'engine/lib/wine/x86_64-unix/libSDL2-2.0.0.dylib';
    _write('$bundle/runtime/wine-x/$sdl', 'sdl 2.30.12');
    // current points at a runtime of the user's, without x86_64-unix.
    _write('$home/runtimes/mine/engine/bin/wine', 'wine');
    Link('$home/runtimes/current').createSync('mine');
    hostPlatform = MacPlatform(bundle: bundle);

    final dir = bodegaHome(env);

    expect(Directory('$dir/runtimes/mine/engine/lib').existsSync(), isFalse);
    expect(hasSdl(dir), isFalse);
    expect(await installSdl(dir, dmg: '$tmp/none.dmg'), endsWith(sdl));
    expect(Directory('$dir/runtimes/mine/engine/lib').existsSync(), isFalse);
  });
}
