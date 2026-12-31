/* Splits texts into paragraphs, lines and words the way Revit's TextEngine.dll does: expand the range, keep it,
 * move on, until nothing moves. With an empty text it never ended, and Revit hung on a sheet with an empty label. */
#define COBJMACROS
#define INITGUID
#include <windows.h>
#include <richedit.h>
#include <richole.h>
#include <tom.h>
#include <stdio.h>
DEFINE_GUID(IID_TD,0x8cc497c0,0xa1df,0x11ce,0x80,0x98,0x00,0xaa,0x00,0x47,0xbe,0x5d);
#define LIMIT 50
static int n, bad;

static void split(ITextDocument *doc, HWND h, const WCHAR *text, long unit, const char *name, int expected)
{
    long start, end, last, story, delta;
    ITextRange *r;
    int pieces = 0, turns = 0;
    BOOL forward = TRUE;

    SetWindowTextW(h, text);
    ITextDocument_Range(doc, 0, 0, &r);
    ITextRange_GetStoryLength(r, &story);
    for (last = -1; ; last = start)
    {
        ITextRange_Expand(r, unit, NULL);
        ITextRange_GetStart(r, &start);
        ITextRange_GetEnd(r, &end);
        if (start >= story) break;
        if (start <= last) forward = FALSE;
        if (end > start || !pieces) pieces++; /* an empty piece at the end of the story is allowed */
        if (++turns == LIMIT) break;
        delta = 0;
        if (FAILED(ITextRange_Move(r, unit, 1, &delta)) || delta <= 0) break;
    }
    ITextRange_Release(r);
    n++;
    if (pieces != expected || !forward) bad++;
    printf("%s \"%ls\" by %s: %d pieces in %d turns, expected %d%s\n", pieces == expected && forward && turns < LIMIT ? "ok  " : "FAIL",
           text[0] ? (text[2] == '\r' ? L"ab+..." : text) : L"", name, pieces, turns, expected, forward ? "" : ", stood still");
}

static void run(const char *dll, const char *cls)
{
    IRichEditOle *ole = NULL;
    ITextDocument *doc = NULL;
    HWND h;

    printf("== %s\n", dll);
    LoadLibraryA(dll);
    h = CreateWindowA(cls, "", ES_MULTILINE, 0, 0, 300, 200, 0, 0, 0, 0);
    SendMessageA(h, EM_GETOLEINTERFACE, 0, (LPARAM)&ole);
    ole->lpVtbl->QueryInterface(ole, &IID_TD, (void **)&doc);

    split(doc, h, L"", tomParagraph, "paragraph", 1);
    split(doc, h, L"", tomLine, "line", 1);
    split(doc, h, L"", tomWord, "word", 1);
    split(doc, h, L"ab\rcd", tomParagraph, "paragraph", 2);
    split(doc, h, L"ab\rcd", tomLine, "line", 2);
    split(doc, h, L"ab\r\rcd", tomParagraph, "paragraph", 3);
    DestroyWindow(h);
}

int main(void)
{
    OleInitialize(NULL);
    run("riched20.dll", "RichEdit20W");
    run("msftedit.dll", "RICHEDIT50W");
    printf("%d of %d failed\n", bad, n);
    return bad;
}
