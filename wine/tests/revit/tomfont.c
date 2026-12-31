/* Sets the size, position and kerning of a range's font through the text object model, in points, as Revit's text editor
 * does before it lets a note be edited. RichEdit keeps them in twips: 9.5 points are 190. */
#define COBJMACROS
#define INITGUID
#include <windows.h>
#include <richedit.h>
#include <richole.h>
#include <tom.h>
#include <stdio.h>
DEFINE_GUID(IID_TD,0x8cc497c0,0xa1df,0x11ce,0x80,0x98,0x00,0xaa,0x00,0x47,0xbe,0x5d);
static int n, bad;

static void is(const char *name, double got, double expected)
{
    int ok = got - expected < 0.001 && expected - got < 0.001;
    n++; bad += !ok;
    printf("%s %s: %g, expected %g\n", ok ? "PASS" : "FAIL", name, got, expected);
}

static CHARFORMAT2W format(HWND h, int from, int to)
{
    CHARFORMAT2W f = {0};
    f.cbSize = sizeof(f);
    SendMessageW(h, EM_SETSEL, from, to);
    SendMessageW(h, EM_GETCHARFORMAT, SCF_SELECTION, (LPARAM)&f);
    return f;
}

int main(void)
{
    ITextFont *font, *copy;
    IRichEditOle *ole = NULL;
    ITextDocument *doc = NULL;
    ITextRange *r;
    CHARFORMAT2W f;
    float v;
    HWND h;

    LoadLibraryA("riched20.dll");
    h = CreateWindowExW(0, L"RichEdit20W", L"", WS_POPUP | ES_MULTILINE, 0, 0, 300, 200, 0, 0, 0, 0);
    SendMessageW(h, EM_GETOLEINTERFACE, 0, (LPARAM)&ole);
    if (!ole || IUnknown_QueryInterface((IUnknown *)ole, &IID_TD, (void **)&doc)) { puts("FAIL no text object model"); return 1; }
    SetWindowTextW(h, L"Nota de prueba");

    ITextDocument_Range(doc, 0, 4, &r);
    ITextRange_GetFont(r, &font);
    ITextFont_SetSize(font, 9.5f);
    ITextFont_SetPosition(font, -3.0f);
    ITextFont_SetKerning(font, 2.0f);
    f = format(h, 0, 4);
    is("size of a range, twips", f.yHeight, 190);
    is("position of a range, twips", f.yOffset, -60);
    is("kerning of a range, twips", f.wKerning, 40);
    ITextFont_GetSize(font, &v);
    is("size read back, points", v, 9.5);
    ITextFont_SetSize(font, 8.1f);
    is("a size that isn't exact in binary, twips", format(h, 0, 4).yHeight, 162);

    ITextFont_GetDuplicate(font, &copy);
    ITextFont_SetSize(copy, 14.0f);
    is("the range while only the copy changes, twips", format(h, 0, 4).yHeight, 162);
    ITextRange_SetRange(r, 5, 14);
    ITextRange_SetFont(r, copy);
    is("size given with a copied font, twips", format(h, 5, 14).yHeight, 280);
    is("the text that wasn't in the range, twips", format(h, 0, 4).yHeight, 162);

    SendMessageW(h, EM_SETSEL, 14, 14);
    SendMessageW(h, EM_REPLACESEL, FALSE, (LPARAM)L"XYZ");
    is("text typed at the end, twips", format(h, 14, 17).yHeight, 280);
    printf("%d checks, %d failed\n", n, bad);
    return bad;
}
