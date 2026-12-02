#!/usr/bin/env python3
"""Regenerates packages/engine/lib/fixes_data.dart from highball-db (CC0-1.0).

    tool/import_fixes.py [--src DIR] [--commit SHA] [--out FILE]

Without --src it downloads the pinned commit. One entry per game of db/games,
with its recipe of recipes/games (same id) and a summary of db/reports.
Only what the engine can apply is kept; everything else is counted and
reported, never dropped silently:

  - environment steps whose variable is in ENV_ALLOWED,
  - registry steps under HKCU or HKLM\\Software,
  - dlloverride steps,
  - file steps under the prefix's Steam library (the user applies them, D9),
  - the renderer, as the Mac's backend (wined3d is Bodega's wine),
  - the runtimes Bodega has (RUNTIMES), from the recipe's requires,
  - the notes and the known issues, as text (in English, as upstream wrote them).

A step Bodega already does (COVERED), or one a game does not need here
(NOT_NEEDED), is dropped with the reason written there. Any other step left out
is named in the entry's leftOut, which the app shows.

Every kept step and backend is for the Mac, the only place upstream verified
them: a host applies only what is tagged for it (see fixes.dart).
"""
import argparse
import collections
import glob
import io
import json
import os
import statistics
import sys
import tarfile
import urllib.request

COMMIT = "bc72f85d3670ba793451ac5b95759acfadb84f4d"
REPO = "gauthierpiarrette/highball-db"
# Variables our Wine and Bodega know, each checked in Bodega's own files: the
# MVK_CONFIG_* pair in its libMoltenVK.dylib and CX_FWD_COMPAT_GL_CTX in its
# winemac.so (CrossOver's LGPL Wine tree), measured on 2026-12-02. HB_* belong to
# Highball's own patches, FEX_* to the arm64 line, and the other CX_* and MVK_*
# to builds Bodega does not have.
ENV_ALLOWED = {
    "ROSETTA_ADVERTISE_AVX",
    "D3DM_VENDOR_ID",
    "D3DM_DEVICE_ID",
    "D3DM_DEVICE_DESCRIPTION",
    "VKD3D_FEATURE_LEVEL",
    "VKD3D_SHADER_MODEL",
    "VKD3D_CONFIG",
    "DXVK_CONFIG",
    "MVK_CONFIG_SHADER_COMPRESSION_ALGORITHM",
    "MVK_CONFIG_SHOULD_MAXIMIZE_CONCURRENT_COMPILATION",
    "CX_FWD_COMPAT_GL_CTX",
}
# Steps Bodega already does, by (type, name, value); a None value is any value.
COVERED = {
    # Bodega's d3dmetal backend sets it to its own copy (platform_mac.dart).
    ("environment", "CX_APPLEGPTK_LIBD3DSHARED_PATH", None),
    # It turns off a Highball feature that Bodega's Wine does not have.
    ("environment", "HB_FIBER_MIRROR", "0"),
    # msync is Bodega's default on the Mac.
    ("sync", None, "msync"),
}
# Steps one game does not need in Bodega, by (game, type).
NOT_NEEDED = {
    # It names csgo.exe, which CS2 does not run, its options are d3d9's, and
    # Bodega runs CS2 with DXMT.
    ("counter-strike-2", "dxvkconfig"),
}
# Where a file step may write: the one Steam library Bodega knows (apps.dart).
FILE_ROOT = "Program Files (x86)/Steam/steamapps/common/"
REGISTRY_ROOTS = ("HKCU\\", "HKLM\\Software\\")
# Highball's renderers that Bodega's Mac has, by Bodega's name.
BACKENDS = {"dxmt": "dxmt", "d3dmetal": "d3dmetal", "dxvk": "dxvk", "wined3d": "wine"}
# The ids of packages/engine/lib/dependencies.dart (fixes_test checks every one).
RUNTIMES = {
    "vcrun2005", "vcrun2008", "vcrun2010", "vcrun2012", "vcrun2013", "vcrun2022",
    "dotnet48", "d3dx9", "d3dx10", "d3dx11_43", "d3dcompiler_47", "xact", "physx", "corefonts",
}
BLOCKED = {"blocked-anticheat", "blocked-publisher"}
OUT = os.path.join(os.path.dirname(__file__), "..", "packages", "engine", "lib", "fixes_data.dart")


