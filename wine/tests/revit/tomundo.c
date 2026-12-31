/* Replaces text through the text object model and undoes it, as Revit's text editor does with a note. The replacement is one
 * step to undo. Wine left it open, and undoing an open step ended the program with "Assertion failed ... undo.c". */
#define COBJMACROS
#define INITGUID
#include <windows.h>
#include <richedit.h>
#include <richole.h>
#include <tom.h>
#include <stdio.h>
DEFINE_GUID(IID_TD,0x8cc497c0,0xa1df,0x11ce,0x80,0x98,0x00,0xaa,0x00,0x47,0xbe,0x5d);
static int n, bad;
static ITextDocument *doc;
static HWND h;

static void is(const char *name, long got, long expected)
{
    n++; bad += got != expected;
    printf("%s %s: %ld, expected %ld\n", got == expected ? "PASS" : "FAIL", name, got, expected);
}

static void text(const char *name, const WCHAR *expected)
{
    WCHAR got[200];
    int ok;
    GetWindowTextW(h, got, 200);
    ok = !lstrcmpW(got, expected);
    n++; bad += !ok;
    printf("%s %s: \"%ls\", expected \"%ls\"\n", ok ? "PASS" : "FAIL", name, got, expected);
}

static void replace(LONG from, LONG to, const WCHAR *with, LONG *start, LONG *end)
{
    BSTR s = with ? SysAllocString(with) : NULL;
    ITextRange *r;
    ITextDocument_Range(doc, from, to, &r);
    ITextRange_SetText(r, s);
    ITextRange_GetStart(r, start);
    ITextRange_GetEnd(r, end);
    ITextRange_Release(r);
    SysFreeString(s);
}

int main(void)
{
    IRichEditOle *ole = NULL;
    LONG count, start, end;
    HRESULT hr;

    setvbuf(stdout, NULL, _IONBF, 0);
    LoadLibraryA("riched20.dll");
    h = CreateWindowExW(0, L"RichEdit20W", L"", WS_POPUP | ES_MULTILINE, 0, 0, 300, 200, 0, 0, 0, 0);
    SendMessageW(h, EM_GETOLEINTERFACE, 0, (LPARAM)&ole);
    if (!ole || IUnknown_QueryInterface((IUnknown *)ole, &IID_TD, (void **)&doc)) { puts("FAIL no text object model"); return 1; }

    SetWindowTextW(h, L"Nota de prueba");
    replace(5, 7, L"larga", &start, &end);
    text("a range replaced", L"Nota larga prueba");
    is("start of the range that was replaced", start, 5);
    is("end of the range that was replaced", end, 10);
    hr = ITextDocument_Undo(doc, 1, &count);
    is("undo says it could", hr, S_OK);
    is("steps undone", count, 1);
    text("one undo takes the whole replacement back", L"Nota de prueba");
    ITextDocument_Redo(doc, 1, &count);
    text("redo", L"Nota larga prueba");

    replace(4, 10, NULL, &start, &end);
    text("a range emptied", L"Nota prueba");
    SendMessageW(h, EM_UNDO, 0, 0);
    text("the emptied range back, with EM_UNDO", L"Nota larga prueba");

    SetWindowTextW(h, L"Nota de prueba");
    replace(0, 4, L"Uno", &start, &end);
    replace(0, 3, L"Dos", &start, &end);
    ITextDocument_Undo(doc, 1, &count);
    text("two replacements are two steps", L"Uno de prueba");

    SetWindowTextW(h, L"Nota de prueba");
    SendMessageW(h, EM_SETSEL, 14, 14);
    replace(0, 4, L"A\rB", &start, &end);
    SendMessageW(h, EM_REPLACESEL, TRUE, (LPARAM)L"!");
    text("typed at the caret after a new line came before it", L"A\r\nB de prueba!");
    printf("%d checks, %d failed\n", n, bad);
    return bad;
}
