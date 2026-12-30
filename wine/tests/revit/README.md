# What Revit 2027 asks of Wine

`revitcheck.c` checks, one line each, what Autodesk Revit 2027, its installer and its licensing service need from Windows
and Wine 11.0 lacks; `patches/0032` to `patches/0044` are the fixes. It needs nothing of Autodesk's. Every line should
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
