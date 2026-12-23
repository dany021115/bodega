part of 'engine.dart';

// windows-rooms WR8: an update's signature on Windows, which has no openssl.
// Only the check of an ECDSA P-256 signature, with the public key Bodega
// ships: nothing here is secret, so plain BigInt arithmetic is enough.

final _p = _hex(
  'ffffffff00000001000000000000000000000000ffffffffffffffffffffffff',
);
final _n = _hex(
  'ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551',
);
final _b = _hex(
  '5ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604b',
);
final (BigInt, BigInt) _g = (
  _hex('6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296'),
  _hex('4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5'),
);

/// The DER header of a P-256 public key, before its point.
const _spkiHeader = '3059301306072a8648ce3d020106082a8648ce3d030107034200';

BigInt _hex(String hex) => BigInt.parse(hex, radix: 16);

BigInt _bytes(List<int> bytes) => bytes.isEmpty
    ? BigInt.zero
    : _hex(bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join());

/// A point on the curve, null the point at infinity.
typedef _Point = (BigInt, BigInt)?;

_Point _add(_Point a, _Point b) {
  if (a == null) return b;
  if (b == null) return a;
  final (x1, y1) = a;
  final (x2, y2) = b;
  final BigInt slope;
  if (x1 == x2) {
    if ((y1 + y2) % _p == BigInt.zero) return null;
    slope =
        (BigInt.from(3) * x1 * x1 - BigInt.from(3)) *
        (BigInt.two * y1 % _p).modInverse(_p) %
        _p;
  } else {
    slope = (y2 - y1) * ((x2 - x1) % _p).modInverse(_p) % _p;
  }
  final x3 = (slope * slope - x1 - x2) % _p;
  return (x3, (slope * (x1 - x3) - y1) % _p);
}

_Point _times(BigInt k, _Point point) {
  _Point sum;
  for (var bit = k.bitLength - 1; bit >= 0; bit--) {
    sum = _add(sum, sum);
    if ((k >> bit).isOdd) sum = _add(sum, point);
  }
  return sum;
}

/// Whether [der], a DER ECDSA signature, signs the data whose SHA-256 is
/// [sha256Hex] with the private half of [publicKeyPem], a P-256 key in PEM.
bool p256Verify(String sha256Hex, List<int> der, String publicKeyPem) {
  final List<int> key;
  try {
    key = base64.decode(
      LineSplitter.split(publicKeyPem)
          .where((line) => !line.startsWith('-----'))
          .join()
          .trim(),
    );
  } on FormatException {
    return false;
  }
  if (key.length != 91 ||
      _bytes(key.sublist(0, 26)) != _hex(_spkiHeader) ||
      key[26] != 4) {
    return false;
  }
  final (x, y) = (_bytes(key.sublist(27, 59)), _bytes(key.sublist(59)));
  final onCurve =
      (y * y - x * x * x + BigInt.from(3) * x - _b) % _p == BigInt.zero;
  if (x >= _p || y >= _p || !onCurve) return false;
  // SEQUENCE { INTEGER r, INTEGER s }, every length under 128.
  if (der.length < 8 || der[0] != 0x30 || der[1] != der.length - 2) {
    return false;
  }
  final rLength = der[3];
  if (der[2] != 2 || 6 + rLength >= der.length || der[4 + rLength] != 2) {
    return false;
  }
  if (6 + rLength + der[5 + rLength] != der.length) return false;
  final r = _bytes(der.sublist(4, 4 + rLength));
  final s = _bytes(der.sublist(6 + rLength));
  final range = BigInt.one;
  if (r < range || r >= _n || s < range || s >= _n) return false;
  final w = s.modInverse(_n);
  final point = _add(
    _times(_hex(sha256Hex) * w % _n, _g),
    _times(r * w % _n, (x, y)),
  );
  return point != null && point.$1 % _n == r;
}
