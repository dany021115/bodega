/* Windows lists NTLM, Kerberos and Negotiate on every computer; Negotiate still signs in with NTLM without a domain. */
#define SECURITY_WIN32
#include <windows.h>
#include <security.h>
#include <stdio.h>
static int bad,n; static void ck(int ok,const char*w,long r){n++;if(!ok)bad++;printf("%s %s (%08lx)\n",ok?"ok  ":"FAIL",w,r);}
static void handshake(char *pkg){
  CredHandle cc,cs; CtxtHandle c,s; TimeStamp t; ULONG a; SECURITY_STATUS r,q=SEC_I_CONTINUE_NEEDED; int first=1,i; char b1[8192],b2[8192],w[80];
  SecBuffer i1={0,SECBUFFER_TOKEN,b2},o1={sizeof b1,SECBUFFER_TOKEN,b1},o2={sizeof b2,SECBUFFER_TOKEN,b2},i2={0,SECBUFFER_TOKEN,b1};
  SecBufferDesc di1={0,1,&i1},do1={0,1,&o1},do2={0,1,&o2},di2={0,1,&i2};
  r=AcquireCredentialsHandleA(NULL,pkg,SECPKG_CRED_OUTBOUND,NULL,NULL,NULL,NULL,&cc,&t); sprintf(w,"%s outbound credentials",pkg); ck(r==0,w,r); if(r)return;
  r=AcquireCredentialsHandleA(NULL,pkg,SECPKG_CRED_INBOUND,NULL,NULL,NULL,NULL,&cs,&t); sprintf(w,"%s inbound credentials",pkg); ck(r==0,w,r); if(r)return;
  for(i=0;i<5&&q==SEC_I_CONTINUE_NEEDED;i++){ o1.cbBuffer=sizeof b1; r=InitializeSecurityContextA(&cc,first?NULL:&c,NULL,0,0,SECURITY_NATIVE_DREP,first?NULL:&di1,0,&c,&do1,&a,&t); if(r<0)break;
    i2.cbBuffer=o1.cbBuffer; o2.cbBuffer=sizeof b2; q=AcceptSecurityContext(&cs,first?NULL:&s,&di2,0,SECURITY_NATIVE_DREP,&s,&do2,&a,&t); i1.cbBuffer=o2.cbBuffer; first=0; }
  printf("     %s handshake: client %08lx, server %08lx, rounds %d\n",pkg,r,q,i); /* compared before and after the fix */
}
int main(void){ const char *p[]={"NTLM","Kerberos","Negotiate"}; int i; SecPkgInfoA *f; SECURITY_STATUS r; CredHandle c; TimeStamp t;
  for(i=0;i<3;i++){ f=NULL; r=QuerySecurityPackageInfoA((char*)p[i],&f); ck(r==0&&f&&!lstrcmpiA(f->Name,p[i])&&f->cbMaxToken,p[i],r); if(!r)FreeContextBuffer(f);} 
  r=AcquireCredentialsHandleA(NULL,"Kerberos",SECPKG_CRED_OUTBOUND,NULL,NULL,NULL,NULL,&c,&t); printf("     Kerberos credentials without a domain: %08lx\n",r); ck(r<0,"no Kerberos credentials, and no crash",r);
  handshake("Negotiate"); handshake("NTLM"); printf("%d of %d failed\n",bad,n); return bad; }
