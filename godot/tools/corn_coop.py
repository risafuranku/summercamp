#!/usr/bin/env python3
"""The corn maze for two: a host in the camp and a joining copy in the maze
(tools/corn_coop.tscn). PASS when the joining warden sees the lost guest drawn from where
they stand and one scarecrow, hears the sleeve, has the scarecrow's face and the hit, sees
the guest run to where the host has them, is whispered to by the boy and gets his face;
and none of it reaches the host's screen, ear or health.

    python godot/tools/corn_coop.py [OUT_DIR]
"""
import json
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
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.environ.get("TEMP", "/tmp"), "corn_coop")


def run(role):
    log = open(os.path.join(OUT, "%s.log" % role), "w", encoding="utf-8")
    return HIDDEN.popen([GODOT, "--audio-driver", "Dummy", "--path", PROJECT, "--resolution", "1280x720", "res://tools/corn_coop.tscn", "--",
                             "--role=%s" % role, "--out=%s" % OUT], stdout=log, stderr=subprocess.STDOUT)


def tags(role):
    text = open(os.path.join(OUT, "%s.log" % role), encoding="utf-8", errors="replace").read()
    out = {}
    for m in re.finditer(r'CORN_TAG \["CORN \w+ (\w+)", (.*)\]', text):
        out[m.group(1)] = json.loads(m.group(2))
    return text, out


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
        print("CORN COOP: FAIL (timed out)")
        return 1
    failures = []
    ht, h = tags("host")
    ct, c = tags("client")
    for role, text in (("host", ht), ("client", ct)):
        if "gave up waiting" in text:
            failures.append("%s: gave up waiting" % role)
        for line in text.splitlines():
            if "SCRIPT ERROR" in line:
                failures.append("%s: %s" % (role, line.strip()))
                break
    print("host:", h)
    print("client:", c)
    def want(where, got, ok, why):
        if not ok:
            failures.append("%s: %s, got %s" % (where, why, got))

    want("guest", c.get("guest"), c.get("guest") == [True, True], "the client sees one picture of the guest")
    want("scarecrows", c.get("scarecrows"), c.get("scarecrows") == [False, True], "the host's scarecrow in place of the field's own")
    want("led", h.get("led"), h.get("led") is True, "the client leads them")
    want("ears_take", c.get("ears_take"), "corn_sleeve" in (c.get("ears_take") or []), "the client hears the sleeve")
    want("host ears_take", h.get("ears_take"), "corn_sleeve" not in (h.get("ears_take") or []), "the host does not")
    want("bolted", h.get("bolted"), (h.get("bolted") or [True])[0] is False, "the guest is let go at the strike")
    want("screen", c.get("screen"), (c.get("screen") or [False, 100])[0] and c["screen"][1] < 100, "the face and the hit are the client's")
    want("host screen", h.get("screen"), h.get("screen") == [False, 100], "the host's screen and health are left alone")
    want("ears_strike", c.get("ears_strike"), "scarecrow_hit" in (c.get("ears_strike") or []), "the client hears the hit")
    want("host ears_strike", h.get("ears_strike"), "scarecrow_hit" not in (h.get("ears_strike") or []), "the host does not")
    ga, gb = c.get("guest_at") or [], h.get("guest_at") or []
    want("guest_at", (ga, gb), len(ga) == 2 and len(gb) == 2 and abs(ga[0] - gb[0]) + abs(ga[1] - gb[1]) < 1.0, "the guest ran to the same place on both")
    want("after", c.get("after"), c.get("after") == [True, False], "the client's own scarecrow is back")
    seek = [x for x in (c.get("ears_seek") or []) if x.split("_")[0] in ("cold", "warm", "hot")]
    want("ears_seek", c.get("ears_seek"), bool(seek), "the boy whispers to the client")
    want("boy_screen", c.get("boy_screen"), (c.get("boy_screen") or [False, 100])[0] and c["boy_screen"][1] < 100, "his face and the hit are the client's")
    want("ears_boy", c.get("ears_boy"), "shriek" in (c.get("ears_boy") or []), "the client hears him shriek")
    want("host boy_screen", h.get("boy_screen"), h.get("boy_screen") == [False, 100], "the host's screen and health are left alone")
    want("host ears_boy", h.get("ears_boy"), not (h.get("ears_boy") or []), "the host hears nothing of him")
    print("CORN COOP: %s" % ("PASS" if not failures else "FAIL"))
    for f in failures:
        print("  -", f)
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
