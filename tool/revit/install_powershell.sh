#!/usr/bin/env bash
# Puts Microsoft's Windows PowerShell 5.1 in a bottle, without a window. macOS or Linux, Bash 3.2 compatible.
# Autodesk's installer runs two signed programs of its own that host PowerShell, and undoes everything when they fail.
#
# The files come from Microsoft's Windows Management Framework 5.1 for Windows 7 (KB3191566). It is delta compressed, so
# Microsoft's own msdelta.dll, from Windows 7 Service Pack 1, puts them together (wmfextract.cs). Both downloads come from
# Microsoft's servers with a pinned SHA-256, and each rebuilt file must match the SHA-256 in Microsoft's own index.
# The method, the pinned downloads and the registry values are those of github.com/Exon833/Autodesk-Revit-Wine (GPL-3.0),
# where Revit 2027 installed with them.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: tool/revit/install_powershell.sh [--bodega COMMAND] [--check] <bottle>

  --bodega COMMAND   the bodega command line program (default: bodega, from PATH)
  --check            only runs the check, installs nothing
  --help             shows this usage

The bottle needs .NET Framework 4.8 first (prepare_bottle.sh). Downloads 76 MB from Microsoft, whose licence terms for
these files are written for people with a licence of Windows: read them first.
USAGE
}

bodega="bodega"
bottle=""
check_only=""
while [ $# -gt 0 ]; do
  case "$1" in
    --bodega) bodega="${2:?missing COMMAND after --bodega}"; shift 2 ;;
    --check) check_only=yes; shift ;;
    --help|-h) usage; exit 0 ;;
    -*) echo "unknown argument: $1" >&2; usage >&2; exit 1 ;;
    *) [ -z "$bottle" ] || { usage >&2; exit 1; }; bottle="$1"; shift ;;
  esac
done
case "$bottle" in ""|*[!A-Za-z0-9_-]*) usage >&2; exit 1 ;; esac
command -v "$bodega" >/dev/null || { echo "$bodega not found: name it with --bodega" >&2; exit 1; }

die() { echo "$*" >&2; exit 1; }
step() { printf '\n== %s\n' "$*"; }
here="$(cd "$(dirname "$0")" && pwd)"
home="$("$bodega" folder)"
windows="$home/bottles/$bottle/prefix/drive_c/windows"
cache="$home/downloads/revit-powershell"
csc='C:\windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
[ -d "$windows" ] || die "no bottle named $bottle in $home"
[ -f "$windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe" ] && [ -f "$windows/Microsoft.NET/Framework64/v4.0.30319/clr.dll" ] ||
  die "$bottle has no .NET Framework 4.8: run prepare_bottle.sh first"

if command -v shasum >/dev/null; then sum="shasum -a 256"; else sum="sha256sum"; fi
is_sha() { [ -f "$1" ] && [ "$($sum "$1" | cut -d' ' -f1)" = "$2" ]; }
# macOS's tar is bsdtar, which reads zip and cabinet files too; GNU tar does not.
if command -v bsdtar >/dev/null; then tar="bsdtar"; else tar="tar"; fi
case "$("$tar" --version)" in *bsdtar*) ;; *) false ;; esac || die "this needs bsdtar (libarchive)"

gac="$windows/Microsoft.NET/assembly/GAC_MSIL"
mkdir -p "$windows/temp"
work="$(mktemp -d "$windows/temp/revit-powershell-XXXXXX")"
trap 'rm -r "${work:?}"' EXIT
inside="C:\\windows\\temp\\$(basename "$work")"

