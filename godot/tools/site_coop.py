#!/usr/bin/env python3
"""Building takes time, for two (tools/site_coop.tscn): PASS when the cabin the host ordered
and the pub the other ordered stand as sites on both machines, and as the cabin and the pub
on both once the host's clock has done their work.

    python godot/tools/site_coop.py [OUT_DIR] [--headless]
"""
import json
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)
# The windows on a desktop of their own: never the user's mouse (tools/hidden_desktop.py).
sys.path.insert(0, os.path.join(PROJECT, "..", "tools"))
import hidden_desktop as HIDDEN  # noqa: E402
GODOT = os.environ.get("GODOT", "C:/Users/arnold/Downloads/Godot_v4.8-stable_mono_win64/Godot_v4.8-stable_mono_win64_console.exe")
HEADLESS = "--headless" in sys.argv
_args = [a for a in sys.argv[1:] if a != "--headless"]
OUT = _args[0] if _args else os.path.join(os.environ.get("TEMP", "/tmp"), "site_coop")


def run(role):
    log = open(os.path.join(OUT, "%s.log" % role), "w", encoding="utf-8")
    return HIDDEN.popen([GODOT] + (["--headless"] if HEADLESS else []) + ["--audio-driver", "Dummy", "--path", PROJECT, "--resolution", "1280x720", "res://tools/site_coop.tscn", "--",
                             "--role=%s" % role, "--out=%s" % OUT], stdout=log, stderr=subprocess.STDOUT)


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        p = os.path.join(OUT, f)
        if os.path.isfile(p):
            os.remove(p)
    host = run("host")
    time.sleep(2.0)
    client = run("client")
    try:
        client.wait(timeout=900)
        host.wait(timeout=120)
    except subprocess.TimeoutExpired:
        for p in (host, client):
            subprocess.run(["taskkill", "/T", "/F", "/PID", str(p.pid)], capture_output=True)
        print("SITE COOP: FAIL (timed out)")
        return 1
    failures = []
    tags = {}
    for role in ("host", "client"):
        text = open(os.path.join(OUT, "%s.log" % role), encoding="utf-8", errors="replace").read()
        if "SCRIPT ERROR" in text:
            failures.append("%s: SCRIPT ERROR" % role)
        if "gave up waiting" in text:
            failures.append("%s: gave up waiting" % role)
        for line in text.splitlines():
            if line.startswith("SITE_TAG "):
                a = json.loads(line[len("SITE_TAG "):])
                tags[a[0]] = a[1:]
    for k in sorted(tags):
        print("  %s %s" % (k, tags[k]))
    want = {
        "host_cabin": ["site", "", ["10:10"], 1],
        "client_cabin": ["site", "", ["10:10"], 1],
        "host_pub": ["site", "site", ["10:10", "14:10"], 2],
        "client_pub": ["site", "site", ["10:10", "14:10"], 2],
        "host_done": ["cabin_1", "pub", [], 0],
        "client_done": ["cabin_1", "pub", [], 0],
    }
    for k, v in want.items():
        if tags.get(k) != v:
            failures.append("%s: %s, want %s" % (k, tags.get(k), v))
    print("SITE COOP: %s" % ("PASS" if not failures else "FAIL"))
    for f in failures:
        print("  " + f)
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