def fetch(commit):
    url = f"https://codeload.github.com/{REPO}/tar.gz/{commit}"
    with urllib.request.urlopen(url, timeout=120) as response:
        data = response.read()
    tar = tarfile.open(fileobj=io.BytesIO(data), mode="r:gz")
    root = tar.getnames()[0].split("/")[0]
    target = os.path.join(os.environ.get("TMPDIR", "/tmp"), f"highball-db-{commit[:7]}")
    tar.extractall(target, filter="data")
    return os.path.join(target, root)


def issues(items):
    return [
        {"symptom": i["symptom"], "cause": i.get("cause") or "", "fix": i.get("fix") or ""}
        for i in items or []
    ]


def summary(path, skipped):
    """Count, median and last day of a game's reports; its file names the game."""
    if not os.path.exists(path):
        return None
    ratings, dates = [], []
    for line in open(path):
        if not line.strip():
            continue
        report = json.loads(line)
        rating = str(report.get("rating"))
        if rating not in {"1", "2", "3", "4", "5"}:
            skipped["report without a rating"] += 1
            continue
        ratings.append(int(rating))
        dates.append((report.get("date") or "")[:10])
    if not ratings:
        return None
    return {"count": len(ratings), "median": statistics.median_low(ratings), "last": max(dates)}


def covered(step):
    kind = step["type"]
    if kind == "environment":
        key = (kind, step["name"], step["value"])
    elif kind == "sync":
        key = (kind, None, step["sync"])
    else:
        return False
    return key in COVERED or (key[0], key[1], None) in COVERED


def file_path_ok(path):
    parts = path.split("/")
    return (path.startswith(FILE_ROOT) and "\\" not in path
            and all(part not in ("", ".", "..") for part in parts))


def left_label(step):
    kind = step["type"]
    if kind == "environment":
        return step["name"]
    if kind == "copy":
        return "copy " + step["to"].split("/")[-1]
    return kind


