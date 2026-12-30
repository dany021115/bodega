#!/usr/bin/env bash
# Makes a bottle ready for Autodesk Revit 2027's own installer. macOS on Apple Silicon, Bash 3.2 compatible.
# It installs Microsoft's .NET Framework 4.8 and WebView2 through Bodega, which checks their size and SHA-256.
# It does not download, install or change anything of Autodesk's. See README.md beside this file.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: tool/revit/prepare_bottle.sh [--bodega COMMAND] [--backend dxmt|dxvk] <bottle>

  --bodega COMMAND   the bodega command line program (default: bodega, from PATH)
  --backend NAME     the renderer for the bottle (default: dxmt)
  --help             shows this usage

It needs an engine built with patches 0032 and later: without them Autodesk's installer refuses its own packages.
.NET takes about an hour under Rosetta and looks frozen meanwhile; let it finish. Running it again on the same bottle goes
on where it stopped: what is installed already is left alone.
USAGE
}

bodega="bodega"
backend="dxmt"
bottle=""
while [ $# -gt 0 ]; do
  case "$1" in
    --bodega) bodega="${2:?missing COMMAND after --bodega}"; shift 2 ;;
    --backend) backend="${2:?missing NAME after --backend}"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    -*) echo "unknown argument: $1" >&2; usage >&2; exit 1 ;;
    *) [ -z "$bottle" ] || { usage >&2; exit 1; }; bottle="$1"; shift ;;
  esac
done
[ -n "$bottle" ] || { usage >&2; exit 1; }
case "$backend" in dxmt|dxvk) ;; *) echo "--backend is dxmt or dxvk" >&2; exit 1 ;; esac
command -v "$bodega" >/dev/null || { echo "$bodega not found: name it with --bodega" >&2; exit 1; }

step() { printf '\n== %s\n' "$*"; }
# Whether a line of $1 is exactly $2. Not grep -q on a pipe: it leaves early, and pipefail then calls the writer failed.
has() { grep -qxF "$2" <<< "$1"; }
install() {
  if has "$("$bodega" deps list "$bottle")" "$1 $2 installed"; then
    echo "$1 is in $bottle already"
  else
    "$bodega" deps install "$bottle" "$1" "$2"
  fi
}
reg_add() { "$bodega" run "$bottle" 'C:\windows\system32\reg.exe' add "$@" /f; }

case "$bottle" in *[!A-Za-z0-9_-]*) usage >&2; exit 1 ;; esac

# Bodega says nothing when a bottle asks for a renderer that isn't installed in its data folder.
step "renderer $backend"
if has "$("$bodega" backend list)" "$backend: installed"; then
  echo "$backend is installed"
else
  "$bodega" backend install "$backend"
fi

step "bottle $bottle"
if [ -d "$("$bodega" folder)/bottles/$bottle" ]; then
  echo "$bottle exists already: going on with it"
else
  "$bodega" create "$bottle"
fi

step ".NET Framework 4.8 (about an hour)"
install dotnet48 all

step "WebView2, for sign-in and Revit's Home page"
install webview2 x64

step "Windows 11"
"$bodega" run "$bottle" 'C:\windows\system32\winecfg.exe' /v win11

# Programs built for .NET 2.0 to 3.5 run on 4.8 instead of asking for a runtime the bottle doesn't have. The
# question comes from mscoree in a window nobody sees when the 32-bit value is missing.
step ".NET 4.8 for older .NET programs"
reg_add 'HKLM\Software\Microsoft\.NETFramework' /v OnlyUseLatestCLR /t REG_DWORD /d 1
reg_add 'HKLM\Software\Wow6432Node\Microsoft\.NETFramework' /v OnlyUseLatestCLR /t REG_DWORD /d 1

"$bodega" backend set "$bottle" "$backend"

step "done: next is install_powershell.sh $bottle"
