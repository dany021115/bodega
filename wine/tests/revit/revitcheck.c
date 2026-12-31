/* What Autodesk Revit 2027 and its installer ask of Windows that Wine 11.0 lacks, one check per line.
 * revitcheck.exe [FOLDER with make_signatures.py's files and app.hive [installer]]
 * With "installer" it runs only the checks that Autodesk's installer needs, and makes no window.
 * OK: exit 0. FAIL: exit 1, one line per failure. Run it in a bottle made for it: while it runs, the
 * current user trusts the folder's root.cer. */
#define COBJMACROS
#define INITGUID
#include <windows.h>
#include <winternl.h>
#include <wincrypt.h>
#include <wintrust.h>
#include <softpub.h>
#include <richedit.h>
#include <richole.h>
#include <tom.h>
#include <ole2.h>
#include <stdio.h>
#include <wchar.h>

static int failures, checks;
static WCHAR folder[MAX_PATH];

static void check(int ok, const char *format, ...) {
    va_list args;
    checks++;
    printf(ok ? "ok:   " : "FAIL: ");
    va_start(args, format);
    vprintf(format, args);
    va_end(args);
    printf("\n");
    fflush(stdout);
    if (!ok) failures++;
}

static BYTE *load(const WCHAR *name, DWORD *size) {
    WCHAR path[MAX_PATH];
    swprintf(path, MAX_PATH, L"%ls\\%ls", folder, name);
    HANDLE file = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, 0, NULL);
    if (file == INVALID_HANDLE_VALUE) return NULL;
    *size = GetFileSize(file, NULL);
    BYTE *data = malloc(*size);
    ReadFile(file, data, *size, size, NULL);
    CloseHandle(file);
    return data;
}

/* The MSIX library's call for a package's AppxSignature.p7x. */
static LONG verify_blob(const WCHAR *name) {
    static const GUID appx = {0x5598cff1, 0x68db, 0x4340, {0xb5, 0x7f, 0x1c, 0xac, 0xf8, 0x8c, 0x9a, 0x51}};
    GUID action = WINTRUST_ACTION_GENERIC_VERIFY_V2;
    WINTRUST_BLOB_INFO blob = {sizeof(blob)};
    WINTRUST_DATA data = {sizeof(data)};
    DWORD size;
    BYTE *bytes = load(name, &size);
    if (!bytes) return ERROR_FILE_NOT_FOUND;
    blob.gSubject = appx;
    blob.cbMemObject = size;
    blob.pbMemObject = bytes;
    data.dwUIChoice = WTD_UI_NONE;
    data.fdwRevocationChecks = WTD_REVOKE_NONE;
    data.dwUnionChoice = WTD_CHOICE_BLOB;
    data.pBlob = &blob;
    data.dwStateAction = WTD_STATEACTION_VERIFY;
    LONG ret = WinVerifyTrust(INVALID_HANDLE_VALUE, &action, &data);
    data.dwStateAction = WTD_STATEACTION_CLOSE;
    WinVerifyTrust(INVALID_HANDLE_VALUE, &action, &data);
    free(bytes);
    return ret;
}

/* Run this program again; crypt32 reads the trusted roots once per process. */
static DWORD again(const WCHAR *option) {
    WCHAR self[MAX_PATH], command[2 * MAX_PATH + 40];
    STARTUPINFOW si = {sizeof(si)};
    PROCESS_INFORMATION pi;
    DWORD code = 99;
    GetModuleFileNameW(NULL, self, MAX_PATH);
    swprintf(command, ARRAYSIZE(command), L"\"%ls\" %ls \"%ls\"", self, option, folder);
    if (!CreateProcessW(NULL, command, NULL, NULL, TRUE, 0, NULL, NULL, &si, &pi)) return code;
    if (WaitForSingleObject(pi.hProcess, 60000)) TerminateProcess(pi.hProcess, 98);
    GetExitCodeProcess(pi.hProcess, &code);
    CloseHandle(pi.hProcess);
    CloseHandle(pi.hThread);
    return code;
}

