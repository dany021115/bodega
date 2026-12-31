/* From a file to its volume and the volume's sector size, the way SQL Server asks for it. */
#include <windows.h>
#include <winioctl.h>
#include <stdio.h>
#include <winternl.h>
typedef struct { ULONG type, chars; } DEVINFO;
static int bad,n; static void ck(int ok,const char*w,ULONG v){DWORD e=GetLastError();n++;if(!ok)bad++;printf("%s %s (%lx, err %lu)\n",ok?"ok  ":"FAIL",w,v,e);}
int main(void){ WCHAR p[300]=L"",v[80]=L"",x[80]; DWORD got=0; BOOL r; STORAGE_PROPERTY_QUERY q={0}; STORAGE_ACCESS_ALIGNMENT_DESCRIPTOR a={0}; HANDLE h;
 SetLastError(0); r=GetVolumePathNameW(L"C:\\users\\nobody\\x.mdf",p,300); ck(r&&!wcscmp(p,L"C:\\"),"volume path",r);
 SetLastError(0); r=GetVolumeNameForVolumeMountPointW(L"C:\\",v,80); ck(r&&!wcsncmp(v,L"\\\\?\\Volume{",11)&&v[wcslen(v)-1]=='\\',"volume name",r); printf("     name %ls\n",v);
 SetLastError(0); r=GetVolumeNameForVolumeMountPointW(L"C:\\",x,50); ck(r,"50 characters are room enough",r);
 SetLastError(0); r=GetVolumeNameForVolumeMountPointW(L"C:\\",x,49); ck(!r&&GetLastError()==ERROR_FILENAME_EXCED_RANGE,"49 are not",r);
 if(v[0]) v[wcslen(v)-1]=0;
 SetLastError(0); h=CreateFileW(v,0,FILE_SHARE_READ|FILE_SHARE_WRITE,NULL,OPEN_EXISTING,0,NULL); ck(h!=INVALID_HANDLE_VALUE,"the volume opens",(ULONG)(ULONG_PTR)h);
 SetLastError(0); r=GetFileType(h); ck(r==FILE_TYPE_DISK,"the volume is of type disk",r);
 { DEVINFO d={0,0}; IO_STATUS_BLOCK io; NTSTATUS st=NtQueryVolumeInformationFile(h,&io,&d,sizeof d,(FS_INFORMATION_CLASS)4); ck(!st&&d.type==7&&io.Information==8,"device type 7, a disk",d.type); ck(!st&&(d.chars&0x21)==0x20,"mounted, not removable",d.chars); st=NtQueryVolumeInformationFile(h,&io,&d,4,(FS_INFORMATION_CLASS)4); ck(st==(NTSTATUS)0xc0000004,"half a buffer is refused",st); }
 q.PropertyId=StorageAccessAlignmentProperty; q.QueryType=PropertyStandardQuery;
 SetLastError(0); r=DeviceIoControl(h,IOCTL_STORAGE_QUERY_PROPERTY,&q,sizeof q,&a,sizeof a,&got,NULL); ck(r&&got==sizeof a,"alignment property",got);
 ck(a.BytesPerLogicalSector==512,"logical sector",a.BytesPerLogicalSector); ck(a.BytesPerPhysicalSector==512||a.BytesPerPhysicalSector==4096,"physical sector",a.BytesPerPhysicalSector);
 memset(&a,0xcc,sizeof a); SetLastError(0); r=DeviceIoControl(h,IOCTL_STORAGE_QUERY_PROPERTY,&q,sizeof q,&a,8,&got,NULL); ck(r&&got==8&&a.Size==sizeof a&&a.BytesPerCacheLine==0xcccccccc,"room for the header only: its size",got);
 SetLastError(0); r=DeviceIoControl(h,IOCTL_STORAGE_QUERY_PROPERTY,&q,sizeof q,&a,4,&got,NULL); ck(!r,"less than the header is refused",r);
 { DWORD s1=0,s2=0,s3=0,s4=0; SetLastError(0); r=GetDiskFreeSpaceW(L"C:\\",&s1,&s2,&s3,&s4); memset(&a,0,sizeof a); DeviceIoControl(h,IOCTL_STORAGE_QUERY_PROPERTY,&q,sizeof q,&a,sizeof a,&got,NULL); ck(r&&s2&&s2==a.BytesPerLogicalSector,"same logical sector as GetDiskFreeSpace",s2); }
 { HANDLE c=CreateFileW(L"\\\\.\\C:",0,3,NULL,OPEN_EXISTING,0,NULL); SetLastError(0); r=GetFileType(c); ck(r==FILE_TYPE_DISK,"so is \\\\.\\C:",r); }
 printf("%d of %d failed\n",bad,n); return bad; }
