#!/usr/bin/env python3
"""The corn stand for two: a host and a joining copy (tools/stand_coop.tscn), then what each
saw of the stand compared. PASS when the cob the host handed over is served on both
machines, the joining one sees the host at the counter (and gets the husking instead),
and the cob it husked reaches the host's bowl.

    python godot/tools/stand_coop.py [OUT_DIR]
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
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.environ.get("TEMP", "/tmp"), "stand_coop")


def run(role):
    log = open(os.path.join(OUT, "%s.log" % role), "w", encoding="utf-8")
    return HIDDEN.popen([GODOT, "--audio-driver", "Dummy", "--path", PROJECT, "--resolution", "1280x720", "res://tools/stand_coop.tscn", "--",
                             "--role=%s" % role, "--out=%s" % OUT], stdout=log, stderr=subprocess.STDOUT)


def end_tree(proc):
    # The console binary starts the game as its child: the whole tree, or it keeps the port.
    subprocess.run(["taskkill", "/T", "/F", "/PID", str(proc.pid)], capture_output=True)


def tagged(role):
    text = open(os.path.join(OUT, "%s.log" % role), encoding="utf-8", errors="replace").read()
    out = {}
    for line in text.splitlines():
        m = re.search(r'-> \["STAND (\w+) (\w+)", (.*)\]\s*$', line)
        if m:
            out[m.group(2)] = m.group(3).strip()
    return text, out


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        if not f.endswith(".log"):
            os.remove(os.path.join(OUT, f))
    host = run("host")
    time.sleep(2.0)
    client = run("client")
    try:
        client.wait(timeout=900)
        host.wait(timeout=120)
    except subprocess.TimeoutExpired:
        end_tree(host)
        end_tree(client)
        print("STAND COOP: FAIL (timed out)")
        return 1
    failures = []
    ht, h = tagged("host")
    ct, c = tagged("client")
    for role, text in (("host", ht), ("client", ct)):
        if "SCRIPT ERROR" in text:
            failures.append("%s: SCRIPT ERROR in the log" % role)
        if "gave up waiting" in text:
            failures.append("%s: gave up waiting" % role)
    print("host:", h)
    print("client:", c)
    if not h.get("served") or h.get("served", "").startswith("0") or h.get("served") != c.get("served"):
        failures.append("served differs or nothing served (host %s, client %s)" % (h.get("served"), c.get("served")))
    if '"counter"' not in c.get("taken", ""):
        failures.append("the joining machine does not see the host at the counter: %s" % c.get("taken"))
    if c.get("open", "").strip('"') != "husk":
        failures.append("the joining warden did not get the husking: %s" % c.get("open"))
    if not c.get("bowl") or h.get("after_client", "").strip() != c.get("bowl", "").strip():
        failures.append("the cob husked on the joining machine is not in the host's bowl (host %s, client %s)" % (h.get("after_client"), c.get("bowl")))
    # The host beside the joining warden at the counter's station, at work (25. 11.).
    hf = re.search(r"STAND client host_fig (-?[\d.]+) (-?[\d.]+) (\w+) (\w+)", ct)
    if not hf or abs(float(hf.group(1)) - (-0.65)) > 0.1 or hf.group(3) != "cook" or hf.group(4) != "true":
        failures.append("the host not at the counter's station at work: %s" % (hf.group(0) if hf else "none"))
    # The host's dressed cob on the board, seen at the husking (station3d.coop_view, 25. 11.).
    bd = c.get("board", "")
    if not bd or bd.startswith("-1") or not bd.endswith("true"):
        failures.append("the joining warden does not see the host's cob on the board: %s" % bd)
    # The splash of the cob the host dropped in the pot (sync "sbit", 22. 12.).
    if int(c.get("bits", "0") or 0) < 1:
        failures.append("the joining warden does not see what flies off the host's work: %s" % c.get("bits"))
    print("STAND COOP: %s" % ("PASS" if not failures else "FAIL"))
    for f in failures:
        print("  -", f)
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
