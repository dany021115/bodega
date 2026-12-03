import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

import '_mac.dart';

/// SU1: a release's sums file is checked against its signature with the
/// host's openssl: LibreSSL on the Mac, openssl on Linux.
void main() {
  late String tmp, openssl;

  /// Runs [openssl] in [tmp]; it must succeed.
  void run(List<String> args, [String tool = '']) {
    final result = Process.runSync(
      tool.isEmpty ? openssl : tool,
      args,
      workingDirectory: tmp,
    );
    expect(result.exitCode, 0, reason: '${result.stderr}');
  }

  /// A new key pair in [tmp]: `<name>.pem` private, and its public PEM.
  String keyPair(String name) {
    run([
      'ecparam',
      '-name',
      'prime256v1',
      '-genkey',
      '-noout',
      '-out',
      '$name.pem',
    ]);
    run(['ec', '-in', '$name.pem', '-pubout', '-out', '$name.pub']);
    return File('$tmp/$name.pub').readAsStringSync();
  }

  setUp(() {
    tmp = Directory.systemTemp
        .createTempSync('bodega-sig')
        .resolveSymbolicLinksSync();
    hostPlatform = HostPlatform.detect();
    openssl = hostPlatform.opensslTool!;
    File('$tmp/SHA256SUMS-macos').writeAsStringSync('abc  Bodega.dmg\n');
  });

  tearDown(() {
    hostPlatform = HostPlatform.detect();
    Directory(tmp).deleteSync(recursive: true);
  });

  test(
    'a good signature is true; a changed byte or another key is false',
    () async {
      final pub = keyPair('release');
      keyPair('other');
      final sums = '$tmp/SHA256SUMS-macos';
      run([
        'dgst',
        '-sha256',
        '-sign',
        'release.pem',
        '-out',
        'good.sig',
        sums,
      ]);
      run(['dgst', '-sha256', '-sign', 'other.pem', '-out', 'other.sig', sums]);
      expect(await verifySignature(sums, '$tmp/good.sig', pub), isTrue);
      expect(await verifySignature(sums, '$tmp/other.sig', pub), isFalse);
      File(sums).writeAsStringSync('abd  Bodega.dmg\n');
      expect(await verifySignature(sums, '$tmp/good.sig', pub), isFalse);
      // A missing signature refuses too.
      expect(await verifySignature(sums, '$tmp/none.sig', pub), isFalse);
    },
  );

  test("on the Mac it is LibreSSL's /usr/bin/openssl, which checks what "
      "CI's OpenSSL 3 signs", () async {
    final openssl3 = [
      '/opt/homebrew/bin/openssl',
      '/usr/local/bin/openssl',
    ].where((path) => File(path).existsSync()).firstOrNull;
    if (openssl3 == null) {
      markTestSkipped('no OpenSSL 3 here to sign as CI does');
      return;
    }
    expect(openssl, '/usr/bin/openssl');
    final pub = keyPair('release');
    final sums = '$tmp/SHA256SUMS-macos';
    run([
      'dgst',
      '-sha256',
      '-sign',
      'release.pem',
      '-out',
      'ci.sig',
      sums,
    ], openssl3);
    expect(await verifySignature(sums, '$tmp/ci.sig', pub), isTrue);
  }, skip: Platform.isMacOS ? false : 'the Mac only');

  test('with no openssl it is NotAvailable', () async {
    hostPlatform = const _NoOpenssl();
    await expectLater(
      verifySignature('$tmp/SHA256SUMS-macos', '$tmp/x.sig', ''),
      throwsA(isA<NotAvailable>()),
    );
  });
}

class _NoOpenssl extends TestMac {
  const _NoOpenssl();

  @override
  String? get opensslTool => null;
}