check() {
  step "check: a program of ours hosts PowerShell as Autodesk's do"
  automation="$gac/System.Management.Automation/v4.0_3.0.0.0__31bf3856ad364e35/System.Management.Automation.dll"
  [ -f "$automation" ] || die "FAIL: System.Management.Automation is not in the bottle"
  cp "$here/psprobe.cs" "$work/"
  "$bodega" run "$bottle" "$csc" /nologo "/out:$inside\\psprobe.exe" \
    '/r:C:\windows\Microsoft.NET\assembly\GAC_MSIL\System.Management.Automation\v4.0_3.0.0.0__31bf3856ad364e35\System.Management.Automation.dll' \
    "$inside\\psprobe.cs" || die "FAIL: psprobe.cs did not compile, see the log above"
  code=0
  out="$("$bodega" run "$bottle" "$inside\\psprobe.exe")" || code=$?
  log="$(printf '%s\n' "$out" | sed -n 's/^log: //p' | tail -1)"
  if [ -f "$log" ]; then grep -a '^ok: \|^FAIL\|^OK\|^      ' "$log" || true; else printf '%s\n' "$out"; fi
  [ "$code" = 0 ] || die "PowerShell does not work in $bottle yet: Autodesk's installer would undo its work"
  echo "PowerShell works in $bottle"
}

if [ -n "$check_only" ]; then
  check
  exit 0
fi

step "Windows Management Framework 5.1, from Microsoft (65 MB)"
mkdir -p "$cache"
wmf="$cache/Win7AndW2K8R2-KB3191566-x64.zip"
wmf_sha=f383c34aa65332662a17d95409a2ddedadceda74427e35d05024cd0a6a2fa647
is_sha "$wmf" "$wmf_sha" || curl -fSL -o "$wmf" \
  'https://download.microsoft.com/download/6/F/5/6F5FF66C-6775-42B0-86C4-47D41F2DA187/Win7AndW2K8R2-KB3191566-x64.zip'
is_sha "$wmf" "$wmf_sha" || die "$wmf is not the pinned file: SHA-256 $($sum "$wmf" | cut -d' ' -f1)"

# The servicing stack is a cabinet of its own inside the 903 MB service pack, where msdelta.dll is a whole file. One range
# request takes just that. Every later package of Microsoft's ships msdelta.dll as a delta too.
step "msdelta.dll, from Windows 7 Service Pack 1 (11 MB)"
msdelta="$cache/msdelta.dll"
msdelta_sha=9b57d563ad6535adf6a83da33b3391bb80ac3266f5663077cff0cee43700ef47
if ! is_sha "$msdelta" "$msdelta_sha"; then
  mkdir -p "$work/stack"
  curl -fSL --max-filesize 11000000 -r 936335110-947056143 -o "$work/stack.cab" \
    'https://catalog.s.download.windowsupdate.com/msdownload/update/software/svpk/2011/02/windows6.1-kb976932-x64_74865ef2562006e51d7f9333b4a8d45b7a749dab.exe'
  "$tar" -xf "$work/stack.cab" -C "$work/stack" 'amd64_microsoft-windows-servicingstack_*msdelta.dll'
  find "$work/stack" -name msdelta.dll -exec cp {} "$msdelta" \;
fi
is_sha "$msdelta" "$msdelta_sha" || die "$msdelta is not the pinned file"

step "putting the files together"
mkdir -p "$work/msu" "$work/cab" "$work/out"
"$tar" -xf "$wmf" -C "$work" Win7AndW2K8R2-KB3191566-x64.msu
"$tar" -xf "$work/Win7AndW2K8R2-KB3191566-x64.msu" -C "$work/msu" Windows6.1-KB3191566-x64.cab
"$tar" -xf "$work/msu/Windows6.1-KB3191566-x64.cab" -C "$work/cab"
cp "$here/wmfextract.cs" "$msdelta" "$work/"
"$bodega" run "$bottle" "$csc" /nologo "/out:$inside\\wmfextract.exe" \
  "$inside\\wmfextract.cs"
# Wine's own msdelta.dll would win over the one beside the program.
"$bodega" run "$bottle" 'C:\windows\system32\reg.exe' add \
  'HKCU\Software\Wine\AppDefaults\wmfextract.exe\DllOverrides' /v msdelta /t REG_SZ /d native /f