static int untrusted(void) {
    LONG ret = verify_blob(L"fresh.p7x");
    check(ret == CERT_E_UNTRUSTEDROOT || ret == CERT_E_CHAINING, "a signature by an unknown authority is refused: %#lx", ret);
    return failures;
}

static int trusted(void) {
    static const struct { const WCHAR *name; LONG want; const char *what; } files[] = {
        {L"good.p7x", 0, "expired certificate, timestamp of when it was valid"},
        {L"fresh.p7x", 0, "valid certificate, no timestamp"},
        {L"content.p7x", TRUST_E_BAD_DIGEST, "signed content changed"},
        {L"stamp.p7x", TRUST_E_TIME_STAMP, "timestamp's signature changed"},
        {L"other.p7x", TRUST_E_TIME_STAMP, "timestamp of another signature"},
        {L"nostamp.p7x", CERT_E_EXPIRED, "expired certificate, no timestamp"},
    };
    for (DWORD i = 0; i < ARRAYSIZE(files); i++) {
        LONG ret = verify_blob(files[i].name);
        check(ret == files[i].want, "%ls (%s): %#lx, expected %#lx", files[i].name, files[i].what, ret, files[i].want);
    }
    return failures;
}

static void signatures(void) {
    DWORD size;
    BYTE *root = load(L"root.cer", &size);
    HCERTSTORE store = CertOpenStore(CERT_STORE_PROV_SYSTEM_W, 0, 0, CERT_SYSTEM_STORE_CURRENT_USER, L"Root");
    const CERT_CONTEXT *cert;

    check(!again(L"--untrusted"), "signatures without the test root");
    if (!root || !store || !CertAddEncodedCertificateToStore(store, X509_ASN_ENCODING, root, size, CERT_STORE_ADD_REPLACE_EXISTING, NULL)) {
        check(0, "could not trust the test root: %#lx", GetLastError());
        return;
    }
    CertCloseStore(store, 0); /* writes the root, once nothing holds a certificate of the store */
    check(!again(L"--trusted"), "signatures with the test root");
    store = CertOpenStore(CERT_STORE_PROV_SYSTEM_W, 0, 0, CERT_SYSTEM_STORE_CURRENT_USER, L"Root");
    cert = CertFindCertificateInStore(store, X509_ASN_ENCODING, 0, CERT_FIND_SUBJECT_STR_W, L"Bodega test root", NULL);
    CertDeleteCertificateFromStore(cert);
    CertCloseStore(store, 0);
}

static DWORD number(HKEY key, const WCHAR *path, const WCHAR *name) {
    DWORD value = 0xdead, size = sizeof(value);
    RegGetValueW(key, path, name, RRF_RT_REG_DWORD, NULL, &value, &size);
    return value;
}

