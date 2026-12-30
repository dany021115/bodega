/* ECDSA signs a hash of any length: a short one is a smaller number, of a long one only the first bits count
 * (FIPS 186-4, 6.4). Revit signs the MD5 (16 bytes) of each part of a file it saves, with a P-256 key.
 * Key: RFC 6979, A.2.5. MD5SIG and LONGSIG were made with OpenSSL (known.h). */
#include <windows.h>
#include <stdio.h>
#include <bcrypt.h>
#include <ncrypt.h>
#include "ecshort_known.h"
static int failed, checks;
static void check( const char *what, DWORD got, DWORD want )
{ checks++; if (got != want) failed++; printf( "%s %s: %#lx, expected %#lx\n", got == want ? "ok    " : "FAILED", what, got, want ); }
static void unhex( const char *s, BYTE *out ) { unsigned v; for (; *s; s += 2) { sscanf( s, "%2x", &v ); *out++ = v; } }
#define X "60FED4BA255A9D31C961EB74C6356D68C049B8923B61FA6CE669622E60F29FB6"
#define Y "7903FE1008B8BC99A41AE9E95628BC64F2F1B20C2D7E9F5177A3C294D4462299"
#define D "C9AFA9D845BA75166B5C215767B1D6934E50C3DB36E89B127B8A622B120F6721"
int main(void)
{
    NCRYPT_PROV_HANDLE prov = 0; NCRYPT_KEY_HANDLE a = 0; BYTE priv[104], md5[16], sig[132], known[64], padded[64], hash[64], big[256];
    static const WCHAR *algs[] = { BCRYPT_ECDSA_P384_ALGORITHM, BCRYPT_ECDSA_P521_ALGORITHM }; static const DWORD sizes[] = { 16, 24, 40, 50, 64 };
    DWORD len, i, j, k; char what[100];
    setvbuf( stdout, NULL, _IONBF, 0 );
    ((BCRYPT_ECCKEY_BLOB *)priv)->dwMagic = BCRYPT_ECDSA_PRIVATE_P256_MAGIC; ((BCRYPT_ECCKEY_BLOB *)priv)->cbKey = 32; unhex( X Y D, priv + 8 );
    unhex( "5E8FF9BF55BA3508199D22E984129BE6", md5 );
    NCryptOpenStorageProvider( &prov, MS_KEY_STORAGE_PROVIDER, 0 );
    check( "import the key", NCryptImportKey( prov, 0, BCRYPT_ECCPRIVATE_BLOB, NULL, &a, priv, sizeof(priv), NCRYPT_SILENT_FLAG ), 0 );
    if (!a) return 1;
    len = 0; check( "MD5: ask for the length", NCryptSignHash( a, NULL, md5, 16, NULL, 0, &len, 0 ), 0 ); check( "MD5: length", len, 64 );
    memset( sig, 0, 64 ); len = 0; check( "MD5: sign", NCryptSignHash( a, NULL, md5, 16, sig, 64, &len, 0 ), 0 ); check( "MD5: signed length", len, 64 );
    check( "MD5: accept it", NCryptVerifySignature( a, NULL, md5, 16, sig, 64, 0 ), 0 );
    memset( padded, 0, 64 ); memcpy( padded + 16, md5, 16 );
    check( "MD5: it is the signature of the same number in 32 bytes", NCryptVerifySignature( a, NULL, padded, 32, sig, 64, 0 ), 0 );
    unhex( MD5SIG, known ); check( "MD5: accept OpenSSL's signature", NCryptVerifySignature( a, NULL, md5, 16, known, 64, 0 ), 0 );
    md5[15] ^= 1; check( "MD5: refuse another hash", NCryptVerifySignature( a, NULL, md5, 16, known, 64, 0 ), NTE_BAD_SIGNATURE ); md5[15] ^= 1;
    known[40] ^= 1; check( "MD5: refuse a changed signature", NCryptVerifySignature( a, NULL, md5, 16, known, 64, 0 ), NTE_BAD_SIGNATURE );
    for (i = 0; i < 40; i++) hash[i] = i + 1;
    unhex( LONGSIG, known ); check( "40 bytes: accept OpenSSL's signature", NCryptVerifySignature( a, NULL, hash, 40, known, 64, 0 ), 0 );
    hash[35] ^= 1; check( "40 bytes: the last ones do not count", NCryptVerifySignature( a, NULL, hash, 40, known, 64, 0 ), 0 );
    hash[31] ^= 1; check( "40 bytes: the first 32 do", NCryptVerifySignature( a, NULL, hash, 40, known, 64, 0 ), NTE_BAD_SIGNATURE );
    for (i = 0; i < 2; i++)
    {
        BCRYPT_ALG_HANDLE alg = NULL; BCRYPT_KEY_HANDLE key = NULL;
        BCryptOpenAlgorithmProvider( &alg, algs[i], NULL, 0 ); BCryptGenerateKeyPair( alg, &key, i ? 521 : 384, 0 ); BCryptFinalizeKeyPair( key, 0 );
        for (j = 0; j < (i ? 3 : ARRAYSIZE(sizes)); j++) /* GnuTLS' side of Wine checks no 64 bytes for P-521 */
        {
            for (k = 0; k < 64; k++) hash[k] = k * 3 + 1;
            sprintf( what, "%s, %lu bytes: sign", i ? "P-521" : "P-384", sizes[j] );
            check( what, BCryptSignHash( key, NULL, hash, sizes[j], big, sizeof(big), &len, 0 ), 0 );
            sprintf( what, "%s, %lu bytes: accept", i ? "P-521" : "P-384", sizes[j] );
            check( what, BCryptVerifySignature( key, NULL, hash, sizes[j], big, len, 0 ), 0 ); hash[1] ^= 1;
            sprintf( what, "%s, %lu bytes: refuse another", i ? "P-521" : "P-384", sizes[j] );
            check( what, BCryptVerifySignature( key, NULL, hash, sizes[j], big, len, 0 ) != 0, 1 );
        }
    }
    printf( "%d checks, %d failed\n", checks, failed ); return failed;
}
