#!/usr/bin/env python3
"""The wardens' clothes in co-op: a host and two joining copies, the second one later
(tools/looks_coop.tscn). PASS when each draws the others pixel for pixel in what they have
on: mixed heads, tops, trousers and boots, after a change in the camp, and for the one who
joined after it.

    python godot/tools/looks_coop.py [OUT_DIR] [--window]

Without a window; with --window the one who joins later has one (on a hidden desktop) and
takes a picture of the other two, k_c2_three.png. Each copy has its own APPDATA under
OUT_DIR, never the warden's own saves.
"""
import json
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(PROJECT, "..", "tools"))
import hidden_desktop as HIDDEN  # noqa: E402
GODOT = os.environ.get("GODOT", "C:/Users/arnold/Downloads/Godot_v4.8-stable_mono_win64/Godot_v4.8-stable_mono_win64_console.exe")
ARGS = [a for a in sys.argv[1:] if a != "--window"]
OUT = os.path.abspath(ARGS[0]) if ARGS else os.path.join(os.environ.get("TEMP", "/tmp"), "looks_coop")
ROLES = ["host", "c1", "c2"]


def run(role):
    log = open(os.path.join(OUT, "%s.log" % role), "w", encoding="utf-8")
    env = dict(os.environ)
    env["APPDATA"] = os.path.join(OUT, "appdata_" + role)
    os.makedirs(env["APPDATA"], exist_ok=True)
    mode = ["--resolution", "1280x720"] if role == "c2" and "--window" in sys.argv else ["--headless"]
    return HIDDEN.popen([GODOT] + mode + ["--audio-driver", "Dummy", "--path", PROJECT, "res://tools/looks_coop.tscn", "--",
                                          "--role=%s" % role, "--out=%s" % OUT], stdout=log, stderr=subprocess.STDOUT, env=env)


def end_tree(proc):
    # The console binary starts the game as its child: the whole tree, or it keeps the port.
    subprocess.run(["taskkill", "/T", "/F", "/PID", str(proc.pid)], capture_output=True)


def load(tag):
    p = os.path.join(OUT, tag)
    return json.load(open(p, encoding="utf-8")) if os.path.isfile(p) else None


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        full = os.path.join(OUT, f)
        if os.path.isfile(full):
            os.remove(full)
    procs = [run("host")]
    time.sleep(2.0)
    procs += [run("c1"), run("c2")]
    try:
        for p in procs:
            p.wait(timeout=900)
    except subprocess.TimeoutExpired:
        for p in procs:
            end_tree(p)
        print("LOOKS COOP: FAIL (timed out)")
        return 1
    failures = []
    for role in ROLES:
        text = open(os.path.join(OUT, "%s.log" % role), encoding="utf-8", errors="replace").read()
        if "SCRIPT ERROR" in text:
            failures.append("%s: SCRIPT ERROR in the log" % role)
        failures += ["%s: %s" % (role, l) for l in text.splitlines() if "gave up waiting" in l]
    seen = 0
    # (who looks, their file), (whom they should see, the file those wrote about themselves)
    for eye, whom in [("host_two", ["c1_two"]), ("c1_two", ["host_two"]), ("c1_changed", ["host_three"]),
                      ("host_three", ["c1_three", "c2_three"]), ("c1_three", ["host_three", "c2_three"]),
                      ("c2_three", ["host_three", "c1_three"])]:
        here = load(eye)
        if here is None:
            failures.append("%s wrote nothing" % eye)
            continue
        if len(here["others"]) != len(whom):
            failures.append("%s sees %d others, not %d" % (eye, len(here["others"]), len(whom)))
        for tag in whom:
            them = load(tag)
            if them is None:
                continue
            me = them["me"]
            got = [o for o in here["others"] if o["look"] == me["look"]]
            if not got:
                failures.append("%s does not see %s in %s: %s" % (eye, tag, me["look"], [o["look"] for o in here["others"]]))
                continue
            o = got[0]
            if o["sent"] != me["look"]:
                failures.append("%s was sent %s for %s" % (eye, o["sent"], me["look"]))
            if not (o["on"] == o["sheet"] == me["sheet"]) or o["poses"] != me["poses"]:
                failures.append("%s draws %s otherwise than they are" % (eye, tag))
            else:
                seen += 1
    two, three = load("host_two"), load("host_three")
    if two and three and two["me"]["sheet"] == three["me"]["sheet"]:
        failures.append("the host's change of clothes changed nothing")
    if two and two["me"]["look"][0] < 4:
        failures.append("the host is not in a mix (%s)" % two["me"]["look"])
    print("LOOKS COOP: %s (%d of 9 seen exactly as they are)" % ("PASS" if not failures else "FAIL", seen))
    for f in failures:
        print("  -", f)
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