def convert(game, recipe, reports, skipped):
    gid = game["id"]
    steps, notes = [], []
    if game.get("notes"):
        notes.append(game["notes"])
    renderer = game.get("renderer")
    requires = []
    left = []
    if recipe:
        renderer = recipe.get("renderer") or renderer
        for step in recipe["steps"]:
            kind = step["type"]
            if kind == "note":
                notes.append(step["text"])
            elif kind == "environment" and step["name"] in ENV_ALLOWED:
                steps.append({"type": "env", "name": step["name"], "value": step["value"], "platforms": ["mac"]})
            elif kind == "registry" and step["key"].startswith(REGISTRY_ROOTS):
                steps.append({
                    "type": "registry", "key": step["key"], "name": step["name"],
                    "valueType": step["valueType"], "data": step["data"], "platforms": ["mac"],
                })
            elif kind == "dlloverride":
                steps.append({"type": "dlloverride", "value": step["value"], "platforms": ["mac"]})
            elif kind == "renderer":
                renderer = step["renderer"]
            elif kind == "file" and file_path_ok(step["path"]):
                steps.append({"type": "file", "file": step["path"], "data": step["contents"], "platforms": ["mac"]})
            elif covered(step):
                skipped[f"covered {left_label(step)}"] += 1
            elif (gid, kind) in NOT_NEEDED:
                skipped[f"not needed {gid} {kind}"] += 1
            else:
                label = step.get("name", "") if kind == "environment" else ""
                skipped[f"step {kind} {label}".rstrip()] += 1
                left.append(left_label(step))
        for need in recipe.get("requires", []):
            if need in RUNTIMES:
                requires.append(need)
            else:
                skipped[f"requires {need}"] += 1
    backends = {}
    if renderer in BACKENDS:
        backends["mac"] = BACKENDS[renderer]
    elif renderer:
        skipped[f"renderer {renderer}"] += 1
    cheat = game.get("anticheat")
    verified = (recipe or {}).get("lastVerified")
    if verified:
        verified = {k: verified.get(k) for k in ("date", "engine", "chip")}
    elif game.get("verified"):
        verified = {"date": game.get("lastVerified"), "engine": game["verified"].get("engine"),
                    "chip": game["verified"].get("chip")}
    else:
        verified = None
    return {
        "id": gid,
        "title": game["title"],
        "steam": game.get("steam_appid"),
        "status": "blocked" if game["status"] in BLOCKED else "community",
        "backends": backends,
        "antiCheat": {"names": cheat["names"], "verdict": cheat["macVerdict"]} if cheat else None,
        "reports": reports,
        "nativeMac": bool(game.get("nativeMac")),
        "optIn": bool((recipe or {}).get("optIn")),
        # Only when a recipe step was left out: the app names them, and an
        # opt-in fix without all its steps is not offered (ES1, GF5).
        **({"leftOut": left} if left else {}),
        "requires": requires,
        "steps": steps,
        "notes": notes,
        "knownIssues": issues(game.get("knownIssues")) + issues((recipe or {}).get("knownIssues")),
        "verified": verified,
        "source": f"db/games/{gid}.json",
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--src", help="a highball-db checkout; default: download the pinned commit")
    parser.add_argument("--commit", default=COMMIT)
    parser.add_argument("--out", default=OUT)
    args = parser.parse_args()
    src = args.src or fetch(args.commit)

    recipes = {}
    for path in glob.glob(os.path.join(src, "recipes", "games", "*.json")):
        recipe = json.load(open(path))
        recipes[recipe["id"]] = recipe
    skipped = collections.Counter()
    entries = []
    for path in sorted(glob.glob(os.path.join(src, "db", "games", "*.json"))):
        game = json.load(open(path))
        reports = summary(os.path.join(src, "db", "reports", game["id"] + ".jsonl"), skipped)
        entries.append(convert(game, recipes.pop(game["id"], None), reports, skipped))
    for gid in recipes:
        skipped[f"recipe without a game: {gid}"] += 1
    entries.sort(key=lambda e: e["id"])

    # One game per line: a diff shows which games changed.
    text = "[\n" + ",\n".join(json.dumps(e, ensure_ascii=False) for e in entries) + "\n]"
    if "'''" in text:
        sys.exit("a string holds ''', which the Dart raw string cannot carry")
    header = (
        f"/// Per-game configurations (F1), from {REPO} at {args.commit[:7]} (CC0-1.0):\n"
        "/// db/games, recipes/games and a summary of db/reports.\n"
        "/// Generated by tool/import_fixes.py: do not edit by hand. Text in the app, not a file,\n"
        "/// because `dart compile exe` carries no assets. Notes and known issues are in English, as upstream wrote them.\n"
        "/// Nothing here comes from CrossOver's data.\n"
        "const fixesCommit = '" + args.commit + "';\n"
        "const fixesJson = r'''\n"
    )
    with open(args.out, "w") as out:
        out.write(header + text + "\n''';\n")

    count = lambda test: sum(1 for e in entries if test(e))
    print(f"{len(entries)} games -> {os.path.normpath(args.out)}")
    print(f"  with steps {count(lambda e: e['steps'])}, with a backend {count(lambda e: e['backends'])}, "
          f"blocked {count(lambda e: e['status'] == 'blocked')}, with reports {count(lambda e: e['reports'])}, "
          f"with runtimes {count(lambda e: e['requires'])}, "
          f"leaving something out {count(lambda e: e.get('leftOut'))}")
    for what, times in sorted(skipped.items()):
        done = what.startswith(("covered ", "not needed "))
        print(f"  {'' if done else 'skipped '}{what}: {times}")


if __name__ == "__main__":
    main()
