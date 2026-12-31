#!/usr/bin/env bash
# Applies wine/patches to the pinned CrossOver source, as build.yml does, without building anything.
# Needs curl, python3, tar and patch. Bash 3.2 compatible.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: tool/check_wine_patches.sh [--source FILE] [--dir FOLDER] [--help]

Downloads the source pinned in wine/inputs.json, checks its SHA-256, and applies the series in order.
It stops at the first patch that fails and lists every patch that needed fuzz.

  --source FILE   a copy of the pinned tarball already on disk (its SHA-256 is checked too)
  --dir FOLDER    where to unpack; it must not exist (default: a new temporary folder)
  --help          shows this usage
USAGE
}

source_file=""
dir=""
while [ $# -gt 0 ]; do
  case "$1" in
    --source) source_file="${2:?missing FILE after --source}"; shift 2 ;;
    --dir) dir="${2:?missing FOLDER after --dir}"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "unknown argument: $1" >&2; usage >&2; exit 1 ;;
  esac
done

case "$source_file" in ""|/*) ;; *) source_file="$PWD/$source_file" ;; esac
case "$dir" in ""|/*) ;; *) dir="$PWD/$dir" ;; esac

wine="$(cd "$(dirname "$0")/../wine" && pwd)"
if [ -z "$dir" ]; then
  dir="$(mktemp -d)"
else
  [ ! -e "$dir" ] || { echo "$dir exists already" >&2; exit 1; }
  mkdir -p "$dir"
fi

pinned() { python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["wine"][sys.argv[2]])' "$wine/inputs.json" "$1"; }
if [ -z "$source_file" ]; then
  source_file="$dir/crossover-sources.tar.gz"
  curl -fSL -o "$source_file" "$(pinned url)"
fi
if command -v shasum >/dev/null; then sum="shasum -a 256"; else sum="sha256sum"; fi
echo "$(pinned sha256)  $source_file" | $sum -c -

mkdir "$dir/src"
tar -xzf "$source_file" -C "$dir/src"
cd "$dir/src/sources/wine"

fuzzy=""
count=0
for p in "$wine"/patches/*.patch; do
  name="$(basename "$p")"
  if ! out="$(patch -p1 <"$p" 2>&1)"; then
    echo "$out"
    echo "FAILED: $name (tree left in $PWD)" >&2
    exit 1
  fi
  count=$((count + 1))
  case "$out" in *fuzz*) fuzzy="$fuzzy $name" ;; esac
done

echo "all $count patches apply (tree in $PWD)"
[ -z "$fuzzy" ] || echo "with fuzz, worth a look:$fuzzy"
