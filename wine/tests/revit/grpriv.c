/* TokenGroupsAndPrivileges: SQL Server asks it for each Windows login. Expected as on Windows: the user first, then the groups. */
#include <windows.h>
#include <stdio.h>
static int bad,n; static void ck(int ok,const char*w,ULONG v){DWORD e=GetLastError();n++;if(!ok)bad++;printf("%s %s (%lx, err %lu)\n",ok?"ok  ":"FAIL",w,v,e);}
static void one(HANDLE t,const char*name){ static BYTE b[8192],u_[512],g_[8192],p_[4096]; TOKEN_GROUPS_AND_PRIVILEGES *a=(void*)b; TOKEN_USER*u=(void*)u_; TOKEN_GROUPS*g=(void*)g_; TOKEN_PRIVILEGES*p=(void*)p_; TOKEN_STATISTICS st; DWORD need=0,len,i,sids=0; BOOL r; int ok;
 printf("-- %s\n",name); GetTokenInformation(t,TokenUser,u,sizeof u_,&len); GetTokenInformation(t,TokenGroups,g,sizeof g_,&len); GetTokenInformation(t,TokenPrivileges,p,sizeof p_,&len); GetTokenInformation(t,TokenStatistics,&st,sizeof st,&len);
 SetLastError(0); r=GetTokenInformation(t,TokenGroupsAndPrivileges,NULL,0,&need); ck(!r&&GetLastError()==ERROR_INSUFFICIENT_BUFFER,"no buffer: too small",r); ck(need>sizeof *a&&need<sizeof b-16,"says how much room",need); if(need<=sizeof *a||need>=sizeof b-16) return;
 memset(b,0xcc,sizeof b); SetLastError(0); r=GetTokenInformation(t,TokenGroupsAndPrivileges,b,need-1,&len); ck(!r&&GetLastError()==ERROR_INSUFFICIENT_BUFFER&&len==need,"one byte less: too small",len);
 memset(b,0xcc,sizeof b); SetLastError(0); r=GetTokenInformation(t,TokenGroupsAndPrivileges,b,need,&len); ck(r&&len==need,"exact room",len); if(!r) return; ck(b[need]==0xcc,"writes no further",b[need]);
 ck(a->SidCount==g->GroupCount+1,"the user and all the groups",a->SidCount); if(a->SidCount!=g->GroupCount+1) return;
 ck((BYTE*)a->Sids>=b+sizeof *a&&(BYTE*)(a->Sids+a->SidCount)<=b+need,"list inside the buffer",0);
 for(ok=1,i=0;i<a->SidCount;i++){ BYTE*s=a->Sids[i].Sid; if(s<b||s+8>b+need||s+GetLengthSid(s)>b+need) ok=0; else sids+=GetLengthSid(s);} ck(ok,"every sid inside the buffer",i); if(!ok) return;
 ck(EqualSid(a->Sids[0].Sid,u->User.Sid)&&a->Sids[0].Attributes==u->User.Attributes,"the user is the first",a->Sids[0].Attributes);
 for(ok=1,i=0;i<g->GroupCount;i++) if(!EqualSid(a->Sids[i+1].Sid,g->Groups[i].Sid)||a->Sids[i+1].Attributes!=g->Groups[i].Attributes) ok=0; ck(ok,"then the groups, as in TokenGroups",i);
 ck(a->SidLength==a->SidCount*sizeof(SID_AND_ATTRIBUTES)+sids,"length of the sids",a->SidLength);
 ck(!a->RestrictedSidCount&&!a->RestrictedSidLength&&!a->RestrictedSids,"no restricting sids",a->RestrictedSidCount);
 ck(a->PrivilegeCount==p->PrivilegeCount&&a->PrivilegeCount&&a->PrivilegeLength==a->PrivilegeCount*sizeof(LUID_AND_ATTRIBUTES),"count of privileges",a->PrivilegeCount);
 ck((BYTE*)a->Privileges>=b+sizeof *a&&(BYTE*)(a->Privileges+p->PrivilegeCount)<=b+need&&!memcmp(a->Privileges,p->Privileges,p->PrivilegeCount*sizeof(LUID_AND_ATTRIBUTES)),"the privileges, as in TokenPrivileges",0);
 ck(!memcmp(&a->AuthenticationId,&st.AuthenticationId,sizeof(LUID)),"the logon session",a->AuthenticationId.LowPart); }
int main(void){ HANDLE t=0,i=0,d=0; BYTE b[64]; DWORD len; BOOL r;
 OpenProcessToken(GetCurrentProcess(),TOKEN_QUERY|TOKEN_DUPLICATE,&t); one(t,"this program's token"); DuplicateToken(t,SecurityImpersonation,&i); one(i,"a copy to act as the user");
 SetLastError(0); r=GetTokenInformation((HANDLE)0xdead0,TokenGroupsAndPrivileges,b,sizeof b,&len); ck(!r&&GetLastError()==ERROR_INVALID_HANDLE,"a bad handle",r);
 OpenProcessToken(GetCurrentProcess(),TOKEN_DUPLICATE,&d); SetLastError(0); r=GetTokenInformation(d,TokenGroupsAndPrivileges,b,sizeof b,&len); ck(!r&&GetLastError()==ERROR_ACCESS_DENIED,"a handle without the right to ask",r);
 printf("%d of %d failed\n",bad,n); return bad; }
