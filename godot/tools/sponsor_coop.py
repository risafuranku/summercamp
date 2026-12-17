#!/usr/bin/env python3
"""A sponsor for two (tools/sponsor_coop.tscn): PASS when the other warden accepts the brewery's
letter (the deal in the host's camp and on both), the billboard is offered on both, and once the
host built it the deal has its board on both and both billboards carry the brewery's poster.

    python godot/tools/sponsor_coop.py [OUT_DIR]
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
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.environ.get("TEMP", "/tmp"), "sponsor_coop")


def run(role):
    log = open(os.path.join(OUT, "%s.log" % role), "w", encoding="utf-8")
    return HIDDEN.popen([GODOT, "--audio-driver", "Dummy", "--path", PROJECT, "--resolution", "1280x720", "res://tools/sponsor_coop.tscn", "--",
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
        print("SPONSOR COOP: FAIL (timed out)")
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
            if line.startswith("SPONSOR_TAG "):
                a = json.loads(line[len("SPONSOR_TAG "):])
                tags[a[0]] = a[1:]
    for k in sorted(tags):
        print("  %s %s" % (k, tags[k]))
    hd, cd = tags.get("host_deal"), tags.get("client_deal")
    if not hd or hd[0] != [["beer", ""]] or hd[1] is not True:
        failures.append("the deal in the host's camp, the billboard offered: %s" % hd)
    if not cd or cd[:2] != hd[:2]:
        failures.append("the deal on the other machine: %s against %s" % (cd, hd))
    hb, cb = tags.get("host_board"), tags.get("client_board")
    if not hb or hb[0] != [["beer", "9:8"]] or hb[1] is not False or hb[2] != "sponsor_beer.png":
        failures.append("the board built on the host with the brewery's poster: %s" % hb)
    if not cb or not hb or cb != hb:
        failures.append("the same on the other machine: %s against %s" % (cb, hb))
    print("SPONSOR COOP: %s" % ("PASS" if not failures else "FAIL"))
    for f in failures:
        print("  " + f)
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
