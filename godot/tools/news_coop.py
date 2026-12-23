#!/usr/bin/env python3
"""News of finished work, for two (tools/news_coop.tscn): PASS when whoever did a thing gets
no message about it, the other warden does, and both do when one of the hands did it.

    python godot/tools/news_coop.py [OUT_DIR]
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
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.environ.get("TEMP", "/tmp"), "news_coop")
# step -> (what is said of it, who reads it)
WANT = {
    "host_room": ("is ready", ["client"]),
    "client_room": ("is ready", ["host"]),
    "hands_room": ("is ready", ["host", "client"]),
    "host_mends": ("repaired", ["client"]),
    "client_mends": ("repaired", ["host"]),
    "client_checks_in": ("checked in", ["host"]),
}


def run(role):
    log = open(os.path.join(OUT, "%s.log" % role), "w", encoding="utf-8")
    env = dict(os.environ)
    env["APPDATA"] = os.path.join(OUT, "appdata_%s" % role)
    os.makedirs(env["APPDATA"], exist_ok=True)
    return HIDDEN.popen([GODOT, "--audio-driver", "Dummy", "--path", PROJECT, "--resolution", "960x540", "res://tools/news_coop.tscn", "--",
                         "--role=%s" % role, "--out=%s" % OUT, "--lang=en"], stdout=log, stderr=subprocess.STDOUT, env=env)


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
        client.wait(timeout=300)
        host.wait(timeout=60)
    except subprocess.TimeoutExpired:
        for p in (host, client):
            p.kill()
        print("NEWS COOP: timed out")
    failures = []
    said = {}
    for role in ("host", "client"):
        text = open(os.path.join(OUT, "%s.log" % role), encoding="utf-8", errors="replace").read()
        if "SCRIPT ERROR" in text:
            failures.append("%s: SCRIPT ERROR" % role)
        for line in text.splitlines():
            if line.startswith("NEWS_TAG "):
                who, step, lines = json.loads(line[len("NEWS_TAG "):])
                said[(who, step)] = lines
    for step, (what, readers) in WANT.items():
        for role in ("host", "client"):
            lines = said.get((role, step))
            print("  %-16s %-6s %s" % (step, role, lines))
            if lines is None:
                failures.append("%s: nothing from the %s" % (step, role))
                continue
            n = sum(what in l for l in lines)
            if n != (1 if role in readers else 0):
                failures.append("%s: the %s read %d line(s) of it, want %d" % (step, role, n, 1 if role in readers else 0))
    print("NEWS COOP: %s" % ("PASS" if not failures else "FAIL"))
    for f in failures:
        print("  - " + f)
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
