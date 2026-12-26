#!/usr/bin/env python3
"""the extras: wallpapers from the internet, VPN, the screen in your language, soft white, a face."""
import http.server
import importlib.machinery
import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile
import threading

sys.dont_write_bytecode = True
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
n = bad = 0


def ok(what, good):
    global n, bad
    n += 1
    bad += not good
    print(("ok %d - " if good else "not ok %d - ") % n + what)


def mod(name):
    ld = importlib.machinery.SourceFileLoader(name.replace("-", "_"), ROOT + "/bin/" + name)
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader(ld.name, ld))
    ld.exec_module(m)
    return m


JPG = b"\xff\xd8\xff" + b"0" * 5000
seen = []


class Site(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_GET(self):
        seen.append((self.path, self.headers.get("Authorization")))
        b, code, body = "http://127.0.0.1:%d" % self.server.server_port, 200, JPG
        if self.path.startswith("/wallhaven"):
            one = lambda i, **k: dict({"id": i, "path": b + "/i/" + i, "thumbs": {"large": b + "/i/s", "small": ""}, "dimension_x": 3840, "dimension_y": 2160, "resolution": "3840x2160",
                                       "purity": "sfw"}, **k)
            body = json.dumps({"data": [one("good"), one("html"), one("../../evil"), one("nope", purity="sketchy"), one("away", path="http://localhost.example/x"), one("jump")],
                               "meta": {"last_page": 2}}).encode()
        elif self.path == "/i/html":
            body = b"<html>not a picture"
        elif self.path == "/i/jump":
            self.send_response(302)
            self.send_header("Location", "http://localhost:%d/i/good" % self.server.server_port)
            self.end_headers()
            return
        self.send_response(code)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Site)
threading.Thread(target=srv.serve_forever, daemon=True).start()
with tempfile.TemporaryDirectory() as t:
    env = {"HOME": t, "PATH": t + "/b:" + os.environ["PATH"], "RICE_WALLNET_TEST": "http://127.0.0.1:%d" % srv.server_port, "FAKENM": t + "/nm.json", "NMWAIT": "0", "PYTHONDONTWRITEBYTECODE": "1"}
    os.makedirs(t + "/b")

    def run(prog, *a, inp=None):
        return subprocess.run([sys.executable, ROOT + "/bin/" + prog, *a], capture_output=True, text=True, env=env, input=inp)

    def wall(*a, **k):
        return [json.loads(x) for x in run("rice-wallnet", *a, **k).stdout.splitlines()]
    r = wall("search", "wallhaven", "1", "a b&purity=111")
    ok("wallpapers: only fine ones from the same site are listed", [x["key"] for x in r[0]["items"]] == ["wallhaven-good", "wallhaven-html", "wallhaven-evil", "wallhaven-jump"] and r[0]["more"])
    ok("... what you type cannot change the question", "purity=100" in seen[0][0] and "%26purity%3D111" in seen[0][0])
    ok("one is fetched into your folder", wall("get", "wallhaven-good")[-1] == {"path": t + "/Pictures/Wallpapers/wallhaven-good.jpg"})
    ok("what is no picture is not kept", wall("get", "wallhaven-html")[-1] == {"why": "offline"} and os.listdir(t + "/Pictures/Wallpapers") == ["wallhaven-good.jpg"])
    ok("a jump to another site is not followed", wall("get", "wallhaven-jump")[-1] == {"why": "offline"})
    ok("only what was found can be fetched", wall("get", "wallhaven-other")[-1] == {"why": "gone"})
    ok("Pexels without a key asks for one and sends nothing", wall("search", "pexels", "1")[0]["why"] == "key" and not any("pexels" in p for p, _ in seen))
    run("rice-wallnet", "key", "pexels", inp="k" * 30 + "\n")
    ok("a key is kept for you alone", os.stat(t + "/.config/rice/wallnet.json").st_mode & 0o777 == 0o600 and run("rice-wallnet", "key", "pexels", "x y").returncode == 2)

    open(t + "/b/nmcli", "w").write(open(ROOT + "/tests/fake-nmcli").read())
    os.chmod(t + "/b/nmcli", 0o755)

    def vpn():
        return json.loads(run("rice-vpn", "list").stdout)["vpns"]
    ok("VPN: Wi-Fi is not one", vpn() == [] and run("rice-vpn", "up").returncode == 1)
    open(t + "/My long: VPN name (1).conf", "w").write("[Interface]\nPrivateKey = x\n")
    ok("a WireGuard file with a long name is taken", run("rice-vpn", "import", t + "/My long: VPN name (1).conf").returncode == 0 and vpn()[0]["name"] == "MylongVPNname1")
    c = json.load(open(t + "/nm.json"))[0]
    ok("... it does not start by itself, and nothing of the key is left behind", c["ACTIVE"] == "no" and c["auto"] == "no" and not [x for x in os.listdir(t + "/.cache/rice") if "vpn" in x])
    open(t + "/x.conf", "w").write("hello")
    ok("another file is refused", run("rice-vpn", "import", t + "/x.conf").returncode == 1)
    open(t + "/two.conf", "w").write("[Interface]\n")
    run("rice-vpn", "import", t + "/two.conf")
    a, b = [v["id"] for v in vpn()]
    run("rice-vpn", "up", a)
    run("rice-vpn", "up", b)
    ok("one at a time", [v["on"] for v in vpn()] == [False, True])
    run("rice-vpn", "toggle")
    off = [v["on"] for v in vpn()]
    run("rice-vpn", "toggle")
    ok("off, and on again: the one you used last", off == [False, False] and [v["on"] for v in vpn()] == [False, True])
    d = json.load(open(t + "/nm.json"))
    d.append({"UUID": "0000000a-0000-0000-0000-000000000000", "TYPE": "vpn", "ACTIVE": "no", "NAME": "Zepsuty"})
    json.dump(d, open(t + "/nm.json", "w"))
    r = run("rice-vpn", "up", d[-1]["UUID"])
    ok("one that does not connect: it says so, and the one before is back", r.returncode == 1 and "No answer" in r.stderr and [v["name"] for v in vpn() if v["on"]] == ["two"])
    d.pop()
    json.dump(d, open(t + "/nm.json", "w"))
    ok("only an id from the list", run("rice-vpn", "up", "--help").returncode == 1 and run("rice-vpn", "remove").returncode == 1 and len(vpn()) == 2)

