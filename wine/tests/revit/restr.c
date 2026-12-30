/* TokenRestrictedSids: .NET asks it before each SQL connection with integrated security. Expected as on Windows. */
#include <windows.h>
#include <stdio.h>
static int bad,n; static void ck(int ok,const char*w,ULONG v){DWORD e=GetLastError();n++;if(!ok)bad++;printf("%s %s (%lx, err %lu)\n",ok?"ok  ":"FAIL",w,v,e);}
int main(void){ BYTE b[256]; TOKEN_GROUPS *g=(TOKEN_GROUPS*)b; DWORD len=0xdead, need=FIELD_OFFSET(TOKEN_GROUPS,Groups); HANDLE t=0; BOOL r; HRESULT (WINAPI *isr)(HANDLE);
 OpenProcessToken(GetCurrentProcess(),TOKEN_QUERY,&t);
 SetLastError(0); r=GetTokenInformation(t,TokenRestrictedSids,NULL,0,&len); ck(!r&&GetLastError()==ERROR_INSUFFICIENT_BUFFER,"no buffer: too small",r); ck(len==need,"asks for room for the count only",len);
 memset(b,0xcc,sizeof b); SetLastError(0); len=0; r=GetTokenInformation(t,TokenRestrictedSids,b,sizeof b,&len); ck(r&&len==need,"answered",len); ck(g->GroupCount==0,"no restricting sids",g->GroupCount); ck(b[need]==0xcc,"writes no further",b[need]);
 SetLastError(0); r=GetTokenInformation(t,TokenRestrictedSids,b,need,&len); ck(r,"exact room",len); SetLastError(0); r=GetTokenInformation(t,TokenRestrictedSids,b,need-1,&len); ck(!r&&GetLastError()==ERROR_INSUFFICIENT_BUFFER,"one byte less: too small",len);
 SetLastError(0); r=GetTokenInformation((HANDLE)0xdead0,TokenRestrictedSids,b,sizeof b,&len); ck(!r&&GetLastError()==ERROR_INVALID_HANDLE,"a bad handle",r);
 SetLastError(0); r=IsTokenRestricted(t); ck(!r&&!GetLastError(),"IsTokenRestricted: no",r);
 printf("%d of %d failed\n",bad,n); return bad; }
