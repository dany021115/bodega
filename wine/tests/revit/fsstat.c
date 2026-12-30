/* FSCTL_FILESYSTEM_GET_STATISTICS on a file: SQL Server reads the type of the file system from it. */
#include <windows.h>
#include <stdio.h>
static int bad,n; static void ck(int ok,const char*w,ULONG v){DWORD e=GetLastError();n++;if(!ok)bad++;printf("%s %s (%lx, err %lu)\n",ok?"ok  ":"FAIL",w,v,e);}
int main(void){ static BYTE b[65536]; WORD *w=(WORD*)b; DWORD *d=(DWORD*)b,got=0,full,i; BOOL r; SYSTEM_INFO si; char fs[32]=""; HANDLE h=CreateFileA("C:\\bodega_fsstat.tmp",GENERIC_READ|GENERIC_WRITE,0,NULL,CREATE_ALWAYS,FILE_FLAG_DELETE_ON_CLOSE,NULL);
 GetSystemInfo(&si); GetVolumeInformationA("C:\\",NULL,0,NULL,NULL,NULL,fs,32); memset(b,0xcc,sizeof b); SetLastError(0);
 r=DeviceIoControl(h,0x90060,NULL,0,b,sizeof b,&got,NULL); full=got; ck(r,"answered",got); ck(w[0]==1&&!strcmp(fs,"NTFS"),"NTFS, as GetVolumeInformation says",w[0]); ck(w[1]==1,"version 1",w[1]);
 ck(d[1]>=56&&d[1]%64==0,"entry in blocks of 64",d[1]); ck(r&&got==d[1]*si.dwNumberOfProcessors,"one entry for each processor",got);
 for(i=0;r&&i<si.dwNumberOfProcessors&&*(WORD*)(b+i*d[1])==1;i++); ck(r&&i==si.dwNumberOfProcessors,"every entry filled",i); ck(b[full]==0xcc,"writes no further",b[full]);
 memset(b,0xcc,sizeof b); SetLastError(0); got=0; r=DeviceIoControl(h,0x90060,NULL,0,b,56,&got,NULL); ck(!r&&GetLastError()==ERROR_MORE_DATA&&w[0]==1&&b[56]==0xcc,"room for the first part: more data",got);
 SetLastError(0); r=DeviceIoControl(h,0x90060,NULL,0,b,55,&got,NULL); ck(!r&&GetLastError()==ERROR_INSUFFICIENT_BUFFER,"too small",got);
 SetLastError(0); r=DeviceIoControl((HANDLE)0xdead0,0x90060,NULL,0,b,4096,&got,NULL); ck(!r&&GetLastError()==ERROR_INVALID_HANDLE,"a bad handle",got);
 printf("%d of %d failed\n",bad,n); return bad; }