lens = mod("rice-lens")
W = "level page_num block_num par_num line_num word_num left top width height conf text".split()
rows, k = [], 0
for y, h, words in ((100, 20, "Network and internet"), (130, 20, "Connected devices"), (200, 20, "The quick brown fox jumps over the lazy dog"), (226, 20, "while the storm gathers above the quiet"),
                    (252, 20, "valley. "), (300, 20, "12:45 100% 3.14")):
    k, x = k + 1, 50
    for i, w in enumerate(words.split()):
        rows.append([5, 1, k, 1, 1, i + 1, x, y, 10 * len(w), h, 95, w])
        x += 10 * len(w) + 8
rows.append([5, 1, 90, 1, 1, 1, 900, 100, 14, 20, 60, "Qx"])
bs = lens.blocks("\t".join(W) + "\n" + "\n".join("\t".join(map(str, r)) for r in rows))
ok("the lines of a menu stay apart, a sentence is put together, numbers and icons are left out",
   [b["t"] for b in bs] == ["Network and internet", "Connected devices", "The quick brown fox jumps over the lazy dog while the storm gathers above the quiet valley."] and bs[2]["n"] == 3)

hs = {"__name__": "hs"}
src = open(ROOT + "/bin/hypr-set").read()
exec(compile(src[:src.rindex("\nmain(")], "hypr-set", "exec"), hs)
for lv in (10, 50, 100):
    s = hs["soft_shader"](lv)
    top, knee = (float(re.search(r"%s = ([\d.]+)" % v, s).group(1)) for v in ("TOP", "KNEE"))
    f = [(x / 100 if x / 100 <= knee else knee + (x / 100 - knee) * (top - knee) / (1 - knee)) for x in range(101)]
    ok("soft white %d: dark stays, white is %.2f, brighter stays brighter" % (lv, top), f[:20] == [x / 100 for x in range(20)] and abs(f[100] - top) < 1e-3 and all(b > a for a, b in zip(f, f[1:])))
sys.exit(bad > 0)
