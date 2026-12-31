# What Revit 2027 asks of Wine

`revitcheck.c` checks, one line each, what Autodesk Revit 2027, its installer and its licensing service need from Windows
and Wine 11.0 lacks; `patches/0032` to `patches/0044` are the fixes. The programs under "One program per fix" check `0045`
to `0072`. It needs nothing of Autodesk's. Every line should
pass on Windows too, by Microsoft's documentation; nobody has run it there yet. Passing here doesn't mean that Revit runs: that is tested with Revit itself, see
[`tool/revit/`](../../../tool/revit/README.md).

| Checks | Patch |
|---|---|
| signatures of app packages, and of files whose certificate has expired but carry a timestamp | `0032` |
| registry hive files opened by a program | `0033` |
| the service manager in session 0 | `0034` |
| assemblies in a folder named by a program's `.config` | `0035` |
| dialog scaling functions | `0036` |
| a thread's ideal processor | `0037` |
| drag and drop on another process's window | `0038` |
| looking up a function while another thread holds the loader lock | `0039` |
| RichEdit's text object model | `0040` |
| listing siblings while a window is being created | `0042` |

`0041`, `0043` and `0044` have no check here.

```
x86_64-w64-mingw32-gcc -municode -O1 revitcheck.c -o revitcheck.exe -lwintrust -lcrypt32 -lole32 -luuid -lntdll -luser32
python3 make_signatures.py files
gunzip -c app.hive.gz > files/app.hive
wine revitcheck.exe files
```

`make_signatures.py` makes an authority of its own, so no key is kept here; the program makes the current user trust it
only while it runs. Use a bottle made for the test. `app.hive.gz` is a small registry hive written with hivex: 20 keys, a
name and a value with accents, and one value longer than a hive cell can hold.

## One program per fix

Each prints one line per check, ends with how many failed, and returns that number. They need no files.
They ran on Wine only: nobody has run them on Windows yet.

| Program | Checks | Patch |
|---|---|---|
| `gsslot.c` | the thread id at `gs:[0x48]` | `0045` |
| `golast.c` | the last error of a program that clears it in the TEB | `0046` |
| `ncryptecc.c` | elliptic curve keys in ncrypt | `0047` |
| `pipestate.c` | disconnecting a pipe without a client | `0049` |
| `sspi.c` | the list of security packages, Negotiate without a domain, and an empty list of tickets | `0050` |
| `sid.c` | accounts of services | `0051` |
| `sector.c`, `fsstat.c`, `volname.c` | sector sizes, file system statistics, from a file to its volume | `0052`, `0053`, `0054` |
| `restr.c`, `grpriv.c` | restricting SIDs, and groups and privileges, of a token | `0055`, `0057` |
| `ntlmloc.c` | logging in on the same computer, and what must be refused | `0056` |
| `cxxsize.c` | the size of the C++ exception record | `0058` |
| `tomlist.c`, `tomsave.c` | list levels; indents in written RTF | `0059`, `0060` |
| `tomsplit.c` | an empty text split into paragraphs and lines | `0068` |
| `tomfont.c` | font sizes in points on a range, and text typed after them | `0069` |
| `tomundo.c` | replacing a range's text, and undoing it | `0071` |
| `d2dmax.cpp` | targets and bitmaps larger than Direct2D's largest; needs DXMT to fail as Revit did | `0072` |
| `hidelayer.cpp` | a drawing hides with its parent window; look at its window, which shows the colours its first lines say | `0070` |
| `ecshort.c` | ECDSA with hashes of any size | `0061` |
| `emftext.cpp` | what RichEdit draws into a metafile, and at a zoom | `0062`, `0063`, `0065` |
| `certstore.c` | the certificate stores that Windows always has | `0066`, `0067` |

`0048` has no check. `0064` is checked with Wine's own `dlls/d2d1/tests/d2d1.c` on DXMT.

```
for f in gsslot golast ncryptecc pipestate sspi sid sector fsstat volname restr grpriv ntlmloc cxxsize tomlist tomsave tomsplit tomfont tomundo ecshort certstore; do
  x86_64-w64-mingw32-gcc -O1 -static $f.c -o $f.exe -lncrypt -lbcrypt -lcrypt32 -lsecur32 -lws2_32 -lole32 -loleaut32 -luuid -lgdi32 -lntdll -ladvapi32
done
x86_64-w64-mingw32-g++ -O1 -static emftext.cpp -o emftext.exe -lgdi32 -lole32 -luuid
x86_64-w64-mingw32-g++ -O1 -static d2dmax.cpp -o d2dmax.exe -ld2d1 -lgdi32 -luuid
x86_64-w64-mingw32-g++ -O1 -static hidelayer.cpp -o hidelayer.exe -ld3d11 -lgdi32 -luser32
```

`certstore.c` adds a certificate made for the test to the current user's TrustedPublisher store and takes it out again; its
private key was not kept.
