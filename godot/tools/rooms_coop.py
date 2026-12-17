#!/usr/bin/env python3
"""Seen from the camp, for two (tools/rooms_coop.tscn): PASS when the joining warden outside
sees the door open before the host is in, and the host's figure in the room where the host
stands: a cabin (at each of its windows), a caravan and a pub.

    python godot/tools/rooms_coop.py [OUT_DIR]
"""
import os
import re
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)
# The windows on a desktop of their own: never the user's mouse (tools/hidden_desktop.py).
sys.path.insert(0, os.path.join(PROJECT, "..", "tools"))
import hidden_desktop as HIDDEN  # noqa: E402
GODOT = os.environ.get("GODOT", "C:/Users/arnold/Downloads/Godot_v4.8-stable_mono_win64/Godot_v4.8-stable_mono_win64_console.exe")
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.environ.get("TEMP", "/tmp"), "rooms_coop")


def run(role, out, kind):
    log = open(os.path.join(out, "%s.log" % role), "w", encoding="utf-8")
    env = dict(os.environ)
    env["APPDATA"] = os.path.join(OUT, "appdata_%s" % role)
    os.makedirs(env["APPDATA"], exist_ok=True)
    return HIDDEN.popen([GODOT, "--audio-driver", "Dummy", "--path", PROJECT, "--resolution", "960x540", "res://tools/rooms_coop.tscn", "--",
                             "--role=%s" % role, "--out=%s" % out, "--kind=%s" % kind], stdout=log, stderr=subprocess.STDOUT, env=env)


def round_of(kind):
    out = os.path.join(OUT, kind)
    os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):
        p = os.path.join(out, f)
        if os.path.isfile(p):
            os.remove(p)
    host = run("host", out, kind)
    time.sleep(2.0)
    client = run("client", out, kind)
    try:
        client.wait(timeout=420)
        host.wait(timeout=60)
    except subprocess.TimeoutExpired:
        for p in (host, client):
            p.kill()
        print("ROOMS COOP: timed out")
    h = open(os.path.join(out, "host.log"), encoding="utf-8", errors="replace").read()
    c = open(os.path.join(out, "client.log"), encoding="utf-8", errors="replace").read()
    failures = []
    print("--", kind)
    for name, t in (("host", h), ("client", c)):
        if "SCRIPT ERROR" in t:
            failures.append("%s: SCRIPT ERROR" % name)
    d = re.search(r"ROOMS_DOOR door told (-?\d+) ms, in flag (-?\d+) ms", c)
    if not d or int(d.group(1)) < 0 or int(d.group(2)) < 0 or int(d.group(1)) >= int(d.group(2)):
        failures.append("the door did not open before the warden was in: %s" % (d.group(0) if d else "no line"))
    else:
        print("door told %d ms before the warden was in" % (int(d.group(2)) - int(d.group(1))))
    for s in ("s0", "s1"):
        hm = re.search(r'ROOMS_TAG \["host %s", (-?[\d.]+), (-?[\d.]+)\]' % s, h)
        cm = re.search(r'ROOMS_TAG \["client %s", (-?[\d.]+), (-?[\d.]+), (\d+), (\w+), (\w+)\]' % s, c)
        if not hm or not cm:
            failures.append("%s: no line" % s)
            continue
        print(s, "host at", hm.group(1), hm.group(2), "figure at", cm.group(1), cm.group(2), "figures", cm.group(3), "visible", cm.group(4), "room taken", cm.group(5))
        if int(cm.group(3)) != 1 or cm.group(4) != "true" or abs(float(hm.group(1)) - float(cm.group(1))) > 0.2 or abs(float(hm.group(2)) - float(cm.group(2))) > 0.2:
            failures.append("%s: the figure is not where the host stands" % s)
    return ["%s: %s" % (kind, f) for f in failures]


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    os.makedirs(OUT, exist_ok=True)
    failures = []
    for kind in ("cabin", "caravan", "pub"):
        failures += round_of(kind)
    print("ROOMS COOP: " + ("PASS" if not failures else "FAIL"))
    for f in failures:
        print(" -", f)
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
