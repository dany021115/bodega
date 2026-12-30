/* Logging in as the current Windows user to a server program on the same computer, with NTLM and Negotiate.
   Expected as on Windows; and what must be refused. */
#define SECURITY_WIN32
#include <winsock2.h>
#include <windows.h>
#include <security.h>
#include <stdio.h>
static int bad,n; static void ck(int ok,const char*w,ULONG v){n++;if(!ok)bad++;printf("%s %s (%lx)\n",ok?"ok  ":"FAIL",w,v);fflush(stdout);}
typedef struct { BYTE b[4096]; ULONG n; } MSG_; static WCHAR spn[300];
static SECURITY_STATUS cli(CredHandle*c,CtxtHandle*x,const WCHAR*t,ULONG req,MSG_*in,MSG_*out,ULONG*at){ SecBuffer i={in?in->n:0,SECBUFFER_TOKEN,in?in->b:NULL},o={sizeof out->b,SECBUFFER_TOKEN,out->b}; SecBufferDesc di={0,1,&i},d={0,1,&o}; TimeStamp ts; SECURITY_STATUS s=InitializeSecurityContextW(c,in?x:NULL,(WCHAR*)t,req,0,SECURITY_NATIVE_DREP,in?&di:NULL,0,x,&d,at,&ts); out->n=o.cbBuffer; return s; }
static SECURITY_STATUS srv(CredHandle*c,CtxtHandle*x,int first,MSG_*in,MSG_*out,ULONG*at){ SecBuffer i={in->n,SECBUFFER_TOKEN,in->b},o={sizeof out->b,SECBUFFER_TOKEN,out->b}; SecBufferDesc di={0,1,&i},d={0,1,&o}; TimeStamp ts; SECURITY_STATUS s=AcceptSecurityContext(c,first?NULL:x,&di,ASC_REQ_CONNECTION|ASC_REQ_INTEGRITY,SECURITY_NATIVE_DREP,x,&d,at,&ts); out->n=o.cbBuffer; return s; }
static BOOL me(HANDLE t){ BYTE a[256],b[256]; DWORD l; HANDLE p; BOOL r; OpenProcessToken(GetCurrentProcess(),TOKEN_QUERY,&p); r=GetTokenInformation(t,TokenUser,a,256,&l)&&GetTokenInformation(p,TokenUser,b,256,&l)&&EqualSid(((TOKEN_USER*)a)->User.Sid,((TOKEN_USER*)b)->User.Sid); CloseHandle(p); return r; }
static void one(WCHAR *pkg){ CredHandle cc,sc; CtxtHandle x={0},y={0},z={0}; MSG_ t1,t2,t3,t4,m; ULONG at=0,sat=0,req=ISC_REQ_CONNECTION|ISC_REQ_INTEGRITY; TimeStamp ts; SECURITY_STATUS s; HANDLE tok=NULL; int i; ULONG k; char lbl[80];
 printf("-- %ls\n",pkg);
 s=AcquireCredentialsHandleW(NULL,pkg,SECPKG_CRED_OUTBOUND,NULL,NULL,NULL,NULL,&cc,&ts); ck(!s,"client credentials",s); s=AcquireCredentialsHandleW(NULL,pkg,SECPKG_CRED_INBOUND,NULL,NULL,NULL,NULL,&sc,&ts); ck(!s,"server credentials",s);
 s=cli(&cc,&x,spn,req,NULL,&t1,&at); ck(s==SEC_I_CONTINUE_NEEDED&&t1.n>=32,"client begins",s); if(s!=SEC_I_CONTINUE_NEEDED) return;
 ck(!memcmp(t1.b,"NTLMSSP",8),"an NTLM message",t1.b[0]);
 s=srv(&sc,&y,1,&t1,&t2,&sat); ck(s==SEC_I_CONTINUE_NEEDED,"server challenges",s); if(s!=SEC_I_CONTINUE_NEEDED) return;
 s=cli(&cc,&x,spn,req,&t2,&t3,&at); ck(!s,"client answers",s); if(s) return; ck((at&ISC_RET_INTEGRITY)!=0,"client is told: signing",at);
 /* refused: any changed byte, in fresh contexts for the same challenge */
 { int let=0; ULONG where=0; for(k=0;k<t3.n;k++){ CtxtHandle x2={0},y2={0}; MSG_ a,b,c; ULONG q; if(cli(&cc,&x2,spn,req,NULL,&a,&q)!=SEC_I_CONTINUE_NEEDED||srv(&sc,&y2,1,&a,&b,&q)!=SEC_I_CONTINUE_NEEDED||cli(&cc,&x2,spn,req,&b,&c,&q)){let++;break;} c.b[k]^=0x40; s=srv(&sc,&y2,0,&c,&m,&q); if(s==SEC_E_OK||s==SEC_I_CONTINUE_NEEDED){let++;where=k;} DeleteSecurityContext(&x2);DeleteSecurityContext(&y2);} ck(!let,"any changed byte of the answer is refused",where); }
 { CtxtHandle x2={0},y2={0}; MSG_ a,b,c; ULONG q; cli(&cc,&x2,spn,req,NULL,&a,&q); srv(&sc,&y2,1,&a,&b,&q); s=srv(&sc,&y2,0,&t3,&m,&q); ck(s==SEC_E_LOGON_DENIED,"an answer to another challenge is refused",s); s=cli(&cc,&x2,spn,req,&b,&c,&q); s=srv(&sc,&y2,0,&c,&m,&q); ck(s!=SEC_E_OK,"after a refusal the good answer is too late",s); DeleteSecurityContext(&x2);DeleteSecurityContext(&y2); }
 { CtxtHandle x2={0},y2={0}; MSG_ a,b,c; ULONG q; cli(&cc,&x2,spn,req,NULL,&a,&q); srv(&sc,&y2,1,&a,&b,&q); b.b[24]^=1; s=cli(&cc,&x2,spn,req,&b,&c,&q); ck(s!=SEC_E_OK,"the client refuses a changed challenge",s); DeleteSecurityContext(&x2);DeleteSecurityContext(&y2); }
 { CtxtHandle y2={0}; MSG_ c; ULONG q; srv(&sc,&y2,1,&t1,&m,&q); memset(&c,0,sizeof c); memcpy(c.b,"NTLMSSP",8); c.b[8]=3; c.n=t3.n; s=srv(&sc,&y2,0,&c,&m,&q); ck(s!=SEC_E_OK&&s!=SEC_I_CONTINUE_NEEDED,"an empty answer is refused",s); DeleteSecurityContext(&y2); }
 for(i=0;i<3;i++){ CtxtHandle y2={0}; MSG_ c; ULONG q,cut=i==0?0:i==1?12:t3.n-1; c=t3; c.n=cut; srv(&sc,&y2,1,&t1,&m,&q); s=srv(&sc,&y2,0,&c,&m,&q); sprintf(lbl,"an answer cut to %lu bytes is refused",cut); ck(s!=SEC_E_OK&&s!=SEC_I_CONTINUE_NEEDED,lbl,s); DeleteSecurityContext(&y2); }
 for(i=0;i<5;i++){ static const WCHAR *far_[]={L"HTTP/example.com",L"example.com",L"MSSQLSvc/localhost.example.com:1433",NULL,L""}; CtxtHandle x2={0}; MSG_ a; ULONG q; s=cli(&cc,&x2,far_[i],req,NULL,&a,&q); sprintf(lbl,"not used for \"%ls\"",far_[i]?far_[i]:L"(no name)"); ck(s!=SEC_E_OK&&s!=SEC_I_CONTINUE_NEEDED,lbl,s); }
 s=srv(&sc,&y,0,&t3,&t4,&sat); ck(!s,"server lets the user in",s); if(s) return; ck((sat&ASC_RET_INTEGRITY)!=0,"server is told: signing",sat);
 s=QuerySecurityContextToken(&y,&tok); ck(!s&&me(tok),"the context's token is this user's",s); if(tok)CloseHandle(tok);
 s=ImpersonateSecurityContext(&y); { HANDLE h=NULL; BOOL r=OpenThreadToken(GetCurrentThread(),TOKEN_QUERY,TRUE,&h); ck(!s&&r&&me(h),"the server acts as this user",s); if(h)CloseHandle(h);} s=RevertSecurityContext(&y); { HANDLE h=NULL; ck(!s&&!OpenThreadToken(GetCurrentThread(),TOKEN_QUERY,TRUE,&h),"and stops",s); }
 { SecPkgContext_NamesW nm={0}; WCHAR u[200]; DWORD l=200; GetUserNameW(u,&l); s=QueryContextAttributesW(&y,SECPKG_ATTR_NAMES,&nm); { WCHAR *b=nm.sUserName?wcschr(nm.sUserName,'\\'):NULL; ck(!s&&b&&!lstrcmpiW(b+1,u),"the user's name, with its domain",s);} }
 { SecPkgContext_SessionKey k1={0},k2={0}; QueryContextAttributesW(&x,SECPKG_ATTR_SESSION_KEY,&k1); QueryContextAttributesW(&y,SECPKG_ATTR_SESSION_KEY,&k2); { static BYTE zero[16]; ck(k1.SessionKeyLength==16&&k2.SessionKeyLength==16&&!memcmp(k1.SessionKey,k2.SessionKey,16)&&memcmp(k1.SessionKey,zero,16),"both have the same key",k1.SessionKeyLength);} }
 for(i=0;i<4;i++){ CtxtHandle *a=i&1?&y:&x,*b=i&1?&x:&y; char d[]="twenty bytes of text"; BYTE g[16]; SecBuffer sb[2]={{20,SECBUFFER_DATA,d},{16,SECBUFFER_TOKEN,g}}; SecBufferDesc sd={0,2,sb}; ULONG q; s=MakeSignature(a,0,&sd,0); if(!s) s=VerifySignature(b,&sd,0,&q); sprintf(lbl,"signature %d, %s",i,i&1?"server to client":"client to server"); ck(!s,lbl,s); if(i==3){ s=MakeSignature(a,0,&sd,0); d[3]^=1; s=VerifySignature(b,&sd,0,&q); ck(s==SEC_E_MESSAGE_ALTERED,"changed text is noticed",s);} }
 DeleteSecurityContext(&x);DeleteSecurityContext(&y); (void)z;
 { CtxtHandle a={0},b={0}; MSG_ p,q_,r_,e; ULONG q; ULONG rq=req|ISC_REQ_CONFIDENTIALITY; cli(&cc,&a,spn,rq,NULL,&p,&q); srv(&sc,&b,1,&p,&q_,&q); cli(&cc,&a,spn,rq,&q_,&r_,&q); s=srv(&sc,&b,0,&r_,&e,&q); for(i=0;i<4&&!s;i++){ CtxtHandle *f=i&1?&b:&a,*g=i&1?&a:&b; char d[]="twenty bytes of text"; BYTE t[16]; SecBuffer sb[2]={{20,SECBUFFER_DATA,d},{16,SECBUFFER_TOKEN,t}}; SecBufferDesc sd={0,2,sb}; ULONG w; s=EncryptMessage(f,0,&sd,0); if(!s&&!memcmp(d,"twenty",6)) s=-1; if(!s) s=DecryptMessage(g,&sd,0,&w); if(!s&&memcmp(d,"twenty bytes of text",20)) s=-2; } ck(!s,"sealed messages both ways",s); DeleteSecurityContext(&a);DeleteSecurityContext(&b); }
 FreeCredentialsHandle(&cc);FreeCredentialsHandle(&sc); }