static void hives(void) {
    static const WCHAR software[] = L"REGISTRY\\MACHINE\\Software";
    WCHAR path[MAX_PATH], text[64] = L"";
    HKEY key = NULL, sub;
    DWORD size, count = 0, i, bad = 0;
    LONG ret;

    swprintf(path, MAX_PATH, L"%ls\\app.hive", folder);
    ret = RegLoadAppKeyW(path, &key, KEY_READ, 0, 0);
    check(!ret, "RegLoadAppKeyW opens a hive file: %ld", ret);
    if (ret) return;
    if ((ret = RegOpenKeyExW(key, software, 0, KEY_READ, &sub))) {
        check(0, "a key inside the hive opens: %ld", ret);
        return;
    }
    size = sizeof(text);
    RegQueryValueExW(sub, L"Cota \x00f1", NULL, NULL, (BYTE *)text, &size);
    check(!wcscmp(text, L"Muro b\x00e1sico"), "a string value with accents is read");
    check(number(sub, NULL, L"Number") == 2027, "a number is read");
    BYTE *big = malloc(40000);
    size = 40000;
    ret = RegQueryValueExW(sub, L"Big", NULL, NULL, big, &size);
    for (i = 0; !ret && i < size; i++) bad += big[i] != (BYTE)(i * 7 % 251);
    check(!ret && size == 40000 && !bad, "a 40000 byte value is read whole: %ld, %lu bytes, %lu wrong", ret, size, bad);
    RegQueryInfoKeyW(sub, NULL, NULL, NULL, &count, NULL, NULL, NULL, NULL, NULL, NULL, NULL);
    DWORD keys = number(sub, NULL, L"Keys");
    for (i = bad = 0; i < keys; i++) {
        swprintf(text, ARRAYSIZE(text), L"Key%03lu", i);
        bad += number(sub, text, L"i") != i;
    }
    check(count == keys && !bad, "all %lu subkeys are there: %lu, %lu wrong", keys, count, bad);
    ret = RegSetValueExW(sub, L"x", 0, REG_SZ, (const BYTE *)L"x", 4);
    check(ret == ERROR_ACCESS_DENIED, "a key opened to read refuses a write: %ld", ret);
    RegCloseKey(sub);
    RegCloseKey(key);

    key = NULL;
    swprintf(path, MAX_PATH, L"%ls\\good.p7x", folder);
    ret = RegLoadAppKeyW(path, &key, KEY_READ, 0, 0);
    check(ret != 0, "a file that is no hive is refused: %ld", ret);
}

/* What Go's svc.IsWindowsService and .NET's WindowsServiceHelpers look at. */
static void services(void) {
    static BYTE buffer[1 << 20];
    SYSTEM_PROCESS_INFORMATION *info = (SYSTEM_PROCESS_INFORMATION *)buffer;
    DWORD session = 0, count = 0, manager = ~0u;
    ProcessIdToSessionId(GetCurrentProcessId(), &session);
    if (!NtQuerySystemInformation(SystemProcessInformation, buffer, sizeof(buffer), NULL))
        for (;;) {
            if (info->ImageName.Buffer && !_wcsicmp(info->ImageName.Buffer, L"services.exe")) {
                manager = info->SessionId;
                count++;
            }
            if (!info->NextEntryOffset) break;
            info = (SYSTEM_PROCESS_INFORMATION *)((BYTE *)info + info->NextEntryOffset);
        }
    check(count == 1 && manager == 0, "one services.exe, in session 0: %lu of them, session %ld", count, (LONG)manager);
    check(session != 0, "programs stay out of session 0: %lu", session);
}

static void dialogs(void) {
    HMODULE user32 = GetModuleHandleW(L"user32");
    BOOL (WINAPI *set)(HWND, int, int) = (void *)GetProcAddress(user32, "SetDialogControlDpiChangeBehavior");
    int (WINAPI *get)(HWND) = (void *)GetProcAddress(user32, "GetDialogControlDpiChangeBehavior");
    BOOL (WINAPI *set_dialog)(HWND, int, int) = (void *)GetProcAddress(user32, "SetDialogDpiChangeBehavior");
    int (WINAPI *get_dialog)(HWND) = (void *)GetProcAddress(user32, "GetDialogDpiChangeBehavior");
    if (!set || !get || !set_dialog || !get_dialog) {
        check(0, "user32 has the dialog DPI functions");
        return;
    }
    HWND hwnd = CreateWindowW(L"static", NULL, 0, 0, 0, 10, 10, HWND_MESSAGE, NULL, NULL, NULL);
    check(set(hwnd, 3, 2) && get(hwnd) == 2, "a control's DPI behaviour is kept");
    check(set_dialog(hwnd, 1, 1) && get_dialog(hwnd) == 1, "a dialog's DPI behaviour is kept");
    check(!set(NULL, 1, 1), "no window, no change");
    DestroyWindow(hwnd);
}

