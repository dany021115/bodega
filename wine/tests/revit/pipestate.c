/* A server pipe nobody has connected to yet: DisconnectNamedPipe must succeed, as SqlUserInstance.dll (SQL LocalDB) expects. */
#include <windows.h>
#include <stdio.h>
static int bad, n;
static void ck(int ok, const char *what){ n++; if(!ok) bad++; printf("%s %s (err %lu)\n", ok?"ok  ":"FAIL", what, GetLastError()); }
#define P "\\\\.\\pipe\\bodega_pipestate"
int main(void){
  HANDLE s = CreateNamedPipeA(P, PIPE_ACCESS_DUPLEX|FILE_FLAG_OVERLAPPED, PIPE_TYPE_BYTE, 1, 1024, 1024, 0, NULL), c;
  OVERLAPPED o = {0}; DWORD got; BOOL r;
  ck(s != INVALID_HANDLE_VALUE, "create");
  SetLastError(0); ck(DisconnectNamedPipe(s), "disconnect a pipe that waits for its first client");
  SetLastError(0); r = DisconnectNamedPipe(s); ck(!r && GetLastError()==ERROR_PIPE_NOT_CONNECTED, "a second disconnect says not connected");
  SetLastError(0); c = CreateFileA(P, GENERIC_READ|GENERIC_WRITE, 0, NULL, OPEN_EXISTING, 0, NULL);
  ck(c == INVALID_HANDLE_VALUE && GetLastError()==ERROR_PIPE_BUSY, "no client gets in while disconnected");
  if (c != INVALID_HANDLE_VALUE) CloseHandle(c);
  o.hEvent = CreateEventA(NULL, TRUE, FALSE, NULL);
  SetLastError(0); r = ConnectNamedPipe(s, &o); ck(!r && GetLastError()==ERROR_IO_PENDING, "listen again");
  SetLastError(0); ck(DisconnectNamedPipe(s), "disconnect with a listen pending");
  ck(WaitForSingleObject(o.hEvent, 2000)==WAIT_OBJECT_0, "the pending listen ends");
  SetLastError(0); r = GetOverlappedResult(s, &o, &got, FALSE); ck(!r && GetLastError()==ERROR_PIPE_NOT_CONNECTED, "the pending listen says not connected");
  ResetEvent(o.hEvent); SetLastError(0); r = ConnectNamedPipe(s, &o); ck(!r && GetLastError()==ERROR_IO_PENDING, "listen a third time");
  c = CreateFileA(P, GENERIC_READ|GENERIC_WRITE, 0, NULL, OPEN_EXISTING, 0, NULL); ck(c != INVALID_HANDLE_VALUE, "a client connects");
  ck(WaitForSingleObject(o.hEvent, 2000)==WAIT_OBJECT_0, "the listen completes");
  { char b[4]={0}; DWORD w; ck(WriteFile(c,"hey",3,&w,NULL)&&w==3,"client writes"); ResetEvent(o.hEvent);
    r=ReadFile(s,b,3,NULL,&o); if(!r&&GetLastError()==ERROR_IO_PENDING) r=TRUE; ck(r&&GetOverlappedResult(s,&o,&got,TRUE)&&got==3&&!memcmp(b,"hey",3),"server reads it"); }
  ck(DisconnectNamedPipe(s), "disconnect a connected pipe");
  CloseHandle(c); CloseHandle(s);
  printf("%d of %d failed\n", bad, n); return bad;
}
