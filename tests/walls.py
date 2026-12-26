#!/usr/bin/env python3
"""rice-walls: the list comes at once while previews are still being made, then with previews, sizes and colors"""
import json
import os
import shutil
import subprocess
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOL = ROOT + "/bin/rice-walls"
n = 0


def ok(c, what):
    global n
    n += 1
    print(("ok" if c else "not ok"), n, "-", what)
    if not c:
        raise SystemExit(1)


H = tempfile.mkdtemp()
W = H + "/Pictures/Wallpapers"
os.makedirs(W)
os.makedirs(H + "/bin")
for name in ("red one.jpg", "ąć #1 100%.png", "grey.jpg", "film.mp4"):
    open(W + "/" + name, "w").write("x")
# ImageMagick and ffmpeg that take their time; the color of a picture is in its name
fake = H + "/bin/fake"
open(fake, "w").write('''#!/usr/bin/env python3
import os, sys, time
a = sys.argv[1:]
me = os.path.basename(sys.argv[0])
open(%r, "a").write(me + " " + " ".join(a) + "\\n")
if me == "ffprobe": print("1280,720"); raise SystemExit
if "-format" in a: print("3840 2160"); raise SystemExit
if a[-1] == "rgb:-":
    src = open(a[0][:-3]).read()
    sys.stdout.buffer.write(bytes((200, 20, 20) if "red" in src else (90, 90, 92)) * 1024); raise SystemExit
time.sleep(0.4)
open(a[-1], "w").write(" ".join(a))
''' % (H + "/calls"))
os.chmod(fake, 0o755)
for t in ("magick", "ffmpeg", "ffprobe"):
    os.symlink(fake, H + "/bin/" + t)
env = dict(os.environ, HOME=H, PATH=H + "/bin:" + os.environ["PATH"], WALLPAPER_DIR="")


def ask():
    a = time.time()
    p = subprocess.run(["python3", TOOL, "list"], env=env, stdout=subprocess.PIPE, timeout=20)
    return json.loads(p.stdout), time.time() - a


j, sec = ask()
ok(len(j["walls"]) == 4 and all(w["thumb"] == "" for w in j["walls"]), "every wallpaper is in the first list, the previews are not there yet")
ok(sec < 1.2, "the list does not wait for the previews (%.2f s)" % sec)
for _ in range(60):
    time.sleep(0.2)
    j, _s = ask()
    if all("cols" in w and w["thumb"] for w in j["walls"]):
        break
w = {x["name"]: x for x in j["walls"]}
ok(all("cols" in x and x["thumb"] for x in j["walls"]), "a moment later all have a preview and colors")
ok(w["red one"]["hues"] == ["red"] and w["grey"]["hues"] == ["grey"], "found under their color, without color under grey")
ok((w["grey"]["w"], w["grey"]["h"]) == (3840, 2160) and w["film"]["w"] == 1280 and w["film"]["live"], "the size of a picture and of a video")
ok(all(len(x["cols"]) == 5 and all(c[0] == "#" and len(c) == 7 for c in x["cols"]) for x in j["walls"]), "five colors each")
time.sleep(0.5)
before = open(H + "/calls").read()
ask()
time.sleep(0.8)
ok(open(H + "/calls").read() == before, "nothing is read a second time")
open(W + "/grey.jpg", "w").write("another picture")
os.remove(W + "/red one.jpg")
ask()
time.sleep(2.5)
m = json.load(open(H + "/.cache/rice/walls-meta.json"))
ok(len(m) == 3, "a wallpaper that is gone is forgotten")
j, _s = ask()
ok(all("cols" in x for x in j["walls"]), "a changed one is read again")
shutil.rmtree(H)
print("1..%d" % n)
