/* A user's or machine's predefined certificate stores exist without anyone making them,
 * and a certificate added to one is still there when it is opened again. */
#include <windows.h>
#include <wincrypt.h>
#include <stdio.h>
#include "certstore_cert.h"
static int bad, all;
static void check(int ok, const char *what) { DWORD e = GetLastError(); all++; if (!ok) bad++; printf("%s %s (error %08lx)\n", ok ? "ok  " : "FAIL", what, e); }
int main(void)
{
    static const WCHAR *names[] = { L"My", L"Root", L"Trust", L"CA", L"Disallowed", L"AuthRoot", L"TrustedPublisher", L"TrustedPeople" };
    static const DWORD places[] = { CERT_SYSTEM_STORE_CURRENT_USER, CERT_SYSTEM_STORE_LOCAL_MACHINE };
    char text[200]; HCERTSTORE s, o; PCCERT_CONTEXT c, f; int i, k;
    for (k = 0; k < 2; k++) for (i = 0; i < 8; i++)
    {
        SetLastError(0);
        s = CertOpenStore(CERT_STORE_PROV_SYSTEM_W, 0, 0, places[k] | CERT_STORE_OPEN_EXISTING_FLAG, names[i]);
        sprintf(text, "%s store %ls opens as an existing one", k ? "machine's" : "user's", names[i]); check(s != NULL, text);
        if (s) CertCloseStore(s, 0);
    }
    SetLastError(0);
    s = CertOpenStore(CERT_STORE_PROV_SYSTEM_W, 0, 0, places[0] | CERT_STORE_OPEN_EXISTING_FLAG, L"BodegaBogus");
    check(!s && GetLastError() == ERROR_FILE_NOT_FOUND, "a store with another name is still not found");
    c = CertCreateCertificateContext(X509_ASN_ENCODING, c_der, c_der_len); check(c != NULL, "the certificate is read");
    s = CertOpenStore(CERT_STORE_PROV_SYSTEM_W, 0, 0, places[0] | CERT_STORE_OPEN_EXISTING_FLAG, L"TrustedPublisher");
    check(s && CertAddCertificateContextToStore(s, c, CERT_STORE_ADD_REPLACE_EXISTING, NULL), "a publisher is trusted"); if (s) CertCloseStore(s, 0);
    s = CertOpenStore(CERT_STORE_PROV_SYSTEM_W, 0, 0, places[0] | CERT_STORE_OPEN_EXISTING_FLAG, L"TrustedPublisher");
    f = s ? CertFindCertificateInStore(s, X509_ASN_ENCODING, 0, CERT_FIND_EXISTING, c, NULL) : NULL;
    check(f != NULL, "the publisher is still trusted when the store is opened again");
    if (f) CertDeleteCertificateFromStore(f); if (s) CertCloseStore(s, 0);
    s = CertOpenStore(CERT_STORE_PROV_SYSTEM_W, 0, 0, places[0], L"BodegaCheck"); /* made here, so this works without 0066 */
    check(s && CertAddCertificateContextToStore(s, c, CERT_STORE_ADD_REPLACE_EXISTING, NULL), "a certificate is added to a store that stays open");
    o = CertOpenStore(CERT_STORE_PROV_SYSTEM_W, 0, 0, places[0], L"BodegaCheck");
    f = o ? CertFindCertificateInStore(o, X509_ASN_ENCODING, 0, CERT_FIND_EXISTING, c, NULL) : NULL;
    check(f != NULL, "it is there for others before that store is closed");
    if (o) CertCloseStore(o, 0);
    f = s ? CertFindCertificateInStore(s, X509_ASN_ENCODING, 0, CERT_FIND_EXISTING, c, NULL) : NULL;
    if (f) CertDeleteCertificateFromStore(f);
    o = CertOpenStore(CERT_STORE_PROV_SYSTEM_W, 0, 0, places[0], L"BodegaCheck");
    f = o ? CertFindCertificateInStore(o, X509_ASN_ENCODING, 0, CERT_FIND_EXISTING, c, NULL) : NULL;
    check(!f, "and gone for others once deleted there, before that store is closed");
    if (f) CertFreeCertificateContext(f); if (o) CertCloseStore(o, 0); if (s) CertCloseStore(s, 0);
    CertUnregisterSystemStore(L"BodegaCheck", places[0] | CERT_STORE_DELETE_FLAG);
    printf("%d of %d failed\n", bad, all); return bad;
}
