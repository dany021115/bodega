"""Makes the signatures that revitcheck.c verifies, with a certificate authority of their own.

Usage: python3 make_signatures.py OUT_DIR   (needs openssl, cryptography and asn1crypto)

root.cer       the authority's root, which the program trusts while it runs
good.p7x       an AppxSignature.p7x by a certificate that expired in 2021, with an RFC 3161 timestamp of 2020
content.p7x    the same, with the signed content changed
stamp.p7x      the same, with the timestamp's signature changed
other.p7x      the same, with the timestamp of another signature
nostamp.p7x    the same, without the timestamp
fresh.p7x      no timestamp, by a certificate that has not expired
"""
import datetime as dt
import os
import sys

from asn1crypto import algos, cms, core, tsp, x509 as ax509
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa
from cryptography.x509.oid import ExtendedKeyUsageOID, NameOID

SHA256 = algos.DigestAlgorithm({"algorithm": "sha256", "parameters": core.Null()})


def certificate(name, issuer, issuer_key, start, end, usage=None):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    subject = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, name)])
    builder = (
        x509.CertificateBuilder()
        .subject_name(subject)
        .issuer_name(issuer.subject if issuer else subject)
        .public_key(key.public_key())
        .serial_number(x509.random_serial_number())
        .not_valid_before(start)
        .not_valid_after(end)
        .add_extension(x509.BasicConstraints(ca=issuer is None, path_length=None), critical=True)
    )
    if usage:
        builder = builder.add_extension(x509.ExtendedKeyUsage([usage]), critical=True)
    return builder.sign(issuer_key or key, hashes.SHA256()), key


def der(cert):
    return ax509.Certificate.load(cert.public_bytes(serialization.Encoding.DER))


def sha256(data):
    digest = hashes.Hash(hashes.SHA256())
    digest.update(data)
    return digest.finalize()


def signed_data(content_type, content_der, digest, cert, key, unsigned=None):
    """A SignedData over content_der, whose messageDigest attribute is digest."""
    cert = der(cert)
    attributes = cms.CMSAttributes(
        [
            cms.CMSAttribute({"type": "content_type", "values": [content_type]}),
            cms.CMSAttribute({"type": "message_digest", "values": [digest]}),
        ]
    )
    signer = {
        "version": "v1",
        "sid": cms.SignerIdentifier(
            "issuer_and_serial_number",
            cms.IssuerAndSerialNumber({"issuer": cert.issuer, "serial_number": cert.serial_number}),
        ),
        "digest_algorithm": SHA256,
        "signed_attrs": attributes,
        "signature_algorithm": algos.SignedDigestAlgorithm({"algorithm": "rsassa_pkcs1v15", "parameters": core.Null()}),
        "signature": key.sign(attributes.dump(), padding.PKCS1v15(), hashes.SHA256()),
    }
    if unsigned:
        signer["unsigned_attrs"] = unsigned(signer["signature"])
    return signer


def tlv(tag, body):
    n = len(body)
    size = bytes([n]) if n < 0x80 else (lambda b: bytes([0x80 | len(b)]) + b)(n.to_bytes((n.bit_length() + 7) // 8, "big"))
    return bytes([tag]) + size + body


def message(content_type, content_der, signer, certs, version):
    """The ContentInfo, written by hand: asn1crypto would not put a PKCS #7 content that is no OCTET STRING in it."""
    signer_der = cms.SignerInfo(signer).dump()
    body = tlv(2, bytes([version]))
    body += tlv(0x31, SHA256.dump())
    body += tlv(0x30, core.ObjectIdentifier(content_type).dump() + tlv(0xA0, content_der))
    body += tlv(0xA0, b"".join(der(c).dump() for c in certs))
    body += tlv(0x31, signer_der)
    return tlv(0x30, core.ObjectIdentifier("1.2.840.113549.1.7.2").dump() + tlv(0xA0, tlv(0x30, body)))


def main(out):
    os.makedirs(out, exist_ok=True)
    day = lambda y, m=1, d=1: dt.datetime(y, m, d, tzinfo=dt.timezone.utc)
    root, root_key = certificate("Bodega test root", None, None, day(2015), day(2055))
    code = ExtendedKeyUsageOID.CODE_SIGNING
    old, old_key = certificate("Bodega test signer 2021", root, root_key, day(2019), day(2021), code)
    new, new_key = certificate("Bodega test signer", root, root_key, day(2019), day(2054), code)
    tsa, tsa_key = certificate("Bodega test timestamps", root, root_key, day(2019), day(2031), ExtendedKeyUsageOID.TIME_STAMPING)

    # SpcIndirectDataContent { SpcSipInfo, DigestInfo }, as in a package's signature
    sip = tlv(0x30, tlv(2, b"\x01") + tlv(4, bytes.fromhex("4bdfc50507ceE24db76e23c839a09fd1")) + tlv(2, b"\0") * 5)
    indirect = tlv(0x30, core.ObjectIdentifier("1.3.6.1.4.1.311.2.1.30").dump() + sip)
    body = indirect + tlv(0x30, SHA256.dump() + tlv(4, b"APPX" + b"AXPC" + b"\x11" * 32))
    content = tlv(0x30, body)
    spc = "1.3.6.1.4.1.311.2.1.4"

    def token(signature, spoil=False):
        info = tsp.TSTInfo(
            {
                "version": "v1",
                "policy": "1.2.3.4",
                "message_imprint": {"hash_algorithm": SHA256, "hashed_message": sha256(signature)},
                "serial_number": 7,
                "gen_time": day(2020, 6, 15),
            }
        ).dump()
        signer = signed_data("tst_info", info, sha256(info), tsa, tsa_key)
        if spoil:
            signer["signature"] = signer["signature"][:-1] + bytes([signer["signature"][-1] ^ 1])
        return message("1.2.840.113549.1.9.16.1.4", tlv(4, info), signer, [tsa], 3)

    def stamp(make):
        # asn1crypto has no name for Microsoft's attribute: write the SET OF Attribute by hand
        def attributes(signature):
            attr = tlv(0x30, core.ObjectIdentifier("1.3.6.1.4.1.311.3.3.1").dump() + tlv(0x31, make(signature)))
            return cms.CMSAttributes.load(tlv(0x31, attr))
        return attributes

    def write(name, cert, key, unsigned=None, changed=False):
        signer = signed_data(spc, content, sha256(body), cert, key, unsigned)
        sent = content[:-1] + b"\x12" if changed else content
        with open(os.path.join(out, name), "wb") as f:
            f.write(b"PKCX" + message(spc, sent, signer, [cert, root], 1))

    with open(os.path.join(out, "root.cer"), "wb") as f:
        f.write(root.public_bytes(serialization.Encoding.DER))
    write("good.p7x", old, old_key, stamp(token))
    write("content.p7x", old, old_key, stamp(token), changed=True)
    write("stamp.p7x", old, old_key, stamp(lambda s: token(s, spoil=True)))
    write("other.p7x", old, old_key, stamp(lambda s: token(b"another signature")))
    write("nostamp.p7x", old, old_key)
    write("fresh.p7x", new, new_key)


if __name__ == "__main__":
    main(sys.argv[1])
