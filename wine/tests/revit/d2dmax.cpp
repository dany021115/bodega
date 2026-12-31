/* Direct2D says no to a target larger than its largest bitmap, and goes on working. Revit asks for one while a note is
 * edited at an extreme zoom; on DXMT the texture reached Metal, which ends the program. */
#define INITGUID
#include <windows.h>
#include <d2d1.h>
#include <stdio.h>
static int checks, failed;
static void check( const char *what, bool ok, HRESULT hr ) { checks++; if (!ok) failed++; printf( "%s %s (%#lx)\n", ok ? "ok    " : "FAILED", what, (unsigned long)hr ); fflush( stdout ); }
int main()
{
    ID2D1Factory *factory; ID2D1DCRenderTarget *target; HRESULT hr;
    HDC dc = CreateCompatibleDC( 0 ); BITMAPINFO bi = {{ sizeof(BITMAPINFOHEADER), 64, -64, 1, 32, BI_RGB }}; void *bits;
    HBITMAP dib = CreateDIBSection( dc, &bi, DIB_RGB_COLORS, &bits, 0, 0 ); SelectObject( dc, dib );
    D2D1_RENDER_TARGET_PROPERTIES p = { D2D1_RENDER_TARGET_TYPE_DEFAULT, { DXGI_FORMAT_B8G8R8A8_UNORM, D2D1_ALPHA_MODE_IGNORE } };
    if (FAILED(hr = D2D1CreateFactory( D2D1_FACTORY_TYPE_SINGLE_THREADED, __uuidof(ID2D1Factory), NULL, (void **)&factory )) || FAILED(hr = factory->CreateDCRenderTarget( &p, &target ))) { printf( "FAILED no target %#lx\n", (unsigned long)hr ); return 1; }
    LONG most = target->GetMaximumBitmapSize(); printf( "largest bitmap %ld\n", most );
    RECT small = { 0, 0, 64, 64 }, exact = { 0, 0, most, 1 }, wide = { 0, 0, 35820, 64 }, tall = { 0, 0, 64, 35820 }, over = { 0, 0, most + 1, 1 };
    hr = target->BindDC( dc, &small ); check( "a small target", hr == S_OK, hr );
    hr = target->BindDC( dc, &exact ); check( "a target as wide as the largest bitmap", hr == S_OK, hr );
    hr = target->BindDC( dc, &over ); check( "one pixel more is refused", hr == D2DERR_MAX_TEXTURE_SIZE_EXCEEDED, hr );
    hr = target->BindDC( dc, &wide ); check( "a target 35820 wide is refused", hr == D2DERR_MAX_TEXTURE_SIZE_EXCEEDED, hr );
    hr = target->BindDC( dc, &tall ); check( "a target 35820 tall is refused", hr == D2DERR_MAX_TEXTURE_SIZE_EXCEEDED, hr );
    hr = target->BindDC( dc, &small ); check( "a small target afterwards", hr == S_OK, hr );
    D2D1_COLOR_F red = { 1, 0, 0, 1 }; target->BeginDraw(); target->Clear( &red ); hr = target->EndDraw(); GdiFlush();
    check( "drawing in it afterwards", hr == S_OK && (((DWORD *)bits)[0] & 0xffffff) == 0xff0000, hr );
    ID2D1Bitmap *bitmap = 0; D2D1_BITMAP_PROPERTIES bp = { { DXGI_FORMAT_B8G8R8A8_UNORM, D2D1_ALPHA_MODE_PREMULTIPLIED }, 96, 96 }; D2D1_SIZE_U big = { 35820, 64 };
    hr = target->CreateBitmap( big, NULL, 0, &bp, &bitmap ); check( "a bitmap 35820 wide is refused", FAILED(hr) && !bitmap, hr );
    printf( "%d checks, %d failed\n", checks, failed ); return failed;
}
