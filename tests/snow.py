#!/usr/bin/env python3
"""rice-snow: where the windows are, from a Hyprland that is only a socket here, and from what niri says"""
import importlib.machinery
import importlib.util
import json
import os
import re
import socket
import subprocess
import sys
import tempfile
import threading

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
ld = importlib.machinery.SourceFileLoader("snow", root + "/bin/rice-snow")
sn = importlib.util.module_from_spec(importlib.util.spec_from_loader("snow", ld))
ld.exec_module(sn)


# ---------- Hyprland ----------
def win(a, x, y, w, h, ws=1, **k):
    return dict({"address": a, "mapped": True, "hidden": False, "at": [x, y], "size": [w, h], "workspace": {"id": ws}, "monitor": 1,
                 "floating": False, "pinned": False, "fullscreen": 0, "focusHistoryID": 3}, **k)


mons = [{"id": 0, "name": "HDMI-A-1", "x": 0, "y": 0, "focused": False, "activeWorkspace": {"id": 7}, "specialWorkspace": {"id": 0}},
        {"id": 1, "name": "eDP-1", "x": 1920, "y": 100, "focused": True, "activeWorkspace": {"id": 1}, "specialWorkspace": {"id": 0}}]
cl = [win("0xa", 1930, 160, 900, 800), win("0xb", 2200, 300, 500, 400, floating=True, focusHistoryID=0),
      win("0xc", 2300, 350, 500, 400, floating=True, focusHistoryID=1), win("0xd", 0, 0, 10, 10, ws=2), win("0xe", 5, 5, 10, 10, hidden=True),
      win("0xf", 10, 60, 100, 100, ws=7, monitor=0)]
v = sn.hypr_view(cl, mons, "eDP-1", 2)
by = {w[0]: w for w in v["wins"]}
assert v["ws"] == "1" and v["full"] is False and set(by) == {"0xa", "0xb", "0xc"}, v
assert by["0xa"][1:5] == [8, 58, 904, 804]                      # on that monitor, with its frame
assert by["0xb"][5] > by["0xc"][5] > by["0xa"][5]               # the one you used last lies on top, floating over tiled
assert sn.hypr_view(cl + [win("0x1", 1920, 100, 1920, 1080, fullscreen=2)], mons, "eDP-1", 2)["full"] is True
assert sn.hypr_view(cl + [win("0x1", 1920, 150, 1920, 1000, fullscreen=1)], mons, "eDP-1", 2)["full"] is False
assert sn.hypr_view(cl, mons, "gone", 2)["ws"] == "1"            # a monitor that is not there: the one in use
assert sn.hypr_view([], [], "eDP-1", 2) is None

# the whole program against a socket that answers like Hyprland
run = tempfile.mkdtemp(prefix="snow-")
os.makedirs(run + "/hypr/sig")
srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
srv.bind(run + "/hypr/sig/.socket.sock")
srv.listen(8)


def serve():
    while True:
        try:
            c, _ = srv.accept()
        except OSError:
            return
        q = c.recv(4096).decode()
        c.sendall(json.dumps({"j/clients": cl, "j/monitors": mons}.get(q, {"int": 3})).encode())
        c.close()


threading.Thread(target=serve, daemon=True).start()
env = dict(os.environ, XDG_RUNTIME_DIR=run, HYPRLAND_INSTANCE_SIGNATURE="sig")
env.pop("NIRI_SOCKET", None)
p = subprocess.Popen([sys.executable, root + "/bin/rice-snow", "eDP-1"], env=env, stdout=subprocess.PIPE, text=True)
one = json.loads(p.stdout.readline())
assert len(one["wins"]) == 3 and one["wins"][0][1:5] == [7, 57, 906, 806], one
cl[1]["at"] = [2400, 500]                                         # you drag one: it is told
two = json.loads(p.stdout.readline())
assert {w[0]: w for w in two["wins"]}["0xb"][1:3] == [477, 397], two
p.kill()
srv.close()

# ---------- niri ----------
lay = sn.niri_layout("layout {\n    gaps 10 // here\n    always-center-single-column\n    struts { left 4; right 4; top 2; bottom 2; }\n}\n// gaps 99\n")
assert lay == {"gaps": 10.0, "left": 4.0, "right": 4.0, "top": 2.0, "bottom": 2.0, "center": True}, lay
area = (0, 0, 1000, 700)
lay = dict(lay, left=0, right=0, top=0, bottom=0)
place = lambda t, f=1: {i: r for i, *r in sn.niri_place(t, f, area, lay)}
assert place({1: [1, 1, 500, 600]}) == {1: [250, 90, 500, 600]}                                # alone: in the middle, on the ground
assert place({1: [1, 1, 485, 600], 2: [2, 1, 485, 600]}) == {1: [10, 90, 485, 600], 2: [505, 90, 485, 600]}   # they fill the screen
assert place({1: [1, 1, 485, 600], 2: [2, 1, 485, 600], 3: [3, 1, 485, 600]}) == {}               # a strip you can scroll: nobody says where
assert place({1: [1, 1, 485, 600], 2: [2, 1, 980, 600]}, 2) == {2: [10, 90, 980, 600]}             # as wide as the screen
assert place({1: [1, 1, 980, 300], 2: [1, 2, 980, 290]}) == {1: [10, 90, 980, 300], 2: [10, 400, 980, 290]}   # one over the other
assert place({}) == {}

# ---------- the page of the colors: a picture for every scheme; the two switches are off until you turn them on ----------
src = open(root + "/bin/rice-colors").read()
keys = re.findall(r'^    \("(\w+)", *"', src[src.index("SCHEMES = ["):src.index("BY_KEY")], re.M)
assert len(keys) > 40, keys
for k in keys:
    assert os.path.getsize("%s/quickshell/rice-settings/colors/%s.jpg" % (root, k)) > 8000, k
home = tempfile.mkdtemp(prefix="snow-")
st = json.loads(subprocess.check_output([sys.executable, root + "/bin/rice-season", "state"], env=dict(os.environ, HOME=home)))
assert not st.get("pile_win") and not st.get("pile_wid"), st
# on battery it goes on; only gaming mode stops it, or the switch for that, which is off (V9.3.1 left the snow hanging in the air)
assert st.get("rest_batt") is False, st
fest = open(root + "/quickshell/rice-desktop/Fest.qml").read()
assert "readonly property bool calm: quiet || battery && c.rest_batt === true" in fest
print("snow: ok")

# every wallpaper in the repo is known as ours to rice-walls (V9.3.4 forgot three)
src = open(root + "/bin/rice-walls").read()
ours = set(re.search(r'OURS = set\("""(.*?)"""', src, re.S).group(1).split())
have = {os.path.splitext(f)[0] for f in os.listdir(root + "/wallpapers")}
assert have <= ours, have - ours
print("wallpapers: ok")