static void threads(void) {
    PROCESSOR_NUMBER ideal = {0, 0, 0}, before = {9, 9, 9};
    BOOL ret = SetThreadIdealProcessorEx(GetCurrentThread(), &ideal, &before);
    check(ret && !before.Group, "SetThreadIdealProcessorEx: %lu", ret ? 0 : GetLastError());
}

/* Another thread holds the loader lock, as one that runs DLL_THREAD_DETACH does. */
static HANDLE locked, unlock;
static DWORD WINAPI hold_loader_lock(void *arg) {
    ULONG_PTR magic;
    NTSTATUS (WINAPI *lock)(ULONG, ULONG *, ULONG_PTR *) = (void *)GetProcAddress(GetModuleHandleW(L"ntdll"), "LdrLockLoaderLock");
    NTSTATUS (WINAPI *release)(ULONG, ULONG_PTR) = (void *)GetProcAddress(GetModuleHandleW(L"ntdll"), "LdrUnlockLoaderLock");
    lock(0, NULL, &magic);
    SetEvent(locked);
    WaitForSingleObject(unlock, 20000);
    release(0, magic);
    return 0;
}
static HMODULE lookup_module;
static DWORD WINAPI look_up(void *name) { return GetProcAddress(lookup_module, name) != NULL; }

static void loader_lock(void) {
    HANDLE holder, thread;
    DWORD wait, found = 0;
    lookup_module = GetModuleHandleW(L"user32");
    locked = CreateEventW(NULL, TRUE, FALSE, NULL);
    unlock = CreateEventW(NULL, TRUE, FALSE, NULL);
    /* made before the lock is taken: a new thread waits for it to start */
    thread = CreateThread(NULL, 0, look_up, (void *)"GetDC", CREATE_SUSPENDED, NULL);
    holder = CreateThread(NULL, 0, hold_loader_lock, NULL, 0, NULL);
    WaitForSingleObject(locked, 10000);
    /* the main thread is already running, so ask for the export here, with a watchdog on the lock */
    DWORD start = GetTickCount();
    FARPROC proc = GetProcAddress(lookup_module, "GetDC");
    wait = GetTickCount() - start;
    check(proc && wait < 5000, "GetProcAddress does not wait for the loader lock: %lu ms", wait);
    SetEvent(unlock);
    ResumeThread(thread);
    WaitForSingleObject(thread, 10000);
    GetExitCodeThread(thread, &found);
    check(found && !GetProcAddress(lookup_module, "NoSuchFunction"), "lookups are right with and without the lock");
    WaitForSingleObject(holder, 10000);
}

static void drag_and_drop(const WCHAR *self) {
    WCHAR command[MAX_PATH + 20];
    STARTUPINFOW si = {sizeof(si)};
    PROCESS_INFORMATION pi;
    DWORD code = 1;
    HWND hwnd = CreateWindowW(L"static", L"revitcheck drop", WS_POPUP, 0, 0, 10, 10, NULL, NULL, NULL, NULL);
    IDropTarget *target = NULL;
    /* any COM object whose pointer means nothing in the other process will do */
    IStream *stream;
    CreateStreamOnHGlobal(NULL, TRUE, &stream);
    target = (IDropTarget *)stream;
    SetPropW(hwnd, L"OleDropTargetInterface", (HANDLE)target);
    swprintf(command, ARRAYSIZE(command), L"\"%ls\" --revoke", self);
    if (CreateProcessW(NULL, command, NULL, NULL, FALSE, 0, NULL, NULL, &si, &pi)) {
        WaitForSingleObject(pi.hProcess, 20000);
        GetExitCodeProcess(pi.hProcess, &code);
        CloseHandle(pi.hProcess);
        CloseHandle(pi.hThread);
    }
    check(code == 0, "RevokeDragDrop on another process's window is refused: %#lx", code);
    RemovePropW(hwnd, L"OleDropTargetInterface");
    DestroyWindow(hwnd);
}

