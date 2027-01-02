#!/usr/bin/env python3
"""The built app for real, with no window (.sdd/android-support, design 7):
test.py <image.zip> <app.apk> <its package>

In a temporary folder: unpacks the image, starts Android, installs and opens
the app, checks the second start, and that quitting leaves nothing running.
"""
import json
import os
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time

APP = os.path.join(os.path.dirname(os.path.abspath(__file__)), "build/Bodega Android.app/Contents/MacOS/BodegaAndroid")


def ask(home, cmd, **more):
    with open(f"{home}/state.json") as f, socket.socket(socket.AF_UNIX) as s:
        s.connect(json.load(f)["socket"])
        s.sendall((json.dumps({"cmd": cmd, **more}) + "\n").encode())
        return json.loads(s.makefile().readlines()[-1])


def start(home):
    app = subprocess.Popen([APP, "--home", home, "--headless"], env={**os.environ, "AVO_VMM_MUTE": "1"})
    since = time.time()
    while time.time() - since < 90:
        time.sleep(0.5)
        assert app.poll() is None, "the app ended"
        try:
            state = ask(home, "status")
        except (OSError, ValueError):
            continue
        assert state["state"] != "failed", state
        if state["state"] == "running":
            print(f"running after {time.time() - since:.0f} s")
            return app
    app.terminate()
    sys.exit("Android did not start")


def ended(app, home):
    assert app.wait(25) == 0
    assert not os.path.exists(f"{home}/state.json")
    left = subprocess.run(["pgrep", "-f", f"avo-vmm.*{os.path.basename(home)}"], capture_output=True, text=True).stdout
    assert not left, f"still running: {left}"


image, apk, package = sys.argv[1:]
home = tempfile.mkdtemp(prefix="bodega-android-")
app = None
try:
    subprocess.run([APP, "--home", home, "--import", image], check=True, stdout=subprocess.DEVNULL)
    app = start(home)
    assert "done" in ask(home, "install", path=os.path.abspath(apk))
    assert "done" in ask(home, "open", package=package)
    assert "error" in ask(home, "open", package="a.b;id")
    assert "error" in ask(home, "install", path="/nowhere.apk")
    assert "error" in ask(home, "nonsense")
    assert subprocess.run([APP, "--home", home, "--headless", "--open", package], timeout=20).returncode == 0
    ask(home, "quit")
    ended(app, home)
    app = start(home)
    assert "done" in ask(home, "open", package=package), "the app was not kept"
    app.send_signal(signal.SIGTERM)
    ended(app, home)
    print("passed")
finally:
    if app and app.poll() is None:
        app.kill()
        app.wait()
        time.sleep(3)
    shutil.rmtree(home, ignore_errors=True)
