/* The sector sizes of a file's disk, as SQL Server asks before it creates a database file. */
#include <windows.h>
#include <winternl.h>
#include <stdio.h>
typedef NTSTATUS (WINAPI *q_t)(HANDLE,IO_STATUS_BLOCK*,void*,ULONG,int);
static int bad,n; static void ck(int ok,const char*w,ULONG v){n++;if(!ok)bad++;printf("%s %s (%lx)\n",ok?"ok  ":"FAIL",w,v);}
static int pow2(ULONG v){return v&&!(v&(v-1));}
int main(void){ q_t q=(q_t)(void*)GetProcAddress(GetModuleHandleA("ntdll"),"NtQueryVolumeInformationFile"); ULONG i[8]; IO_STATUS_BLOCK io={0}; NTSTATUS s; DWORD a,b,c,d; HANDLE h;
 h=CreateFileA("C:\\bodega_sector.tmp",GENERIC_READ|GENERIC_WRITE,0,NULL,CREATE_ALWAYS,FILE_FLAG_DELETE_ON_CLOSE|FILE_FLAG_NO_BUFFERING,NULL); memset(i,0xcc,sizeof i);
 GetDiskFreeSpaceA("C:\\",&a,&b,&c,&d); s=q(h,&io,i,28,11); ck(s==0,"answered",s); ck(io.Information==28,"28 bytes",io.Information); ck(i[7]==0xcccccccc,"writes no further",i[7]);
 ck(i[0]==b,"the logical sector is the one of GetDiskFreeSpace",i[0]); ck(pow2(i[1])&&i[1]>=i[0]&&i[1]<=4096,"physical sector, at most 4096",i[1]); ck(i[3]>=i[0]&&i[3]<=4096&&pow2(i[3]),"effective sector",i[3]); ck((i[4]&3)==3&&!i[5]&&!i[6],"aligned",i[4]);
 s=q(h,&io,i,27,11); ck(s!=0,"too small a buffer is refused",s); printf("%d of %d failed\n",bad,n); return bad; }
