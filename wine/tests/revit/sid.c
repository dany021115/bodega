/* NT SERVICE\name <-> SID for installed services, as Windows does; SQL Server needs it for SQLWriter. */
#include <windows.h>
#include <sddl.h>
#include <stdio.h>
#include <wchar.h>
static int bad,n; static void ck(int ok,const char*w){DWORD e=GetLastError();n++;if(!ok)bad++;printf("%s %s (err %lu)\n",ok?"ok  ":"FAIL",w,e);}
#define SQLW L"S-1-5-80-1402415987-66678372-3059512406-1823130485-2345841878"
int main(void){ PSID s,t; WCHAR a[300],d[300]; DWORD al=300,dl=300,ql; BYTE q[100]; SID_NAME_USE u=0; BOOL r; HANDLE h; HKEY k; BYTE b[200]; WCHAR me[600];
 RegCreateKeyW(HKEY_LOCAL_MACHINE,L"System\\CurrentControlSet\\Services\\BodegaProbeSvc",&k); RegCloseKey(k);
 ql=100;dl=300;SetLastError(0); r=LookupAccountNameW(NULL,L"nt service\\bodegaprobesvc",q,&ql,d,&dl,&u); ck(r&&u==SidTypeWellKnownGroup&&!lstrcmpW(d,L"NT SERVICE")&&dl==10&&ql==32,"name to SID, any case");
 al=dl=300;SetLastError(0); if(r) r=LookupAccountSidW(NULL,q,a,&al,d,&dl,&u); ck(r&&!lstrcmpW(a,L"BodegaProbeSvc")&&!lstrcmpW(d,L"NT SERVICE")&&u==SidTypeWellKnownGroup&&al==14,"SID back to name, as in the registry");
 if(r){ al=dl=0; SetLastError(0); r=LookupAccountSidW(NULL,q,NULL,&al,NULL,&dl,&u); ck(!r&&GetLastError()==ERROR_INSUFFICIENT_BUFFER&&al==15&&dl==11,"sizes with the end of string"); }
 ql=dl=0; SetLastError(0); r=LookupAccountNameW(NULL,L"NT SERVICE\\BodegaProbeSvc",NULL,&ql,NULL,&dl,&u); ck(!r&&GetLastError()==ERROR_INSUFFICIENT_BUFFER&&ql==32&&dl==11,"sizes from the name");
 RegDeleteKeyW(HKEY_LOCAL_MACHINE,L"System\\CurrentControlSet\\Services\\BodegaProbeSvc");
 ql=100;dl=300;SetLastError(0); r=LookupAccountNameW(NULL,L"NT SERVICE\\BodegaProbeSvc",q,&ql,d,&dl,&u); ck(!r&&GetLastError()==ERROR_NONE_MAPPED,"a service that is not installed has no account");
 RegCreateKeyW(HKEY_LOCAL_MACHINE,L"System\\CurrentControlSet\\Services\\SQLWriter",&k); RegCloseKey(k);
 ConvertStringSidToSidW(SQLW,&s); al=dl=300;SetLastError(0); r=LookupAccountSidW(NULL,s,a,&al,d,&dl,&u); ck(r&&!lstrcmpW(a,L"SQLWriter")&&!lstrcmpW(d,L"NT SERVICE"),"the SID SQL Server asks for is SQLWriter");
 ConvertStringSidToSidW(L"S-1-5-80-1-2-3-4-5",&t); al=dl=300;SetLastError(0); r=LookupAccountSidW(NULL,t,a,&al,d,&dl,&u); ck(!r&&GetLastError()==ERROR_NONE_MAPPED,"an unknown service SID");
 ConvertStringSidToSidW(L"S-1-5-32-544",&t); al=dl=300; r=LookupAccountSidW(NULL,t,a,&al,d,&dl,&u); ck(r&&!lstrcmpW(a,L"Administrators"),"Administrators as before");
 OpenProcessToken(GetCurrentProcess(),TOKEN_QUERY,&h); GetTokenInformation(h,TokenUser,b,200,&ql); al=dl=300; r=LookupAccountSidW(NULL,((TOKEN_USER*)b)->User.Sid,a,&al,d,&dl,&u); ck(r&&u==SidTypeUser,"the user as before");
 _snwprintf(me,600,L"%ls\\%ls",d,a); ql=100;dl=300; r=LookupAccountNameW(NULL,me,q,&ql,d,&dl,&u); ck(r&&EqualSid(q,((TOKEN_USER*)b)->User.Sid),"the user's name as before");
 printf("%d of %d failed\n",bad,n); return bad; }
