#!/usr/bin/env python3
"""The game's mix, measured where it plays (tools/mix_listen.gd): each place of SCENES is
played headless on the Dummy driver and every bus recorded; the report says, a place a block,
how loud each bus and the whole are by ear, and what sounded, the loudest first: its own file's
loudness at the player's volume and distance (before the buses' effects), so an estimate.

    python godot/tools/mix_listen.py [--only camp,night] [--out DIR] [--report]

dB(A): A-weighted, average over the listening; "top": the loudest 0.4 s (a loop at its
average, a one-shot above it); "peak" of the samples, above -1 dBFS it clips; "hi": the part of
the power above 5 kHz (hiss, rustle, clatter). --report reads the last run again.
"""
import argparse
import hashlib
import json
import os
import subprocess
import sys
import tempfile

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)
GODOT = os.environ.get("GODOT", "C:/Users/arnold/Downloads/Godot_v4.8-stable_mono_win64/Godot_v4.8-stable_mono_win64_console.exe")


TRIP = "_interior_manager.town_trip()."


def ev(text):
    return ["eval", text]


def wait(s):
    return ["wait", s]


def walk(name, s, keys=("W",)):
    out = [["keyhold", k, True] for k in keys]
    return out + [wait(0.6), ["listen", name, s]] + [["keyhold", k, False] for k in reversed(keys)]


CAMP = [["wait_menu"], ev("_on_menu_test_night('podniky')"), ["wait_gameplay"], wait(5.0)]
OUT_THERE = ev("_player.set('global_position', grid_manager.grid_to_world(Vector2i(world_generator.gate_tile().x, 5)) + Vector3(0, 0.2, 0))")


def room(kind, name, hours, s=14.0):
    return [ev("debug_jump_to(1, %.1f)" % hours), wait(1.5),
            ev("_interior_manager.handle_structure_interact(debug_structure_of_type('%s'))" % kind), wait(5.0), ["listen", name, s],
            ev("_interior_manager.close_everything()"), wait(2.5)]


# The day's and the night's loops come in over up to 15 s after a jump of the clock.
SETTLE = 22.0
SCENES = {
    "menu": [["wait_menu"], wait(4.0), ["listen", "menu", 14.0]],
    "camp": CAMP + [wait(SETTLE), ["listen", "day_stand", 16.0]] + walk("day_walk", 6.0) + [OUT_THERE] + walk("day_run", 4.0, ("Shift", "W")) + [
        OUT_THERE, ev("debug_jump_to(1, 18.6)"), wait(SETTLE), ["listen", "dusk_stand", 14.0]],
    "storm": CAMP + [ev("weather_system.set_weather(4)"), wait(75.0), ["listen", "rain_stand", 12.0], ev("weather_system.set_weather(5)"), wait(75.0), ["listen", "storm_stand", 20.0]],
    "night": CAMP + [ev("debug_jump_to(1, 22.4)"), wait(SETTLE), ["listen", "night_stand", 16.0]] + walk("night_walk", 6.0),
    "girl": [["wait_menu"], ev("_on_menu_test_night('girl')"), ["wait_gameplay"], wait(7.0), ["listen", "girl_near", 20.0]],
    "rooms": CAMP + room("pub", "pub", 19.0) + room("restaurant", "bistro", 12.5) + room("vecerka", "jednota", 11.0),
    "office": [["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], wait(3.0), ["listen", "office_pc", 12.0],
               ev("_interior_manager._building_interior._exit_crt_view()"), wait(3.0), ["listen", "office", 16.0]],
    "bus": [["wait_menu"], ev("_on_menu_test_night('bus')"), ["wait_gameplay"], wait(3.0),
            ev(TRIP + "_open_machine('camp')"), wait(0.6), ev(TRIP + "_machine._clicked('row:1')"), wait(0.3), ev(TRIP + "_machine._clicked('coin')"), ev(TRIP + "_machine._start_print()"),
            wait(1.9), ev(TRIP + "_machine._clicked('ticket')"), wait(0.3), ev(TRIP + "_machine.close_view()"), ["listen", "bus_stop", 10.0],
            ["until", TRIP + "bus_at('camp') != null and " + TRIP + "bus_at('camp').is_door_open()", 60.0], wait(1.0), ev(TRIP + "_board('camp')"), wait(2.0),
            ev(TRIP + "_ride._punch()"), wait(0.6), ev(TRIP + "_ride._punch_view._clicked('ticket')"), wait(2.0), ev(TRIP + "_ride._punch_view.close_view()"), wait(0.5),
            ev(TRIP + "_ride._try_sit(" + TRIP + "_ride.first_free_seat(0))"), wait(3.0), ["listen", "bus_climb", 7.0], wait(5.0), ["listen", "bus_cruise", 22.0]],
}


def a_weight(f):
    f2 = np.maximum(f, 1.0) ** 2
    r = (12194.0 ** 2 * f2 ** 2) / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194.0 ** 2))
    return r * 1.2589


