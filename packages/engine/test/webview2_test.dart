import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

import '_mac.dart';
import 'backends_test.dart' show fakePe;
import 'engine_test.dart' show fakeRuntime;
import 'runtimes_test.dart' show fakeMach9Wine, mach9Bottle;

/// DE15: a launch in a bottle where WebView2 is installed finds it through
/// `WEBVIEW2_BROWSER_EXECUTABLE_FOLDER`, under every variable the user sets.
void main() {
  useMac();
  late String tmp, home;

  const folder = 'Program Files/Microsoft/WebView2 Fixed Version/158.0.4370.61';
  const variable = 'WEBVIEW2_BROWSER_EXECUTABLE_FOLDER';
  const windowsFolder =
      r'C:\Program Files\Microsoft\WebView2 Fixed Version\158.0.4370.61';

  setUp(() {
    tmp = Directory.systemTemp
        .createTempSync('bodega-webview2')
        .resolveSymbolicLinksSync();
    home = bodegaHome({'BODEGA_HOME': '$tmp/home'});
  });

  tearDown(() {
    dependencyTable = dependencies;
    Directory(tmp).deleteSync(recursive: true);
  });

  String drive(String bottle) => '$home/bottles/$bottle/prefix/drive_c';

  /// Microsoft's msedgewebview2.exe where the runtime goes, as a vendor's PE,
  /// or carrying Wine's [mark].
  void runtimeIn(String bottle, {String mark = ''}) =>
      fakePe('${drive(bottle)}/$folder/msedgewebview2.exe', 0x8664, mark);

  /// The variables the last program launched in [bottle] got.
  Map<String, String> lastEnv(String bottle) => {
    for (final line in File(
      '$home/bottles/$bottle/prefix/last-env',
    ).readAsLinesSync())
      if (line.indexOf('=') case final at when at > 0)
        line.substring(0, at): line.substring(at + 1),
  };

  Future<void> run(String bottle, {Map<String, String> env = const {}}) async =>
      exitOf(await runInBottle(home, bottle, 'game.exe', [], env: env));

  group("on Bodega's engine", () {
    setUp(() async {
      final (engine, hostlibs) = await fakeRuntime(tmp, 'engine');
      await installRuntime(home, engine, hostlibs);
      await createBottle(home, 'b');
    });

    test('an installed runtime gives the launch its folder', () async {
      runtimeIn('b');
      await run('b');
      expect(lastEnv('b')[variable], windowsFolder);
    });

    test('with no runtime there is no variable', () async {
      await run('b');
      expect(lastEnv('b'), isNot(contains(variable)));
    });

    test("Wine's placeholder is not the runtime", () async {
      runtimeIn('b', mark: 'Wine placeholder DLL');
      await run('b');
      expect(lastEnv('b'), isNot(contains(variable)));
    });

    test('a runtime folder that is a link is not followed', () async {
      final real = '$tmp/elsewhere';
      fakePe('$real/msedgewebview2.exe', 0x8664, '');
      Directory('${drive('b')}/$folder').parent.createSync(recursive: true);
      Link('${drive('b')}/$folder').createSync(real);
      await run('b');
      expect(lastEnv('b'), isNot(contains(variable)));
    });

    test("Bodega's own runs don't get it", () async {
      runtimeIn('b');
      // regsvr32 is one of them, and the fake Wine keeps its environment.
      await exitOf(await runInBottle(home, 'b', 'regsvr32', []));
      expect(File('$home/bottles/b/prefix/last-env').existsSync(), isTrue);
      expect(lastEnv('b'), isNot(contains(variable)));
    });

    test('the bottle, the program, the app edit and the launch win', () async {
      runtimeIn('b');
      setBottleOptions(home, 'b', env: {variable: 'bottle'});
      await run('b');
      expect(lastEnv('b')[variable], 'bottle');

      setBottleOptions(home, 'b', env: {});
      File('${drive('b')}/P/a.exe').createSync(recursive: true);
      addApp(home, 'b', 'A', 'P/a.exe', env: {variable: 'program'});
      final key = bottleApps(home, 'b').last.key;
      await exitOf(await openApp(home, 'b', key: key));
      expect(lastEnv('b')[variable], 'program');

      editApp(home, 'b', key, env: {variable: 'edit'});
      await exitOf(await openApp(home, 'b', key: key));
      expect(lastEnv('b')[variable], 'edit');

      await exitOf(await openApp(home, 'b', key: key, env: {variable: ''}));
      expect(lastEnv('b')[variable], '');
    });

    test('a table without WebView2 launches as before', () async {
      runtimeIn('b');
      dependencyTable = dependencies.take(6).toList();
      await run('b');
      expect(lastEnv('b'), isNot(contains(variable)));
    });

    test('the same on Linux', () async {
      hostPlatform = const LinuxPlatform();
      await createBottle(home, 'l');
      runtimeIn('l');
      await run('l');
      expect(lastEnv('l')[variable], windowsFolder);
    });
  });

  test('on a Mach9 bottle too', () async {
    fakeMach9Wine(home);
    mach9Bottle(home, 'm9');
    runtimeIn('m9');
    await run('m9');
    expect(lastEnv('m9')[variable], windowsFolder);
  });
}
