#!/usr/bin/env python3
"""The camp's lamps for two: a host and a joining copy (tools/lamps_coop.tscn). PASS when at
dusk and after the power comes back the same lamps catch in the same order on both machines,
one after another, each within a second of the other machine's.

    python godot/tools/lamps_coop.py [OUT_DIR] [--headless]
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
PLACES = [a for a in sys.argv[1:] if not a.startswith("--")]
OUT = PLACES[0] if PLACES else os.path.join(os.environ.get("TEMP", "/tmp"), "lamps_coop")


def run(role):
    log = open(os.path.join(OUT, "%s.log" % role), "w", encoding="utf-8")
    # A profile of its own for each: never the player's saves.
    profile = os.path.join(OUT, role + "_profile")
    os.makedirs(profile, exist_ok=True)
    return HIDDEN.popen([GODOT, "--audio-driver", "Dummy", "--headless" if HEADLESS else "--windowed", "--max-fps", "30",
                         "--path", PROJECT, "--resolution", "1280x720", "res://tools/lamps_coop.tscn", "--",
                         "--role=%s" % role, "--out=%s" % OUT], stdout=log, stderr=subprocess.STDOUT,
                        env=dict(os.environ, APPDATA=profile))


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
        print("LAMPS COOP: FAIL (timed out)")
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
            if line.startswith("LAMP_TAG "):
                a = json.loads(line[len("LAMP_TAG "):])
                tags[a[0]] = a[1:]
    for when, lit in (("before", 0), ("dusk", 5), ("cut", 0), ("back", 5)):
        h, c = tags.get("host_" + when), tags.get("client_" + when)
        if h is None or c is None:
            failures.append("%s: a machine said nothing (host %s, other %s)" % (when, h, c))
            continue
        if h[0] != lit or c[0] != lit:
            failures.append("%s: %d lit on the host, %d on the other, want %d" % (when, h[0], c[0], lit))
        if lit == 0:
            continue
        ho, co = [x[0] for x in h[1]], [x[0] for x in c[1]]
        if len(ho) != lit or ho != co:
            failures.append("%s: not the same lamps in the same order (host %s, other %s)" % (when, ho, co))
            continue
        off = [round(b[1] - a[1], 2) for a, b in zip(h[1], c[1])]
        took = [round(x[1][-1][1] - x[1][0][1], 2) for x in (h, c)]
        print("  %s: %s | the other machine later by %s s | first to last %s s" % (when, " ".join(ho), off, took))
        if max(abs(x) for x in off) > 1.0:
            failures.append("%s: a lamp more than a second apart: %s" % (when, off))
        if min(took) < 1.0:
            failures.append("%s: they came on together (%s s)" % (when, took))
    print("LAMPS COOP: %s" % ("PASS" if not failures else "FAIL"))
    for f in failures:
        print("  " + f)
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