def measure(x, rate):
    if len(x) < 512 or np.abs(x).max() < 1e-6:
        return None
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / rate)
    y = np.fft.irfft(spec * a_weight(f), len(x))
    win = int(rate * 0.4)
    run = np.concatenate([[0.0], np.cumsum(y ** 2)])
    pw = ((run[win:] - run[:-win]) / win)[::win // 4] if len(y) > win else np.array([np.mean(y ** 2)])
    p = np.abs(spec) ** 2
    db = lambda v: 10.0 * np.log10(max(v, 1e-12))
    return {"avg": db(np.mean(y ** 2)), "top": db(pw.max()), "low": db(np.percentile(pw, 10)), "peak": 20.0 * np.log10(np.abs(x).max()), "hi": p[f > 5000].sum() / p.sum()}


COPIES = {}
_own = {}


def own_loudness(file):
    """The loudest 0.4 s of a file by ear, dB(A)."""
    path = os.path.join(PROJECT, file)
    if file not in _own:
        _own[file] = -30.0
        if os.path.exists(path):
            import imageio_ffmpeg
            r = subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-v", "error", "-t", "60", "-i", path, "-ac", "1", "-ar", "44100", "-f", "f32le", "-"], capture_output=True)
            m = measure(np.frombuffer(r.stdout, "<f4").astype(float), 44100)
            _own[file] = m["top"] if m else -99.0
    return _own[file]


def report(out):
    for d, _dirs, files in os.walk(os.path.join(PROJECT, "assets", "sfx")):
        for f in files:
            if f.endswith(".mp3"):
                p = os.path.join(d, f)
                COPIES[hashlib.md5(open(p, "rb").read()).hexdigest()] = os.path.relpath(p, PROJECT).replace("\\", "/")
    for name in sorted(n[:-5] for n in os.listdir(out) if n.endswith(".json")):
        d = json.load(open(os.path.join(out, name + ".json"), encoding="utf-8"))
        print("\n== %s  %s" % (name, d["clock"]))
        rows = []
        for bus in d["sends"]:
            p = os.path.join(out, "%s_%s.f32" % (name, bus))
            m = measure(np.fromfile(p, "<f4"), d["rate"]) if os.path.exists(p) else None
            if m and m["top"] > -75:
                rows.append((bus, d["sends"][bus], m))
        first = ["Master", "Music", "Sfx", "Voices"]
        rows.sort(key=lambda r: (first.index(r[0]) if r[0] in first else 9, -r[2]["avg"]))
        for bus, to, m in rows:
            print("  %-18s %6.1f dB(A)  top %6.1f  low %6.1f  peak %5.1f%s  hi %3d%%  -> %s" % (bus, m["avg"], m["top"], m["low"], m["peak"], " CLIPS" if m["peak"] > -1.0 else "", m["hi"] * 100, to))
        heard = []
        for file, e in d["played"].items():
            file = COPIES.get(file[1:], file) if file.startswith("#") else file
            own = own_loudness(file)
            at = own + e["db"]
            if e.get("unit", 0) and e["near"] >= 0:
                at -= 20.0 * np.log10(max(e["near"], 0.1) / e["unit"])
                if e.get("max", 0):      # Godot fades it to nothing at its max_distance too
                    at += 20.0 * np.log10(max(1.0 - e["near"] / e["max"], 1e-6))
            if at > -70.0:
                heard.append((at, "      %6.1f  %-46s %-18s x%-3d %6.1f dB%s" % (at, file.replace("assets/sfx/", ""), e["bus"], e["n"], e["db"], "  %.1f m" % e["near"] if e["near"] >= 0 else "")))
        for _at, line in sorted(heard, reverse=True)[:18]:
            print(line)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--out", default=os.path.join(tempfile.gettempdir(), "mix_listen"))
    ap.add_argument("--report", action="store_true")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    if not a.report:
        env = dict(os.environ, APPDATA=os.path.join(a.out, "appdata"))
        for scene in (a.only.split(",") if a.only else SCENES):
            steps = os.path.join(a.out, "steps_%s.txt" % scene)
            json.dump(SCENES[scene], open(steps, "w"))
            log = open(os.path.join(a.out, "log_%s.txt" % scene), "w", encoding="utf-8")
            r = subprocess.run([GODOT, "--headless", "--audio-driver", "Dummy", "--path", PROJECT, "res://tools/mix_listen.tscn", "--",
                                "--steps=%s" % steps.replace("\\", "/"), "--out=%s" % a.out.replace("\\", "/")], stdout=log, stderr=subprocess.STDOUT, env=env, timeout=420)
            print("%s: exit %d" % (scene, r.returncode), file=sys.stderr)
    report(a.out)


if __name__ == "__main__":
    main()
