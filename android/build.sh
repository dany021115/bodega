#!/usr/bin/env bash
# Builds "Bodega Android.app", the optional Android engine, into android/build:
# Avo at the commit in inputs.json with patches/, its renderer, and our app.
# Needs Xcode, Rust, cmake and ninja, on an Apple silicon Mac.
#   build.sh [avo checkout to clone from, for offline work]
set -euo pipefail
cd "$(dirname "$0")"
read_input() { python3 -c 'import json,sys; print(json.load(open("inputs.json"))["avo"][sys.argv[1]])' "$1"; }
COMMIT="$(read_input commit)"
AVO=build/avo
APP="build/Bodega Android.app"

if [ ! -d "$AVO/.git" ]; then
  git clone --quiet "${1:-$(read_input url)}" "$AVO"
fi
git -C "$AVO" cat-file -e "$COMMIT^{commit}" 2>/dev/null || git -C "$AVO" fetch --quiet origin "$COMMIT"
git -C "$AVO" checkout --quiet --force "$COMMIT"
git -C "$AVO" submodule update --quiet --init vendor/avo_kit
for patch in "$PWD"/patches/*.patch; do git -C "$AVO" apply "$patch"; done

# The three parts touch different folders. The renderer keeps its own stamp.
(cd "$AVO" && scripts/build-gfxstream.sh) & renderer=$!
(cd "$AVO/engine/hvf" && cargo build --quiet --release --locked --bin avo-vmm) & engine=$!
swift build --quiet -c release --product BodegaAndroid
wait "$renderer"; wait "$engine"

BIN="$(swift build -c release --show-bin-path)"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/"
cp "$BIN/BodegaAndroid" "$AVO/engine/hvf/target/release/avo-vmm" "$APP/Contents/MacOS/"
cp -R Resources/*.lproj "$BIN"/*.bundle "$APP/Contents/Resources/"
ditto "$AVO/build/gfxstream" "$APP/Contents/Resources/gfxstream"
cp "$AVO/LICENSE" "$APP/Contents/Resources/LICENSE-Avo"
cp "$AVO/NOTICE" "$APP/Contents/Resources/NOTICE-Avo"
cp NOTICE.md LICENSE-avo-vmm "$APP/Contents/Resources/"
cp ../LICENSE "$APP/Contents/Resources/LICENSE"
cp .build/checkouts/swift-protobuf/LICENSE.txt "$APP/Contents/Resources/LICENSE-SwiftProtobuf"
../tool/lan_licenses.py aarch64-apple-darwin "$AVO/engine/hvf" avo-vmm > "$APP/Contents/Resources/avo-vmm-licenses.txt"

# Ad hoc, as Bodega: inside out, and only the engine may make virtual machines.
find "$APP/Contents/Resources" -name '*.dylib' -exec codesign --force --sign - {} +
codesign --force --sign - --entitlements "$AVO/engine/hvf/hypervisor.entitlements" "$APP/Contents/MacOS/avo-vmm"
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"
echo "$PWD/$APP"
