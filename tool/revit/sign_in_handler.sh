#!/usr/bin/env bash
# Lets the Mac's browser hand Autodesk's sign-in back to a bottle. macOS only, Bash 3.2 compatible.
# Autodesk signs in on its own page in the default browser, then opens an adskidmgr: or adsk.idmgr: address, which
# Autodesk's Identity Manager handles on Windows. macOS knows no program for those addresses; the small app this makes
# passes each one, unread, to the bottle's start.exe, which runs the program Autodesk registered for it.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: tool/revit/sign_in_handler.sh [--bodega FILE] [--remove] <bottle>

  --bodega FILE   the bodega command line program (default: the one in PATH)
  --remove        takes the app away again
  --help          shows this usage

The app is ~/Applications/Bodega Autodesk sign-in.app. The address goes to the bottle and nowhere else, but like every
program Bodega runs it stays, arguments and all, in the bottle's run log until Bodega drops old logs.
USAGE
}

bodega=""
bottle=""
remove=""
while [ $# -gt 0 ]; do
  case "$1" in
    --bodega) bodega="${2:?missing FILE after --bodega}"; shift 2 ;;
    --remove) remove=yes; shift ;;
    --help|-h) usage; exit 0 ;;
    -*) echo "unknown argument: $1" >&2; usage >&2; exit 1 ;;
    *) [ -z "$bottle" ] || { usage >&2; exit 1; }; bottle="$1"; shift ;;
  esac
done
[ "$(uname -s)" = "Darwin" ] || { echo "this only works on macOS" >&2; exit 1; }

app="$HOME/Applications/Bodega Autodesk sign-in.app"
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
if [ -n "$remove" ]; then
  [ -d "$app" ] || { echo "nothing to remove"; exit 0; }
  "$lsregister" -u "$app" || true
  rm -r "$app"
  echo "removed $app"
  exit 0
fi

# The names go into AppleScript text below, so they must hold nothing AppleScript reads as code.
case "$bottle" in ""|*[!A-Za-z0-9._-]*) echo "bottle names: letters, digits, dot, dash and underscore" >&2; usage >&2; exit 1 ;; esac
[ -n "$bodega" ] || bodega="$(command -v bodega || true)"
[ -x "$bodega" ] || { echo "bodega not found: name it with --bodega" >&2; exit 1; }
bodega="$(cd "$(dirname "$bodega")" && pwd)/$(basename "$bodega")"
case "$bodega" in *[\"\\]*) echo "$bodega: a quote or a backslash in the path" >&2; exit 1 ;; esac

work="$(mktemp -d)"
trap 'rm -r "$work"' EXIT
cat > "$work/handler.applescript" <<SCRIPT
on open location address
	if address does not start with "adskidmgr:" and address does not start with "adsk.idmgr:" then return
	do shell script quoted form of "$bodega" & " run $bottle " & quoted form of "C:\\\\windows\\\\system32\\\\start.exe" & " " & quoted form of address & " >/dev/null 2>&1 &"
end open location
SCRIPT

mkdir -p "$HOME/Applications"
[ ! -e "$app" ] || rm -r "$app"
osacompile -o "$app" "$work/handler.applescript"
plist="$app/Contents/Info.plist"
buddy() { /usr/libexec/PlistBuddy -c "$1" "$plist"; }
buddy "Add :CFBundleIdentifier string io.bodega.autodesk-sign-in" 2>/dev/null ||
  buddy "Set :CFBundleIdentifier io.bodega.autodesk-sign-in"
buddy "Add :LSUIElement bool true"
buddy "Add :CFBundleURLTypes array"
buddy "Add :CFBundleURLTypes:0 dict"
buddy "Add :CFBundleURLTypes:0:CFBundleURLName string Autodesk sign-in"
buddy "Add :CFBundleURLTypes:0:CFBundleURLSchemes array"
buddy "Add :CFBundleURLTypes:0:CFBundleURLSchemes:0 string adskidmgr"
buddy "Add :CFBundleURLTypes:0:CFBundleURLSchemes:1 string adsk.idmgr"
# Changing Info.plist broke the signature osacompile gave it.
codesign --force --sign - "$app"
"$lsregister" -f "$app"
echo "made $app for $bottle"