"$bodega" run "$bottle" "$inside\\wmfextract.exe" \
  "$inside\\cab" "$inside\\out" \
  '^(msil_(system\.management\.automation|microsoft\.powershell\.(commands\.(utility|management)|security|consolehost)|microsoft\.powershel\.\.ommands\.diagnostics|microsoft\.management\.infrastructure|microsoft\.wsman\.(management|runtime))|amd64_microsoft-windows-powershell|amd64_microsoft\.windows\.powershell\.v3\.common)_31bf3856ad364e35_[0-9.]+_none_'
"$bodega" run "$bottle" 'C:\windows\system32\reg.exe' delete 'HKCU\Software\Wine\AppDefaults\wmfextract.exe' /f

step "assemblies, type files and modules"
for entry in System.Management.Automation:3.0.0.0 Microsoft.PowerShell.Commands.Utility:3.0.0.0 \
  Microsoft.PowerShell.Commands.Management:3.0.0.0 Microsoft.PowerShell.Security:3.0.0.0 \
  Microsoft.PowerShell.ConsoleHost:3.0.0.0 Microsoft.PowerShell.Commands.Diagnostics:3.0.0.0 \
  Microsoft.WSMan.Management:3.0.0.0 Microsoft.WSMan.Runtime:3.0.0.0 Microsoft.Management.Infrastructure:1.0.0.0; do
  name="${entry%%:*}"
  file="$(find "$work"/out/msil_* -iname "$name.dll" | head -1)"
  [ -n "$file" ] || die "$name.dll is not in the package"
  folder="$gac/$name/v4.0_${entry##*:}__31bf3856ad364e35"
  mkdir -p "$folder"
  cp "$file" "$folder/$name.dll"
done
shell="$windows/system32/WindowsPowerShell/v1.0"
mkdir -p "$shell/Modules"
cp "$work"/out/amd64_microsoft-windows-powershell_31bf*/*.ps1xml \
  "$work"/out/amd64_microsoft.windows.powershell.v3.common_31bf*/*.ps1xml "$shell/"
for manifest in "$work"/out/amd64_microsoft.windows.powershell.v3.common_31bf*/*.psd1; do
  module="$(basename "$manifest" .psd1)"
  mkdir -p "$shell/Modules/$module"
  cp "$manifest" "$shell/Modules/$module/"
done

step "registry"
cat > "$work/powershell.reg" <<'REG'
REGEDIT4

[HKEY_LOCAL_MACHINE\Software\Microsoft\PowerShell\1\PowerShellEngine]
"ApplicationBase"="C:\\windows\\system32\\WindowsPowerShell\\v1.0"
"PowerShellVersion"="2.0"
"PSCompatibleVersion"="1.0, 2.0"
"RuntimeVersion"="v2.0.50727"

[HKEY_LOCAL_MACHINE\Software\Microsoft\PowerShell\1\ShellIds]
"Path"="C:\\windows\\system32\\WindowsPowerShell\\v1.0\\powershell.exe"

[HKEY_LOCAL_MACHINE\Software\Microsoft\PowerShell\3\PowerShellEngine]
"ApplicationBase"="C:\\windows\\system32\\WindowsPowerShell\\v1.0"
"ConsoleHostAssemblyName"="Microsoft.PowerShell.ConsoleHost, Version=3.0.0.0, Culture=neutral, PublicKeyToken=31bf3856ad364e35, ProcessorArchitecture=msil"
"PowerShellVersion"="5.1.14409.1005"
"PSCompatibleVersion"="1.0, 2.0, 3.0, 4.0, 5.0, 5.1"
"RuntimeVersion"="v4.0.30319"
REG
"$bodega" run "$bottle" 'C:\windows\regedit.exe' /S "$inside\\powershell.reg"

check