static int revoke(void) {
    HWND hwnd = FindWindowW(L"static", L"revitcheck drop");
    OleInitialize(NULL);
    return hwnd && RevokeDragDrop(hwnd) == DRAGDROP_E_INVALIDHWND ? 0 : 2;
}

/* Revit's text engine walks notes and title blocks through RichEdit's object model. */
static void rich_text(void) {
    static const IID iid_document = {0x8cc497c0, 0xa1df, 0x11ce, {0x80, 0x98, 0x00, 0xaa, 0x00, 0x47, 0xbe, 0x5d}};
    IRichEditOle *ole = NULL;
    ITextDocument *document = NULL;
    ITextRange *range;
    LONG start = -1, end = -1, moved = 0;
    float tab = 0;
    LoadLibraryW(L"riched20.dll");
    HWND edit = CreateWindowW(L"RichEdit20W", L"One\rTwo words\rThree", WS_POPUP | ES_MULTILINE, 0, 0, 300, 200, NULL, NULL, NULL, NULL);
    SendMessageW(edit, EM_GETOLEINTERFACE, 0, (LPARAM)&ole);
    if (!ole || IUnknown_QueryInterface((IUnknown *)ole, &iid_document, (void **)&document)) {
        check(0, "RichEdit has a text document");
        return;
    }
    HRESULT hr = ITextDocument_GetDefaultTabStop(document, &tab);
    check(hr == S_OK && tab == 36.0f, "default tab stop: %#lx, %.1f points", hr, tab);
    ITextDocument_Range(document, 0, 0, &range);
    hr = ITextRange_Move(range, tomParagraph, 1, &moved);
    ITextRange_GetStart(range, &start);
    check(hr == S_OK && moved == 1 && start == 4, "move one paragraph: %#lx, moved %ld, at %ld", hr, moved, start);
    hr = ITextRange_Expand(range, tomParagraph, NULL);
    ITextRange_GetStart(range, &start);
    ITextRange_GetEnd(range, &end);
    check(hr == S_OK && start == 4 && end == 14, "expand to the paragraph: %#lx, %ld to %ld", hr, start, end);
    ITextRange_SetRange(range, 9, 9);
    ITextRange_Expand(range, tomWord, NULL);
    ITextRange_GetStart(range, &start);
    ITextRange_GetEnd(range, &end);
    check(start == 8 && end == 13, "expand to the word: %ld to %ld", start, end);
    ITextRange_SetRange(range, 5, 6);
    moved = 0;
    hr = ITextRange_MoveEnd(range, tomLine, 1, &moved);
    ITextRange_GetEnd(range, &end);
    check(hr == S_OK && moved == 1 && end == 14, "move the end one line: %#lx, moved %ld, at %ld", hr, moved, end);
    LONG index = 0, x = -1, y = -1, y2 = -1;
    ITextRange_GetIndex(range, tomParagraph, &index);
    check(index == 2, "the paragraph's number: %ld", index);
    ITextRange_SetRange(range, 0, 0);
    hr = ITextRange_GetPoint(range, tomStart | TA_BASELINE, &x, &y);
    ITextRange_SetRange(range, 4, 4);
    ITextRange_GetPoint(range, tomStart | TA_BASELINE, &x, &y2);
    check(hr == S_OK && y > 0 && y2 > y, "baselines on the screen: %#lx, %ld and %ld", hr, y, y2);

    ITextPara *para = NULL, *copy = NULL;
    LONG align = -1, leader = -1, type = -1;
    float first = -1, left = -1, right = -1;
    ITextRange_GetPara(range, &para);
    hr = ITextPara_SetIndents(para, -18.0f, 36.0f, 9.0f);
    ITextPara_GetFirstLineIndent(para, &first);
    ITextPara_GetLeftIndent(para, &left);
    ITextPara_GetRightIndent(para, &right);
    check(hr == S_OK && first == -18.0f && left == 36.0f && right == 9.0f, "indents: %#lx, %.1f %.1f %.1f", hr, first, left, right);
    ITextPara_SetAlignment(para, tomAlignRight);
    PARAFORMAT2 format = {.cbSize = sizeof(format)};
    SendMessageW(edit, EM_SETSEL, 5, 5);
    SendMessageW(edit, EM_GETPARAFORMAT, 0, (LPARAM)&format);
    check(format.wAlignment == PFA_RIGHT && format.dxStartIndent == 360 && format.dxOffset == 360, "the window sees that format: %u, %ld %ld",
          format.wAlignment, format.dxStartIndent, format.dxOffset);
    ITextRange_SetRange(range, 0, 14);
    ITextPara_GetAlignment(para, &align);
    check(align == tomUndefined, "two alignments are none: %ld", align);
    ITextPara_AddTab(para, 72.0f, tomAlignDecimal, tomDots);
    ITextPara_AddTab(para, 36.0f, tomAlignLeft, tomSpaces);
    ITextPara_GetTabCount(para, &index);
    left = 40.0f;
    ITextPara_GetTab(para, tomTabNext, &left, &align, &leader);
    check(index == 2 && left == 72.0f && align == tomAlignDecimal && leader == tomDots, "tab stops: %ld, %.1f %ld %ld", index, left, align, leader);
    ITextPara_SetListType(para, tomListNumberAsArabic | tomListPeriod);
    ITextPara_GetListType(para, &type);
    check(type == (tomListNumberAsArabic | tomListPeriod), "list type: %#lx", type);
    hr = ITextPara_GetDuplicate(para, &copy);
    check(hr == S_OK && copy && ITextPara_IsEqual(copy, para, NULL) == S_OK, "a copy of the format is equal: %#lx", hr);
    if (copy) {
        ITextPara_SetSpaceAfter(copy, 6.0f);
        check(ITextPara_IsEqual(copy, para, NULL) == S_FALSE, "a changed copy is not");
        ITextRange_SetPara(range, copy);
        left = -1;
        ITextPara_GetSpaceAfter(para, &left);
        check(left == 6.0f, "the copy goes back to the text: %.1f", left);
        ITextPara_Release(copy);
    }
    ITextPara_Release(para);
    hr = ITextDocument_New(document);
    ITextRange_GetEnd(range, &end);
    check(hr == S_OK && !GetWindowTextLengthW(edit) && !end, "a new document is empty: %#lx, %d, %ld", hr, GetWindowTextLengthW(edit), end);
    ITextRange_Release(range);
    ITextDocument_Release(document);
    DestroyWindow(edit);
}

