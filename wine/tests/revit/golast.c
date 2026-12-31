/* A program that clears LastErrorValue in the TEB itself (Go does, before every call) sees 0 after a
 * call that succeeds; code that reads gs:[0x68] directly still sees the error of a call that fails. */
#include <windows.h>
#include <stdio.h>
#include <intrin.h>
static int failed, checks;
static DWORD *teb_err(void) { return (DWORD *)(__readgsqword( 0x30 ) + 0x68); }
static void check( const char *what, DWORD got, DWORD want )
{
    checks++; if (got != want) failed++;
    printf( "%s %s: %lu, expected %lu\n", got == want ? "ok    " : "FAILED", what, got, want );
}
int main(void)
{
    char path[MAX_PATH], buf[16]; WCHAR env[8]; LARGE_INTEGER zero = {{ 0 }}, pos; DWORD n, e, i, bad = 0; HANDLE f; BOOL r;
    setvbuf( stdout, NULL, _IONBF, 0 );
    GetTempPathA( sizeof(path) - 16, path ); strcat( path, "golast.tmp" );
    f = CreateFileA( path, GENERIC_READ | GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, 0, NULL );
    /* what bbolt does in Autodesk's licensing service: a variable that is not set, then a write */
    GetEnvironmentVariableW( L"GOLAST_NOT_SET", env, 8 );
    check( "a missing variable sets the error", GetLastError(), ERROR_ENVVAR_NOT_FOUND );
    *teb_err() = 0; r = SetFilePointerEx( f, zero, &pos, FILE_CURRENT ); e = *teb_err();
    check( "SetFilePointerEx succeeds", r, TRUE ); check( "error after SetFilePointerEx", e, 0 );
    GetEnvironmentVariableW( L"GOLAST_NOT_SET", env, 8 );
    *teb_err() = 0; r = WriteFile( f, "x", 1, &n, NULL ); e = *teb_err();
    check( "WriteFile succeeds", r, TRUE ); check( "error after WriteFile", e, 0 );
    GetEnvironmentVariableW( L"GOLAST_NOT_SET", env, 8 );
    *teb_err() = 0; r = QueryPerformanceCounter( &pos ); Sleep( 1 ); check( "error after Sleep", *teb_err(), 0 );
    for (i = 0; i < 20000; i++)
    {
        SetLastError( 203 ); *teb_err() = 0; SetFilePointerEx( f, zero, &pos, FILE_CURRENT ); if (*teb_err()) bad++;
    }
    check( "wrong values in 20000 turns", bad, 0 );
    CloseHandle( f ); DeleteFileA( path );
    /* what patch 0011 is for */
    r = DeleteFileA( path );
    check( "missing file: GetLastError", GetLastError(), 2 ); check( "missing file: TEB", *teb_err(), 2 );
    check( "missing file: gs:[0x68]", __readgsdword( 0x68 ), 2 );
    SetLastError( 1234 ); Sleep( 1 ); GetFileAttributesA( "C:\\windows" );
    check( "SetLastError survives calls that succeed", GetLastError(), 1234 ); check( "the same in gs:[0x68]", __readgsdword( 0x68 ), 1234 );
    printf( "%s: %d of %d checks failed\n", failed ? "FAILED" : "OK", failed, checks );
    return failed != 0;
}
