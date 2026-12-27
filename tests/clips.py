#!/usr/bin/env python3
"""rice-clips with real videos (needs ffmpeg; skipped without it)"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
if not shutil.which("ffmpeg"):
    print("1..0 # skipped: no ffmpeg")
    sys.exit(0)
n = 0


def ok(good, what):
    global n
    n += 1
    print("%s %d - %s" % ("ok" if good else "not ok", n, what))
    if not good:
        sys.exit(1)


with tempfile.TemporaryDirectory() as h:
    d = h + "/Videos/Recordings"
    os.makedirs(d)
    f = d + "/Game 1 & 'two'.mp4"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "testsrc2=s=1280x720:r=30:d=6", "-f", "lavfi", "-i", "sine=d=6", "-c:v", "libx264", "-preset", "ultrafast",
                    "-pix_fmt", "yuv420p", "-c:a", "aac", f], check=True)
    env = dict(os.environ, HOME=h, XDG_DATA_HOME=h + "/share")
    env["PATH"] = h + "/bin:" + env["PATH"]
    os.makedirs(h + "/bin")
    for x in ("xdg-user-dir", "gio", "notify-send"):
        open(h + "/bin/" + x, "w").write("#!/bin/sh\nexit 1\n")
        os.chmod(h + "/bin/" + x, 0o755)

    def run(*a):
        return subprocess.run([sys.executable, ROOT + "/bin/rice-clips", *a], env=env, capture_output=True, text=True)

    def clips():
        return json.loads(run("list").stdout)["clips"]

    def make(*a):
        r = run("make", f, *a)
        l = r.stdout.strip().split("\n")
        return l[-1][5:] if l[-1].startswith("DONE ") else "", r.stderr.strip(), l

    def look(p):
        j = json.loads(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "stream=codec_type,width,height:format=duration", "-of", "json", p]))
        v = [s for s in j["streams"] if s["codec_type"] == "video"][0]
        return v["width"], v["height"], float(j["format"]["duration"]), any(s["codec_type"] == "audio" for s in j["streams"])

    c = clips()
    ok(len(c) == 1 and (c[0]["w"], c[0]["h"], c[0]["fps"]) == (1280, 720, 30) and abs(c[0]["sec"] - 6) < 0.2 and os.path.isfile(c[0]["thumb"]), "the recordings, with a picture")
    ok(len(json.loads(run("strip", f).stdout)["frames"]) == 12, "frames along it")
    p, e, l = make("--from", "1", "--to", "3.5")
    w, hh, s, a = look(p)
    l0 = p
    ok((w, hh) == (1280, 720) and abs(s - 2.5) < 0.15 and a and "PROGRESS 100" in l, "a part, with its sound, and it says how far it is")
    ok(look(make("--size", "480")[0])[:2] == (854, 480), "smaller")
    ok(look(make("--size", "2160")[0])[:2] == (1280, 720), "never blown up")
    ok(look(make("--shape", "square", "--to", "1")[0])[:2] == (720, 720), "square")
    ok(look(make("--shape", "tall", "--size", "720", "--to", "1", "--fill")[0])[:2] == (720, 1280), "tall, for a phone")
    w, hh, s, a = look(make("--speed", "2", "--mute")[0])
    ok(abs(s - 3) < 0.15 and not a, "twice as fast, without sound")
    ok(abs(look(make("--speed", "0.25", "--to", "1")[0])[2] - 4) < 0.3, "slow")
    p = make("--mb", "0.4")[0]
    ok(0 < os.path.getsize(p) <= 400000, "no bigger than you said")
    ok(make("--mb", "0.01")[1].startswith("ERROR too long"), "... or it says that it cannot")
    p = make("--gif", "--to", "1", "--size", "240")[0]
    ok(p.endswith(".gif") and open(p, "rb").read(3) == b"GIF" and look(p)[1] == 240, "a GIF")
    p = make("--gif", "--mb", "0.5")[0]
    ok(0 < os.path.getsize(p) <= 500000, "a GIF that fits")
    ok(make("--from", "5.95")[1].startswith("ERROR") and make("--shape", "round")[1].startswith("ERROR") and run("make", "/etc/passwd").returncode == 1, "nonsense is refused")
    ok(not [x for x in os.listdir(d) if ".part" in x], "nothing half made is left behind")
    run("star", f)
    q = run("rename", f, "Best ../one").stdout.strip()
    ok(q == d + "/Best ..one.mp4" and [x["star"] for x in clips() if x["path"] == q] == [True], "a new name, the star stays")
    r = run("rename", q, os.path.basename(l0)[:-4])
    ok(r.returncode == 1 and os.path.isfile(q), "a name that is taken is refused")
    q = [x["path"] for x in clips() if x["star"]][0]
    run("trash", q)
    ok(q not in [x["path"] for x in clips()] and len(os.listdir(h + "/share/Trash/files")) == 1, "to the trash, not gone")
    s = json.loads(run("replay", "state").stdout)
    ok(s["on"] is False and s["seconds"] == 30, "the last moments: off until you turn them on")
    # a stand-in for the recorder: it writes a file when it is told to
    open(h + "/bin/gpu-screen-recorder", "w").write("""#!%s
import shutil, signal, sys, time
a = sys.argv
if "bad" in open(a[a.index("-o") + 1] + "/../mode").read():
    sys.exit("no graphics card")
signal.signal(signal.SIGUSR1, lambda *_: shutil.copy(%r, a[a.index("-o") + 1] + "/Replay_1.mp4"))
signal.signal(signal.SIGINT, lambda *_: sys.exit(0))
while True:
    time.sleep(0.05)
""" % (sys.executable, l0))
    os.chmod(h + "/bin/gpu-screen-recorder", 0o755)
    open(h + "/Videos/mode", "w").write("good")
    run("replay", "start")
    ok(json.loads(run("replay", "state").stdout)["on"] is False, "a login does not turn it on by itself")
    run("replay", "length", "60")
    try:
        r = run("replay", "on")
        s = json.loads(run("replay", "state").stdout)
        ok(r.returncode == 0 and s["on"] and s["seconds"] == 60, "on")
        r = run("replay", "save")
        ok(r.stdout.strip().endswith("/Replay_1.mp4") and "Replay_1.mp4" in open(h + "/.cache/rice/rec-card").read(), "the last moments are saved, their card comes up")
    finally:
        run("replay", "off")
    import time
    time.sleep(0.4)
    ok(json.loads(run("replay", "state").stdout)["on"] is False and run("replay", "save").returncode == 1, "off again")
    open(h + "/Videos/mode", "w").write("bad")
    r = run("replay", "on")
    ok(r.returncode == 1 and "no graphics card" in r.stderr and json.loads(run("replay", "state").stdout)["on"] is False, "it says why it did not start")
print("1..%d" % n)
