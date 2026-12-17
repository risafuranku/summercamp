"""Exercise the till and inspection with an English host and a Czech guest."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT.parent / "tools"))
import hidden_desktop as hidden  # noqa: E402


def start(out, role, lang):
    profile = out / (role + "_profile")
    profile.mkdir()
    mode = "--headless" if "--headless" in sys.argv or (role == "host" and "--host-headless" in sys.argv) else "--windowed"
    with (out / (role + ".log")).open("w", encoding="utf-8") as log:
        return hidden.popen([os.environ["GODOT"], "--audio-driver", "Dummy", mode,
                             "--max-fps", "30", "--path", str(PROJECT), "--resolution", "1280x720",
                             "res://tools/books_coop.tscn", "--", "--role=" + role, "--lang=" + lang,
                             "--out=" + out.as_posix()], stdout=log, stderr=subprocess.STDOUT,
                            env=dict(os.environ, APPDATA=str(profile)))


def main():
    paths = [arg for arg in sys.argv[1:] if not arg.startswith("--")]
    out = Path(paths[0]).resolve() if paths else Path(tempfile.mkdtemp(prefix="books-"))
    if out.exists() and any(out.iterdir()):
        raise SystemExit("Use an empty output directory.")
    out.mkdir(parents=True, exist_ok=True)
    print("Logs and shots", out, flush=True)
    procs = []
    try:
        procs.append(start(out, "host", "en"))
        # Do not let a slow first camp exhaust the joining machine's timeout.
        deadline = time.monotonic() + 480
        while not (out / "host_up").exists():
            if procs[0].poll() is not None or time.monotonic() > deadline:
                raise SystemExit("BOOKS COOP: FAIL starting host")
            time.sleep(0.3)
        procs.append(start(out, "client", "cs"))
        for proc in procs:
            proc.wait(timeout=600)
    finally:
        for proc in procs:
            if proc.poll() is None:
                proc.kill()
                proc.wait()
    failed = []
    for role, proc in zip(("host", "client"), procs):
        log = (out / (role + ".log")).read_text(encoding="utf-8", errors="replace")
        pages = [json.loads(s[6:]) for s in log.splitlines() if s.startswith("BOOKS ")]
        if proc.returncode or "SCRIPT ERROR" in log or "gave up waiting" in log or "RESUMED true" not in log:
            failed.append(role + " failed or could not resume")
        if "SHELVES true" not in log or ("BOUGHT cobs true" if role == "host" else "BOUGHT butter true") not in log:
            failed.append(role + " miscounted a delivery")
        if role == "client" and ("FOLLOWED true" not in log or "JOURNAL true" not in log):
            failed.append("receipt did not lead to the stand and back")
        if role == "client" and "DELAYED true 1 true" not in log:
            failed.append("did not submit the delayed order")
        if len(pages) != 1 or pages[0][:5] != [role, role == "client", True, True, "good"]:
            failed.append(role + " missing, shifted or unfrozen books")
            continue
        coda, rows = pages[0][5:]
        if ("v knize" if role == "client" else "in the book") not in coda or "x2" not in rows[4][1]:
            failed.append(role + " lost the count or the local language")
    print("BOOKS COOP:", "FAIL " + ", ".join(failed) if failed else "PASS")
    return int(bool(failed))


if __name__ == "__main__":
    sys.exit(main())
