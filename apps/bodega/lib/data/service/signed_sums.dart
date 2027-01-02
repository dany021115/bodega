import 'dart:convert';
import 'dart:io';

import 'package:bodega/domain/entities/app_error.dart';
import 'package:dio/dio.dart';
import 'package:engine/engine.dart' as engine;

/// Bodega's release key, the public half (SU3): the release workflows sign
/// each `SHA256SUMS-<os>` with its private half, and an update is installed
/// only when this checks that signature. The same text as
/// `packaging/release-key.pub`, which a test holds.
const releasePublicKey = '''
-----BEGIN PUBLIC KEY-----
MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEElG3GL/rfiDFiPxaNpjm0xq+kipJ
Qs70sdqM3IraTp/h+LmyhedQmqurQUtCpvVk+nCW5BG8mvHpO1udpbA65Q==
-----END PUBLIC KEY-----
''';

/// The SHA-256 that the checksums at [sums] give for [name], once their
/// [signature] proves them Bodega's (SU2); before that, nothing is downloaded
/// but the two.
Future<String> signedSum(
  Dio dio,
  String name, {
  required String sums,
  required String? signature,
  String publicKey = releasePublicKey,
}) async {
  final file = Uri.parse(sums).pathSegments.last;
  if (signature == null) throw AppError.updateNoSignature('$file.sig');
  final dir = Directory.systemTemp.createTempSync('bodega-sums');
  try {
    Future<String> fetch(String url, String to) async {
      final bytes = (await dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      )).data!;
      return (File('${dir.path}/$to')..writeAsBytesSync(bytes)).path;
    }

    final listing = await fetch(sums, file);
    final sig = await fetch(signature, '$file.sig');
    final bool good;
    try {
      good = await engine.verifySignature(listing, sig, publicKey);
    } on engine.NotAvailable {
      throw const AppError.updateNoOpenssl();
    }
    if (!good) throw AppError.updateBadSignature(file);
    // `sha256sum` lines: `<hash>  <name>`, with `*` before binary names.
    for (final line in LineSplitter.split(
      utf8.decode(File(listing).readAsBytesSync()),
    )) {
      if (line.trim().split(RegExp(r'\s+')) case [final hash, final listed]
          when listed.replaceFirst('*', '') == name) {
        return hash.toLowerCase();
      }
    }
    throw AppError.updateNoChecksum(name);
  } finally {
    dir.deleteSync(recursive: true);
  }
}