/* The assembly folders that a program's .config names, as the web installer's Setup.exe uses. */
static void probing(void) {
    static const char config[] = "<configuration><windows><assemblyBinding xmlns=\"urn:schemas-microsoft-com:asm.v1\">"
                                 "<probing privatePath=\"other;parts\"/></assemblyBinding></windows></configuration>";
    static const char app[] = "<assembly xmlns=\"urn:schemas-microsoft-com:asm.v1\" manifestVersion=\"1.0\">"
        "<assemblyIdentity type=\"win32\" name=\"app\" version=\"1.0.0.0\"/><dependency><dependentAssembly>"
        "<assemblyIdentity type=\"win32\" name=\"bodega.part\" version=\"1.0.0.0\"/></dependentAssembly></dependency></assembly>";
    static const char part[] = "<assembly xmlns=\"urn:schemas-microsoft-com:asm.v1\" manifestVersion=\"1.0\">"
        "<assemblyIdentity type=\"win32\" name=\"bodega.part\" version=\"1.0.0.0\"/></assembly>";
    WCHAR dir[MAX_PATH], path[MAX_PATH], manifest[MAX_PATH], application[MAX_PATH];
    struct { const WCHAR *name; const char *text; } files[] = {
        {L"app.exe.manifest", app}, {L"app.exe.config", config}, {L"parts\\bodega.part\\bodega.part.manifest", part}};
    DWORD i, written;
    GetTempPathW(MAX_PATH, dir);
    wcscat(dir, L"revitcheck-probing");
    CreateDirectoryW(dir, NULL);
    swprintf(path, MAX_PATH, L"%ls\\parts", dir);
    CreateDirectoryW(path, NULL);
    wcscat(path, L"\\bodega.part");
    CreateDirectoryW(path, NULL);
    for (i = 0; i < ARRAYSIZE(files); i++) {
        swprintf(path, MAX_PATH, L"%ls\\%ls", dir, files[i].name);
        if (!i) wcscpy(manifest, path);
        HANDLE file = CreateFileW(path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, 0, NULL);
        WriteFile(file, files[i].text, strlen(files[i].text), &written, NULL);
        CloseHandle(file);
    }
    swprintf(application, MAX_PATH, L"%ls\\", dir); /* where the program lives, as for Setup.exe itself */
    ACTCTXW ctx = {sizeof(ctx)};
    ctx.lpSource = manifest;
    ctx.dwFlags = ACTCTX_FLAG_APPLICATION_NAME_VALID;
    ctx.lpApplicationName = application;
    HANDLE handle = CreateActCtxW(&ctx);
    check(handle != INVALID_HANDLE_VALUE, "an assembly in a folder that .config names is found: %lu",
          handle == INVALID_HANDLE_VALUE ? GetLastError() : 0);
    if (handle != INVALID_HANDLE_VALUE) ReleaseActCtx(handle);
}

