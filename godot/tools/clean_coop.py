#!/usr/bin/env python3
"""Cleaning a room, for two (tools/clean_coop.tscn): PASS when the mess the host mopped half of
is mopped in the same places on the other's machine, to the pixel, and is gone and done on
both once the other has finished it; and when a fallen branch the host sawed half of is half
gone on the other's machine too, the strokes heard there, and off the path on both once the
other has finished it.

    python godot/tools/clean_coop.py [OUT_DIR] [--headless]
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
OUT = _args[0] if _args else os.path.join(os.environ.get("TEMP", "/tmp"), "clean_coop")


def run(role):
    log = open(os.path.join(OUT, "%s.log" % role), "w", encoding="utf-8")
    return HIDDEN.popen([GODOT] + (["--headless"] if HEADLESS else []) + ["--audio-driver", "Dummy", "--path", PROJECT, "--resolution", "1280x720", "res://tools/clean_coop.tscn", "--",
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
        print("CLEAN COOP: FAIL (timed out)")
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
            if line.startswith("CLEAN_TAG "):
                a = json.loads(line[len("CLEAN_TAG "):])
                tags[a[0]] = a[1:]
    for k in sorted(tags):
        print("  %s %s" % (k, tags[k]))
    none = ["", -1, "", None]
    t = {k: tags.get(k, none) for k in ("host_before", "client_before", "host_half", "client_half", "host_after", "client_after")}
    if t["host_before"][0] == "" or t["host_before"] != t["client_before"] or t["host_before"][1] != 0:
        failures.append("not the same mess to begin with")
    if t["host_half"][1] <= 0 or t["host_half"][3] is not False or t["host_half"][2] in ("", "0"):
        failures.append("the host did not get half of it done: %s" % t["host_half"])
    if t["host_half"] != t["client_half"]:
        failures.append("half done they see: %s and %s" % (t["host_half"], t["client_half"]))
    if t["host_after"][3] is not True or t["client_after"][3] is not True:
        failures.append("not done on both: %s and %s" % (t["host_after"], t["client_after"]))
    y = {k: tags.get("yard_" + k, ["", 0.0, -1, None]) for k in ("host_before", "client_before", "host_half", "client_half", "host_after", "client_after")}
    if y["host_before"][0] != "open" or y["client_before"][:3] != y["host_before"][:3] or y["host_before"][2] <= 0:
        failures.append("not the same branch to begin with: %s and %s" % (y["host_before"], y["client_before"]))
    if y["host_half"][:3] != y["client_half"][:3] or not 0 < y["host_half"][2] < y["host_before"][2]:
        failures.append("half sawn they see: %s and %s" % (y["host_half"], y["client_half"]))
    if y["client_half"][3] is not True:
        failures.append("the host's saw was not heard on the other's machine")
    # (On the other's machine what is over leaves the list with the host's next pulse.)
    if y["host_after"][0] != "done" or not y["client_after"][0] in ("done", "none") or y["host_after"][2] or y["client_after"][2]:
        failures.append("the branch is not gone on both: %s and %s" % (y["host_after"], y["client_after"]))
    print("CLEAN COOP: %s" % ("PASS" if not failures else "FAIL"))
    for f in failures:
        print("  " + f)
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
