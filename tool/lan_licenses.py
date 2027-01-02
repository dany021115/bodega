#!/usr/bin/env python3
"""Usage: lan_licenses.py <rust-target> [<crate folder> <name>] > notices.txt

The license notices of every crate bodega-lan (or the program <name> of
<crate folder>) links on <rust-target>: its name,
version, SPDX license, and the license files the crate ships (MIT and the
like ask for them to go with the binary).
"""
import json
import os
import subprocess
import sys

target = sys.argv[1]
lan = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lan")
program = "bodega-lan"
if len(sys.argv) > 2:
    lan, program = sys.argv[2:4]
meta = json.loads(subprocess.check_output(
    ["cargo", "metadata", "--format-version", "1", "--locked",
     "--filter-platform", target], cwd=lan))
used = {node["id"] for node in meta["resolve"]["nodes"]}
print(f"{program} links these crates. Their licenses follow.\n")
for package in sorted(meta["packages"], key=lambda p: (p["name"], p["version"])):
    if package["id"] not in used or package["source"] is None:
        continue
    print("=" * 72)
    print(f'{package["name"]} {package["version"]}: {package.get("license") or "see below"}')
    folder = os.path.dirname(package["manifest_path"])
    for name in sorted(os.listdir(folder)):
        if name.upper().startswith(("LICENSE", "LICENCE", "COPYING", "NOTICE", "COPYRIGHT")):
            path = os.path.join(folder, name)
            if os.path.isfile(path):
                print(f"\n--- {name}\n")
                with open(path, encoding="utf-8", errors="replace") as f:
                    print(f.read().rstrip())
    print()