/* A window that lists its siblings while it is being created is in no z-order list yet. */
static LRESULT CALLBACK creating(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
    if (msg == WM_NCCREATE || msg == WM_NCDESTROY) {
        int i = 0;
        for (HWND next = hwnd; next && i < 1000; next = GetWindow(next, GW_HWNDNEXT)) i++;
        FindWindowExW(GetParent(hwnd), hwnd, NULL, NULL);
    }
    return DefWindowProcW(hwnd, msg, wp, lp);
}
static void window_order(void) {
    WNDCLASSW cls = {.lpfnWndProc = creating, .lpszClassName = L"revitcheck creating"};
    RegisterClassW(&cls);
    HWND parent = CreateWindowW(L"static", NULL, WS_POPUP, 0, 0, 10, 10, NULL, NULL, NULL, NULL);
    HWND a = CreateWindowW(cls.lpszClassName, NULL, WS_CHILD, 0, 0, 5, 5, parent, NULL, NULL, NULL);
    HWND b = CreateWindowW(cls.lpszClassName, NULL, WS_CHILD, 0, 0, 5, 5, parent, NULL, NULL, NULL);
    check(a && b && GetWindow(parent, GW_CHILD) == a && GetWindow(a, GW_HWNDNEXT) == b, "windows that look at their siblings while they are created");
    DestroyWindow(parent);
}

int wmain(int argc, WCHAR **argv) {
    WCHAR self[MAX_PATH];
    if (argc > 1 && !wcscmp(argv[1], L"--revoke")) return revoke();
    if (argc > 2 && argv[1][0] == '-') {
        wcscpy(folder, argv[2]);
        return !wcscmp(argv[1], L"--trusted") ? trusted() : untrusted();
    }
    GetModuleFileNameW(NULL, self, MAX_PATH);
    if (argc > 1) GetFullPathNameW(argv[1], MAX_PATH, folder, NULL);
    else {
        wcscpy(folder, self);
        *wcsrchr(folder, '\\') = 0;
    }
    OleInitialize(NULL);
    signatures();
    hives();
    services();
    probing();
    if (argc > 2) goto done; /* only what the installer needs, and no windows */
    dialogs();
    threads();
    loader_lock();
    drag_and_drop(self);
    rich_text();
    window_order();
done:
    printf("%s: %d of %d checks failed\n", failures ? "FAIL" : "OK", failures, checks);
    return failures ? 1 : 0;
}
