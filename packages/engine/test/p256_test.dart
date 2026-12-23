import 'dart:io';

import 'package:engine/engine.dart';
import 'package:test/test.dart';

/// windows-rooms WR8: Windows checks an update's signature without openssl,
/// so these signatures are made with openssl and checked without it.
void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('p256'));
  tearDown(() => dir.deleteSync(recursive: true));

  String run(List<String> args) {
    final result = Process.runSync('openssl', args, workingDirectory: dir.path);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return '${result.stdout}';
  }

  String sha256(String text) {
    final file = File('${dir.path}/data')..writeAsStringSync(text);
    return run(['dgst', '-sha256', '-r', file.path]).split(' ').first;
  }

  ({String pem, List<int> Function(String) sign}) key(String name) {
    run(['ecparam', '-name', 'prime256v1', '-genkey', '-noout', '-out', name]);
    run(['ec', '-in', name, '-pubout', '-out', '$name.pub']);
    return (
      pem: File('${dir.path}/$name.pub').readAsStringSync(),
      sign: (text) {
        File('${dir.path}/data').writeAsStringSync(text);
        run(['dgst', '-sha256', '-sign', name, '-out', 'sig', 'data']);
        return File('${dir.path}/sig').readAsBytesSync();
      },
    );
  }

  test('an openssl signature is good, and only for its data and key', () {
    final (mine, other) = (key('mine'), key('other'));
    const sums = 'abc123  Bodega-1.24.0-windows-x86_64-setup.exe\n';
    for (var i = 0; i < 20; i++) {
      final signature = mine.sign('$sums$i');
      expect(p256Verify(sha256('$sums$i'), signature, mine.pem), isTrue);
      expect(p256Verify(sha256('$sums${i + 1}'), signature, mine.pem), isFalse);
      expect(p256Verify(sha256('$sums$i'), signature, other.pem), isFalse);
      final bent = [...signature]..[signature.length - 1] ^= 1;
      expect(p256Verify(sha256('$sums$i'), bent, mine.pem), isFalse);
    }
  });

  test('a malformed signature or key is refused', () {
    final mine = key('mine');
    final signature = mine.sign('sums');
    final hash = sha256('sums');
    expect(p256Verify(hash, const [], mine.pem), isFalse);
    expect(p256Verify(hash, signature.sublist(0, 20), mine.pem), isFalse);
    // r = 0 and s = 0.
    expect(
      p256Verify(hash, const [0x30, 6, 2, 1, 0, 2, 1, 0], mine.pem),
      isFalse,
    );
    expect(p256Verify(hash, signature, 'not a key'), isFalse);
  });

  test("Bodega's release key is read as a P-256 key", () {
    final pem = File('../../packaging/release-key.pub').readAsStringSync();
    // A signature from another key, against the real key: read, and refused.
    final signature = key('mine').sign('sums');
    expect(p256Verify(sha256('sums'), signature, pem), isFalse);
  });
}