int main(int c,char**v){ WCHAR h[256]; DWORD l=256; WSADATA w; char nm[256]; struct hostent *e; int i; 
 WSAStartup(0x202,&w); gethostname(nm,256); e=gethostbyname(nm); _snwprintf(spn,300,L"MSSQLSvc/%hs:pipelocaldb#1\\tsql\\query",e?e->h_name:nm); 
 GetComputerNameExW(ComputerNameDnsFullyQualified,h,&l); printf("names: like SQL %s, like Windows %s\n",e&&strchr(e->h_name,'.')?"with a domain":"plain",wcschr(h,'.')?"with a domain":"plain");
 one(L"NTLM"); one(L"Negotiate");
 { static const WCHAR *f[]={L"cifs/%ls",L"HOST/%ls:445",L"%ls"}; for(i=0;i<3;i++){ CredHandle cc; TimeStamp ts; CtxtHandle x={0}; MSG_ a; ULONG q; WCHAR t[300]; char lbl[60]; SECURITY_STATUS s; l=256; GetComputerNameW(h,&l); _snwprintf(t,300,f[i],i==0?L"localhost":h); AcquireCredentialsHandleW(NULL,L"NTLM",SECPKG_CRED_OUTBOUND,NULL,NULL,NULL,NULL,&cc,&ts); s=cli(&cc,&x,t,ISC_REQ_CONNECTION,NULL,&a,&q); sprintf(lbl,"used for this computer, form %d",i); ck(s==SEC_I_CONTINUE_NEEDED,lbl,s); } }
 printf("%d of %d failed\n",bad,n); return bad; }
