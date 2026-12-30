/* The thread id that x64 code reads straight from the TEB, gs:[0x48], is the thread's own, always. */
#include <windows.h>
#include <stdio.h>
#include <intrin.h>
static int failed, checks;
static void check( const char *what )
{
    ULONG64 slot = __readgsqword( 0x48 );
    DWORD id = GetCurrentThreadId();
    int ok = slot == id && __readgsqword( 0x48 ) == id;
    checks++; if (!ok) failed++;
    printf( "%s %s: gs:[0x48]=%llx, thread id %lx\n", ok ? "ok    " : "FAILED", what, slot, id );
}
static BOOL CALLBACK monitor( HMONITOR m, HDC dc, RECT *r, LPARAM l ) { check( "inside a monitor callback" ); return FALSE; }
static LRESULT CALLBACK proc( HWND w, UINT m, WPARAM wp, LPARAM lp )
{
    if (m == WM_USER) check( "inside a window procedure" );
    return DefWindowProcA( w, m, wp, lp );
}
static LONG CALLBACK handler( EXCEPTION_POINTERS *e )
{
    if (e->ExceptionRecord->ExceptionCode != 0xe0001234) return EXCEPTION_CONTINUE_SEARCH;
    check( "inside an exception handler" );
    return EXCEPTION_CONTINUE_EXECUTION;
}
static HANDLE ping, pong;
static DWORD WINAPI thread( void *arg )
{
    int i, bad = 0;
    check( "second thread, at start" );
    for (i = 0; i < 20000; i++)
    {
        WaitForSingleObject( ping, INFINITE );
        if (__readgsqword( 0x48 ) != GetCurrentThreadId()) bad++;
        SetEvent( pong );
    }
    printf( "second thread: %d of 20000 waits left another value\n", bad );
    checks++; if (bad) failed++;
    check( "second thread, after the waits" );
    return 0;
}
int main(void)
{
    WNDCLASSA c = { 0 };
    CRITICAL_SECTION cs;
    HANDLE t, f;
    HWND w;
    int i, bad = 0;
    char buf[64]; DWORD n;

    setvbuf( stdout, NULL, _IONBF, 0 );
    check( "main thread, at start" );
    Sleep( 5 ); check( "after Sleep" );
    f = CreateFileA( "C:\\windows\\win.ini", GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, 0, NULL );
    ReadFile( f, buf, sizeof(buf), &n, NULL ); CloseHandle( f ); check( "after reading a file" );
    EnumDisplayMonitors( 0, NULL, monitor, 0 ); check( "after EnumDisplayMonitors" );
    c.lpfnWndProc = proc; c.lpszClassName = "gsslot"; RegisterClassA( &c );
    w = CreateWindowA( "gsslot", "", 0, 0, 0, 10, 10, HWND_MESSAGE, 0, 0, 0 );
    SendMessageA( w, WM_USER, 0, 0 ); check( "after a window procedure" );
    AddVectoredExceptionHandler( 1, handler );
    RaiseException( 0xe0001234, 0, 0, NULL ); check( "after an exception" );
    ping = CreateEventA( 0, 0, 0, 0 ); pong = CreateEventA( 0, 0, 0, 0 );
    InitializeCriticalSection( &cs );
    t = CreateThread( 0, 0, thread, 0, 0, 0 );
    for (i = 0; i < 20000; i++)
    {
        SetEvent( ping ); WaitForSingleObject( pong, INFINITE );
        EnterCriticalSection( &cs ); LeaveCriticalSection( &cs );
        if (__readgsqword( 0x48 ) != GetCurrentThreadId()) bad++;
    }
    WaitForSingleObject( t, INFINITE );
    printf( "main thread: %d of 20000 waits left another value\n", bad );
    checks++; if (bad) failed++;
    SetLastError( 1234 ); Sleep( 1 );
    checks++; if (GetLastError() != 1234) { failed++; printf( "FAILED last error lost\n" ); }
    printf( "%s: %d of %d checks failed\n", failed ? "FAILED" : "OK", failed, checks );
    return failed != 0;
}
