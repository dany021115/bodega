/* A windowless rich edit draws into a metafile. Each text record says the rectangle of its line (ETO_CLIPPED), as Windows
 * does: Revit's TextEngine.dll reads the top and bottom of the lines there, and drops texts without height. */
#define UNICODE
#define INITGUID
#include <windows.h>
#include <richedit.h>
#include <richole.h>
#include <imm.h>
#include <textserv.h>
#include <stdio.h>
#include <string>
#include <vector>
static int checks, failed;
static void check( const char *t, const char *what, bool ok, const char *more = "" ) { checks++; if (!ok) failed++; printf( "%s %s: %s %s\n", ok ? "ok    " : "FAILED", t, what, ok ? "" : more ); }
static const RECT box = { 0, 0, 600, 400 };
struct Host : ITextHost
{
    CHARFORMAT2W cf; PARAFORMAT2 pf;
    Host() { ZeroMemory( &cf, sizeof(cf) ); cf.cbSize = sizeof(cf); cf.dwMask = CFM_FACE | CFM_SIZE | CFM_CHARSET | CFM_COLOR; cf.yHeight = 240; lstrcpyW( cf.szFaceName, L"Arial" ); cf.bCharSet = DEFAULT_CHARSET; ZeroMemory( &pf, sizeof(pf) ); pf.cbSize = sizeof(pf); pf.dwMask = PFM_ALIGNMENT; pf.wAlignment = PFA_LEFT; }
    STDMETHODIMP QueryInterface( REFIID, void **p ) { *p = 0; return E_NOINTERFACE; } STDMETHODIMP_(ULONG) AddRef() { return 2; } STDMETHODIMP_(ULONG) Release() { return 1; }
    HDC WINAPI TxGetDC() { return GetDC( 0 ); } INT WINAPI TxReleaseDC( HDC h ) { return ReleaseDC( 0, h ); }
    WINBOOL WINAPI TxShowScrollBar( INT, WINBOOL ) { return FALSE; } WINBOOL WINAPI TxEnableScrollBar( INT, INT ) { return FALSE; } WINBOOL WINAPI TxSetScrollRange( INT, LONG, INT, WINBOOL ) { return FALSE; } WINBOOL WINAPI TxSetScrollPos( INT, INT, WINBOOL ) { return FALSE; }
    void WINAPI TxInvalidateRect( LPCRECT, WINBOOL ) {} void WINAPI TxViewChange( WINBOOL ) {} WINBOOL WINAPI TxCreateCaret( HBITMAP, INT, INT ) { return FALSE; } WINBOOL WINAPI TxShowCaret( WINBOOL ) { return FALSE; } WINBOOL WINAPI TxSetCaretPos( INT, INT ) { return FALSE; }
    WINBOOL WINAPI TxSetTimer( UINT, UINT ) { return FALSE; } void WINAPI TxKillTimer( UINT ) {} void WINAPI TxScrollWindowEx( INT, INT, LPCRECT, LPCRECT, HRGN, LPRECT, UINT ) {} void WINAPI TxSetCapture( WINBOOL ) {} void WINAPI TxSetFocus() {} void WINAPI TxSetCursor( HCURSOR, WINBOOL ) {}
    WINBOOL WINAPI TxScreenToClient( LPPOINT ) { return FALSE; } WINBOOL WINAPI TxClientToScreen( LPPOINT ) { return FALSE; } HRESULT WINAPI TxActivate( LONG * ) { return E_NOTIMPL; } HRESULT WINAPI TxDeactivate( LONG ) { return E_NOTIMPL; }
    HRESULT WINAPI TxGetClientRect( LPRECT r ) { *r = box; return S_OK; } HRESULT WINAPI TxGetViewInset( LPRECT r ) { SetRectEmpty( r ); return S_OK; }
    HRESULT WINAPI TxGetCharFormat( const CHARFORMATW **p ) { *p = (const CHARFORMATW *)&cf; return S_OK; } HRESULT WINAPI TxGetParaFormat( const PARAFORMAT **p ) { *p = (const PARAFORMAT *)&pf; return S_OK; }
    COLORREF WINAPI TxGetSysColor( int i ) { return GetSysColor( i ); } HRESULT WINAPI TxGetBackStyle( TXTBACKSTYLE *p ) { *p = TXTBACK_TRANSPARENT; return S_OK; } HRESULT WINAPI TxGetMaxLength( DWORD *p ) { *p = 100000; return S_OK; }
    HRESULT WINAPI TxGetScrollBars( DWORD *p ) { *p = 0; return S_OK; } HRESULT WINAPI TxGetPasswordChar( WCHAR * ) { return S_FALSE; } HRESULT WINAPI TxGetAcceleratorPos( LONG *p ) { *p = -1; return S_OK; }
    HRESULT WINAPI TxGetExtent( LPSIZEL p ) { p->cx = 15875; p->cy = 10583; return S_OK; } HRESULT WINAPI OnTxCharFormatChange( const CHARFORMATW * ) { return S_OK; } HRESULT WINAPI OnTxParaFormatChange( const PARAFORMAT * ) { return S_OK; }
    HRESULT WINAPI TxGetPropertyBits( DWORD m, DWORD *p ) { *p = (TXTBIT_RICHTEXT | TXTBIT_MULTILINE | TXTBIT_WORDWRAP) & m; return S_OK; } HRESULT WINAPI TxNotify( DWORD, void * ) { return S_OK; }
    HIMC WINAPI TxImmGetContext() { return 0; } void WINAPI TxImmReleaseContext( HIMC ) {} HRESULT WINAPI TxGetSelectionBarWidth( LONG *p ) { *p = 0; return S_OK; }
};
struct Rec { std::wstring s; DWORD opt; RECT r; int y; UINT align; int ascent; int wide, should; };
/* plays the records too, so that the font and the alignment of each text are the ones it is drawn with */
static int CALLBACK each( HDC dc, HANDLETABLE *t, const ENHMETARECORD *m, int n, LPARAM p )
{
    TEXTMETRICW tm;
    PlayEnhMetaFileRecord( dc, t, m, n );
    if (m->iType == EMR_EXTTEXTOUTW)
    {
        const EMREXTTEXTOUTW *e = (const EMREXTTEXTOUTW *)m; Rec r; r.opt = e->emrtext.fOptions; r.align = GetTextAlign( dc ) & TA_BASELINE; GetTextMetricsW( dc, &tm ); r.ascent = tm.tmAscent; r.y = e->emrtext.ptlReference.y + (r.align == TA_TOP ? r.ascent : 0);
        r.r.left = e->emrtext.rcl.left; r.r.top = e->emrtext.rcl.top; r.r.right = e->emrtext.rcl.right; r.r.bottom = e->emrtext.rcl.bottom;
        r.s.assign( (const WCHAR *)((const BYTE *)m + e->emrtext.offString), e->emrtext.nChars );
        const INT *dx = (const INT *)((const BYTE *)m + e->emrtext.offDx); SIZE sz = {}; UINT c = e->emrtext.nChars, k = r.opt & ETO_PDY ? 2 : 1;
        r.wide = 0; for (UINT i = 0; i < c; i++) r.wide += dx[i * k];
        if (r.opt & ETO_GLYPH_INDEX) GetTextExtentPointI( dc, (WORD *)r.s.data(), c, &sz ); else GetTextExtentPoint32W( dc, r.s.data(), c, &sz );
        r.should = sz.cx; ((std::vector<Rec> *)p)->push_back( r );
    }
    return 1;
}
struct In { const char *p; };
static DWORD CALLBACK feed( DWORD_PTR c, BYTE *b, LONG n, LONG *got ) { In *i = (In *)c; LONG l = (LONG)strlen( i->p ); if (l > n) l = n; memcpy( b, i->p, l ); i->p += l; *got = l; return 0; }
int main()
{
    typedef HRESULT (WINAPI *Create)( IUnknown *, ITextHost *, IUnknown ** );
    static const struct { const char *name, *rtf; int lines; int zoom; } texts[] = {
        { "one line", "{\\rtf1\\ansi{\\fonttbl{\\f0 Arial;}}\\f0\\fs24 SNOWDON TOWERS\\par}", 1 },
        { "two sizes in a line", "{\\rtf1\\ansi{\\fonttbl{\\f0 Arial;}}\\f0\\fs24 small \\fs60 BIG\\fs24  small\\par}", 1 },
        { "three lines", "{\\rtf1\\ansi{\\fonttbl{\\f0 Arial;}}\\f0\\fs24 one\\par\\fs40 two\\par\\fs24 three\\par}", 3 },
        { "list", "{\\rtf1\\ansi{\\fonttbl{\\f0 Arial;}}{\\pntext\\f0 1.\\tab}{\\*\\pn\\pnlvlbody\\pnf0\\pnindent360\\pnstart1\\pndec{\\pntxta.}}\\fi-360\\li720\\f0\\fs20 First\\par{\\pntext\\f0 2.\\tab}Second\\par}", 2 },
        { "tab", "{\\rtf1\\ansi{\\fonttbl{\\f0 Arial;}}\\f0\\fs24 left\\tab right\\par}", 1 },
        { "background colour", "{\\rtf1\\ansi{\\fonttbl{\\f0 Arial;}}{\\colortbl;\\red255\\green255\\blue0;}\\f0\\fs24 plain {\\highlight1 marked} plain\\par}", 1 },
        { "right to left", "{\\rtf1\\ansi{\\fonttbl{\\f0 Arial;}}\\f0\\fs24 \\u1488?\\u1489?\\u1490?\\par}", 1 },
        { "zoom of 4", "{\\rtf1\\ansi{\\fonttbl{\\f0 Arial;}}\\f0\\fs24 TOWERS\\par}", 1, 4 } };
    Host host; HMODULE m; Create create; const IID *iid;
    setvbuf( stdout, NULL, _IONBF, 0 ); CoInitialize( 0 ); m = LoadLibraryA( "riched20.dll" );
    create = (Create)GetProcAddress( m, "CreateTextServices" ); iid = (const IID *)GetProcAddress( m, "IID_ITextServices" );
    for (auto &t : texts)
    {
        IUnknown *u = 0; ITextServices *s = 0; LRESULT res = 0; In in = { t.rtf }; EDITSTREAM es = { (DWORD_PTR)&in, 0, feed }; std::vector<Rec> recs; HDC dc, ref = CreateCompatibleDC( 0 ); HENHMETAFILE f; RECTL b = { 0, 0, 600, 400 }; char more[200];
        if (create( 0, &host, &u ) || u->QueryInterface( *iid, (void **)&s )) { check( t.name, "create", false ); continue; }
        s->OnTxInPlaceActivate( &box ); s->TxSendMessage( EM_STREAMIN, SF_RTF, (LPARAM)&es, &res ); if (t.zoom) s->TxSendMessage( EM_SETZOOM, t.zoom, 1, &res );
        dc = CreateEnhMetaFileW( ref, NULL, NULL, NULL );
        HRESULT hr = s->TxDraw( DVASPECT_CONTENT, 0, NULL, NULL, dc, ref, &b, NULL, NULL, NULL, 0, TXTVIEW_INACTIVE );
        f = CloseEnhMetaFile( dc ); EnumEnhMetaFile( ref, f, (ENHMFENUMPROC)each, &recs, &box ); DeleteEnhMetaFile( f );
        sprintf( more, "(%#lx, %d records)", hr, (int)recs.size() ); check( t.name, "text is drawn", !hr && !recs.empty(), more );
        int bad = 0, outside = 0, lines = 0, mixed = 0, noflag = 0, nottop = 0, apart = 0; const Rec *worst = 0; LONG top = -1, bottom = -1; int base = -99999;
        for (auto &r : recs)
        {
            if (r.r.bottom <= r.r.top || r.r.right <= r.r.left) bad++; if (!(r.opt & (ETO_CLIPPED | ETO_OPAQUE))) noflag++; if (r.align != TA_TOP) nottop++; if (abs( r.wide - r.should ) > (int)r.s.size() && !(r.s.size() == 1 && strstr( t.rtf, "\\tab" ))) { apart++; if (!worst) worst = &r; }
            if (r.y <= r.r.top || r.y > r.r.bottom) outside++;
            if (r.y != base) { lines++; if (lines > 1 && r.r.top < bottom) mixed++; base = r.y; top = r.r.top; bottom = r.r.bottom; } else if (r.r.top != top || r.r.bottom != bottom) mixed++;
        }
        sprintf( more, "(%d of %d without height; first %ld,%ld,%ld,%ld)", bad, (int)recs.size(), recs.empty() ? 0 : recs[0].r.left, recs.empty() ? 0 : recs[0].r.top, recs.empty() ? 0 : recs[0].r.right, recs.empty() ? 0 : recs[0].r.bottom );
        check( t.name, "each record has the rectangle of its line", !bad, more ); check( t.name, "each record says it uses it", !noflag ); check( t.name, "the base line is inside", !outside ); sprintf( more, "(%d of %d from the base line)", nottop, (int)recs.size() ); check( t.name, "each record says the top of its letters", !nottop, more );
        sprintf( more, "(%d of %d; first is %d wide, its font makes it %d)", apart, (int)recs.size(), worst ? worst->wide : 0, worst ? worst->should : 0 ); check( t.name, "the letters are as far apart as their font says", !apart, more );
        sprintf( more, "(%d lines, %d mixed)", lines, mixed ); check( t.name, "one height for each line, one under the other", lines == t.lines && !mixed, more );
        s->Release(); u->Release(); DeleteDC( ref );
    }
    /* the picture on the screen: a sum for each text, to compare two versions of the library */
    for (auto &t : texts) if (!t.zoom) for (int sel = 0; sel < 2; sel++)
    {
        IUnknown *u = 0; ITextServices *s = 0; LRESULT res = 0; In in = { t.rtf }; EDITSTREAM es = { (DWORD_PTR)&in, 0, feed }; HDC dc = CreateCompatibleDC( 0 ); RECTL b = { 0, 0, 600, 400 };
        BITMAPINFO bi = {}; BYTE *bits = 0; unsigned sum = 2166136261u, dark = 0; bi.bmiHeader.biSize = sizeof(bi.bmiHeader); bi.bmiHeader.biWidth = 600; bi.bmiHeader.biHeight = -400; bi.bmiHeader.biPlanes = 1; bi.bmiHeader.biBitCount = 32;
        HBITMAP bm = CreateDIBSection( 0, &bi, DIB_RGB_COLORS, (void **)&bits, 0, 0 ); SelectObject( dc, bm ); PatBlt( dc, 0, 0, 600, 400, WHITENESS );
        create( 0, &host, &u ); u->QueryInterface( *iid, (void **)&s ); s->OnTxInPlaceActivate( &box ); s->TxSendMessage( EM_STREAMIN, SF_RTF, (LPARAM)&es, &res );
        CHARFORMAT2W cf = {}; cf.cbSize = sizeof(cf); cf.dwMask = CFM_UNDERLINE | CFM_UNDERLINETYPE | CFM_OFFSET; cf.dwEffects = CFE_UNDERLINE; cf.bUnderlineType = CFU_UNDERLINE; cf.yOffset = 60;
        if (sel) { s->TxSendMessage( EM_SETSEL, 1, 4, &res ); s->TxSendMessage( EM_SETCHARFORMAT, SCF_SELECTION, (LPARAM)&cf, &res ); s->TxSendMessage( EM_HIDESELECTION, FALSE, 0, &res ); s->TxSendMessage( WM_SETFOCUS, 0, 0, &res ); }
        s->TxDraw( DVASPECT_CONTENT, 0, NULL, NULL, dc, 0, &b, NULL, NULL, NULL, 0, TXTVIEW_INACTIVE ); GdiFlush();
        for (int i = 0; i < 600 * 400 * 4; i++) { sum = (sum ^ bits[i]) * 16777619u; if (bits[i] != 255 && i % 4 != 3) dark++; }
        printf( "picture %s%s: %08x, %u points\n", t.name, sel ? " with a selection" : "", sum, dark ); s->Release(); u->Release(); DeleteDC( dc ); DeleteObject( bm );
    }
    printf( "%d checks, %d failed\n", checks, failed ); fflush( stdout ); TerminateProcess( GetCurrentProcess(), failed ); return failed;
}
