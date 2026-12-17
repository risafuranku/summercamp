#!/usr/bin/env python3
"""Developer mode for two (tools/dev_coop.tscn): PASS when the host's developer camp is one on the
other machine too, and the party it calls and the switch it flips from its panel are in the host's
camp and on both (the party at the barrier, waiting).

    python godot/tools/dev_coop.py [OUT_DIR]
"""
import json
import os
import shutil
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)
# The windows on a desktop of their own: never the user's mouse (tools/hidden_desktop.py).
sys.path.insert(0, os.path.join(PROJECT, "..", "tools"))
import hidden_desktop as HIDDEN  # noqa: E402
GODOT = os.environ.get("GODOT", "C:/Users/arnold/Downloads/Godot_v4.8-stable_mono_win64/Godot_v4.8-stable_mono_win64_console.exe")
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.environ.get("TEMP", "/tmp"), "dev_coop")


def run(role):
    log = open(os.path.join(OUT, "%s.log" % role), "w", encoding="utf-8")
    # Each machine's records into a folder of its own here (never the warden's zaznamy/).
    env = dict(os.environ)
    env["SUMMERCAMP_ZAZNAMY"] = os.path.join(OUT, "zaznamy_" + role)
    return HIDDEN.popen([GODOT, "--audio-driver", "Dummy", "--path", PROJECT, "--resolution", "1280x720", "res://tools/dev_coop.tscn", "--",
                             "--role=%s" % role, "--out=%s" % OUT], stdout=log, stderr=subprocess.STDOUT, env=env)


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        p = os.path.join(OUT, f)
        if os.path.isfile(p):
            os.remove(p)
        elif f.startswith("zaznamy_"):
            shutil.rmtree(p)
    host = run("host")
    time.sleep(2.0)
    client = run("client")
    try:
        client.wait(timeout=900)
        host.wait(timeout=120)
    except subprocess.TimeoutExpired:
        for p in (host, client):
            subprocess.run(["taskkill", "/T", "/F", "/PID", str(p.pid)], capture_output=True)
        print("DEV COOP: FAIL (timed out)")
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
            if line.startswith("DEV_TAG "):
                a = json.loads(line[len("DEV_TAG "):])
                tags[a[0]] = a[1:]
    for k in sorted(tags):
        print("  %s %s" % (k, tags[k]))
    hb, cb = tags.get("host_before"), tags.get("client_before")
    if not hb or not cb or hb[0] is not True or cb[0] is not True or hb[1] is not False or cb[1] is not False:
        failures.append("a developer camp on both, bookings off: %s %s" % (hb, cb))
    ha, ca = tags.get("host_after"), tags.get("client_after")
    if not ha or ha[1] is not True or ha[2] != 3 or ha[3] not in ("expected", "waiting"):
        failures.append("the party and the switch in the host's camp: %s" % ha)
    if not ca or not ha or ca[1:] != ha[1:]:
        failures.append("the same on the other machine: %s against %s" % (ca, ha))
    # Builder 98 all open (the developer camp's "dev_unlock") on the other machine too.
    if any(not t or len(t) < 5 or t[4] is not True for t in (hb, cb, ha, ca)):
        failures.append("Builder 98 all open on both: %s %s %s %s" % (hb, cb, ha, ca))
    def records(role):
        root = os.path.join(OUT, "zaznamy_" + role)
        return [os.path.join(root, d) for d in os.listdir(root)] if os.path.isdir(root) else []
    hr, cr = records("host"), records("client")
    note = open(os.path.join(hr[0], "zaznam.md"), encoding="utf-8").read() if hr and os.path.isfile(os.path.join(hr[0], "zaznam.md")) else ""
    print("  records: host %s, client %s" % ([os.listdir(r) for r in hr], len(cr)))
    if len(hr) != 1 or cr or "Z druheho stroje" not in note or not os.path.isfile(os.path.join(hr[0], "snimek.jpg")):
        failures.append("the other's record kept on the host's machine (host %d, client %d)" % (len(hr), len(cr)))
    print("DEV COOP: %s" % ("PASS" if not failures else "FAIL"))
    for f in failures:
        print("  " + f)
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
