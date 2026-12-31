/* ncrypt takes elliptic curve keys: a private key imported with the silent flag signs a SHA-256 hash, and
 * checks a signature made elsewhere. Revit does this at start, with two ECS2 (P-256) keys.
 * Key and signature: RFC 6979, A.2.5, P-256, SHA-256, message "sample". */
#include <windows.h>
#include <stdio.h>
#include <bcrypt.h>
#include <ncrypt.h>
static int failed, checks;
static void check( const char *what, DWORD got, DWORD want )
{
    checks++; if (got != want) failed++;
    printf( "%s %s: %#lx, expected %#lx\n", got == want ? "ok    " : "FAILED", what, got, want );
}
static void unhex( const char *s, BYTE *out ) { unsigned v; for (; *s; s += 2) { sscanf( s, "%2x", &v ); *out++ = v; } }
#define X "60FED4BA255A9D31C961EB74C6356D68C049B8923B61FA6CE669622E60F29FB6"
#define Y "7903FE1008B8BC99A41AE9E95628BC64F2F1B20C2D7E9F5177A3C294D4462299"
#define D "C9AFA9D845BA75166B5C215767B1D6934E50C3DB36E89B127B8A622B120F6721"
#define H "AF2BDBE1AA9B6EC1E2ADE1D694F41FC71A831D0268E9891562113D8A62ADD1BF"
#define R "EFD48B2AACB6A8FD1140DD9CD45E81D69D2C877B56AAF991C34D0EA84EAF3716"
#define S "F7CB1C942D657C41D436C7A1B6E29F65F3E900DBB9AFF4064DC4AB2F843ACDA8"
int main(void)
{
    NCRYPT_PROV_HANDLE prov = 0; NCRYPT_KEY_HANDLE a = 0, b = 0, pub = 0, bad = 0;
    BYTE priv[104], pubk[72], hash[32], sig[64], known[64], big[256]; DWORD len; WCHAR name[32];
    static const struct { ULONG magic, size; } curves[] = {{ BCRYPT_ECDSA_PRIVATE_P384_MAGIC, 48 }, { BCRYPT_ECDSA_PRIVATE_P521_MAGIC, 66 }};
    static const WCHAR *algs[] = { BCRYPT_ECDSA_P384_ALGORITHM, BCRYPT_ECDSA_P521_ALGORITHM };
    int i;
    setvbuf( stdout, NULL, _IONBF, 0 );
    ((BCRYPT_ECCKEY_BLOB *)priv)->dwMagic = BCRYPT_ECDSA_PRIVATE_P256_MAGIC; ((BCRYPT_ECCKEY_BLOB *)priv)->cbKey = 32;
    unhex( X Y D, priv + 8 ); memcpy( pubk, priv, 72 ); ((BCRYPT_ECCKEY_BLOB *)pubk)->dwMagic = BCRYPT_ECDSA_PUBLIC_P256_MAGIC;
    unhex( H, hash ); unhex( R S, known );
    check( "open the provider", NCryptOpenStorageProvider( &prov, MS_KEY_STORAGE_PROVIDER, 0 ), 0 );
    check( "import a private key", NCryptImportKey( prov, 0, BCRYPT_ECCPRIVATE_BLOB, NULL, &a, priv, sizeof(priv), NCRYPT_SILENT_FLAG ), 0 );
    check( "import it again", NCryptImportKey( prov, 0, BCRYPT_ECCPRIVATE_BLOB, NULL, &b, priv, sizeof(priv), NCRYPT_SILENT_FLAG ), 0 );
    check( "import the public key", NCryptImportKey( prov, 0, BCRYPT_ECCPUBLIC_BLOB, NULL, &pub, pubk, sizeof(pubk), 0 ), 0 );
    if (a && b && pub)
    {
        len = 0; check( "ask for the length", NCryptSignHash( a, NULL, hash, 32, NULL, 0, &len, 0 ), 0 ); check( "length", len, 64 );
        check( "32 bytes are too few", NCryptSignHash( a, NULL, hash, 32, sig, 32, &len, 0 ), NTE_BUFFER_TOO_SMALL );
        memset( sig, 0, 64 ); len = 0;
        check( "sign", NCryptSignHash( a, NULL, hash, 32, sig, 64, &len, 0 ), 0 ); check( "signed length", len, 64 );
        check( "the other private key accepts it", NCryptVerifySignature( b, NULL, hash, 32, sig, 64, 0 ), 0 );
        check( "the public key accepts it", NCryptVerifySignature( pub, NULL, hash, 32, sig, 64, 0 ), 0 );
        check( "a known signature is accepted", NCryptVerifySignature( b, NULL, hash, 32, known, 64, 0 ), 0 );
        sig[40] ^= 1; check( "a changed signature is refused", NCryptVerifySignature( b, NULL, hash, 32, sig, 64, 0 ), NTE_BAD_SIGNATURE ); sig[40] ^= 1;
        hash[3] ^= 1; check( "a changed hash is refused", NCryptVerifySignature( b, NULL, hash, 32, sig, 64, 0 ), NTE_BAD_SIGNATURE );
        name[0] = 0; check( "read the algorithm", NCryptGetProperty( a, NCRYPT_ALGORITHM_PROPERTY, (BYTE *)name, sizeof(name), &len, 0 ), 0 );
        check( "algorithm is ECDSA_P256", wcscmp( name, L"ECDSA_P256" ), 0 );
        len = 0; check( "read the group", NCryptGetProperty( a, NCRYPT_ALGORITHM_GROUP_PROPERTY, (BYTE *)name, sizeof(name), &len, 0 ), 0 );
        check( "group is ECDSA", wcscmp( name, L"ECDSA" ), 0 );
        i = 0; check( "read the key length", NCryptGetProperty( a, NCRYPT_LENGTH_PROPERTY, (BYTE *)&i, 4, &len, 0 ), 0 ); check( "key length", i, 256 );
        check( "export gives", NCryptExportKey( a, 0, BCRYPT_ECCPUBLIC_BLOB, NULL, big, sizeof(big), &len, 0 ), 0 );
        check( "the same public key", len != 72 || memcmp( big, pubk, 72 ), 0 );
    }
    else { checks++; failed++; printf( "FAILED no key, nothing to sign with\n" ); }
    /* the larger curves, with keys made here */
    for (i = 0; i < 2; i++)
    {
        BCRYPT_ALG_HANDLE alg = NULL; BCRYPT_KEY_HANDLE k = NULL; NCRYPT_KEY_HANDLE n = 0; BYTE s2[132], h2[48] = { 7 }; DWORD got = 0;
        BCryptOpenAlgorithmProvider( &alg, algs[i], NULL, 0 ); BCryptGenerateKeyPair( alg, &k, 0, 0 );
        if (!k) BCryptGenerateKeyPair( alg, &k, i ? 521 : 384, 0 );
        check( "make a larger key", BCryptFinalizeKeyPair( k, 0 ), 0 );
        check( "export it", BCryptExportKey( k, NULL, BCRYPT_ECCPRIVATE_BLOB, big, sizeof(big), &len, 0 ), 0 );
        check( "its magic", ((BCRYPT_ECCKEY_BLOB *)big)->dwMagic, curves[i].magic );
        check( "import the larger key", NCryptImportKey( prov, 0, BCRYPT_ECCPRIVATE_BLOB, NULL, &n, big, len, 0 ), 0 );
        if (!n) continue;
        check( "ask for its length", NCryptSignHash( n, NULL, h2, 48, NULL, 0, &got, 0 ), 0 ); check( "answer", got, curves[i].size * 2 );
        check( "it signs", NCryptSignHash( n, NULL, h2, 48, s2, sizeof(s2), &got, 0 ), 0 ); check( "with length", got, curves[i].size * 2 );
        check( "and accepts it", NCryptVerifySignature( n, NULL, h2, 48, s2, got, 0 ), 0 ); h2[0] = 8;
        check( "and refuses another hash", NCryptVerifySignature( n, NULL, h2, 48, s2, got, 0 ), NTE_BAD_SIGNATURE ); NCryptFreeObject( n );
    }
    /* broken blobs are refused and do no harm */
    check( "a cut key is refused", NCryptImportKey( prov, 0, BCRYPT_ECCPRIVATE_BLOB, NULL, &bad, priv, 60, 0 ) != 0, 1 );
    check( "a private type with a public blob is refused", NCryptImportKey( prov, 0, BCRYPT_ECCPRIVATE_BLOB, NULL, &bad, pubk, 72, 0 ) != 0, 1 );
    check( "4 bytes are refused", NCryptImportKey( prov, 0, BCRYPT_ECCPRIVATE_BLOB, NULL, &bad, priv, 4, 0 ) != 0, 1 );
    check( "no handle was given for them", bad != 0, 0 );
    if (a) check( "free", NCryptFreeObject( a ), 0 ); if (b) NCryptFreeObject( b ); if (pub) NCryptFreeObject( pub );
    printf( "%d checks, %d failed\n", checks, failed );
    return failed;
}
