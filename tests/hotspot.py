#!/usr/bin/env python3
"""rice-hotspot: the code (against known good ones), and the hotspot through a NetworkManager made of a file"""
import hashlib
import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
n = 0


def ok(good, what):
    global n
    n += 1
    print("%s %d - %s" % ("ok" if good else "not ok", n, what))
    if not good:
        sys.exit(1)


NM = r'''#!/usr/bin/env python3
import json, os, sys
F = os.environ["HOME"] + "/nm.json"
d = json.load(open(F)); a = sys.argv[1:]
def save(): json.dump(d, open(F, "w"))
K = {"802-11-wireless.ssid": "ssid", "802-11-wireless-security.psk": "psk", "802-11-wireless-security.key-mgmt": "km"}
if a[:2] == ["-t", "-f"]: print("lo:loopback:unmanaged:\nwlan0:wifi:%s:%s" % ("connected" if d["on"] else "disconnected", d["on"].replace(":", "\\:")))
elif "WIFI-PROPERTIES.AP" in a: print(d["ap"])
elif "show" in a:
    c = d["cons"].get(a[-1])
    if not c: sys.exit(10)
    for k in a[a.index("-g") + 1].split(","): print(c.get(K[k], ""))
elif "add" in a or "modify" in a:
    n = a[a.index("con-name") + 1] if "add" in a else a[a.index("id") + 1]
    c = d["cons"].setdefault(n, {}); c["ssid"] = a[a.index("ssid" if "add" in a else "802-11-wireless.ssid") + 1]
    c["psk"] = a[a.index("802-11-wireless-security.psk") + 1]; c["km"] = "wpa-psk"; c["mode"] = a[a.index("802-11-wireless.mode") + 1]; save()
elif "up" in a: d["was"] = d["on"]; d["on"] = a[-1]; save()
elif "down" in a: d["on"] = d["was"]; save()
'''

SEEN = [
    ["https://example.com", 25, "6edede9d79"],
    ["WIFI:T:WPA;S:Dom_5G;P:haslo-do-wifi-123;;", 29, "795eaf1444"],
    ["WIFI:T:WPA;S:NNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN;P:ppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppp;;", 45, "0412b04283"],
]

with tempfile.TemporaryDirectory() as h:
    os.makedirs(h + "/bin")
    open(h + "/bin/nmcli", "w").write(NM)
    os.chmod(h + "/bin/nmcli", 0o755)
    env = dict(os.environ, HOME=h, PATH=h + "/bin:" + os.environ["PATH"])

    def run(*a):
        return subprocess.run([sys.executable, ROOT + "/bin/rice-hotspot", *a], env=env, capture_output=True, text=True)

    def qr(t):
        return json.loads(run("qr", t).stdout)

    def nm(**k):
        json.dump(dict({"on": "Home: 5G", "was": "", "ap": "yes", "cons": {"Home: 5G": {"ssid": 'My;Wi"Fi', "psk": "pass:word1", "km": "wpa-psk"}}}, **k), open(h + "/nm.json", "w"))

    # these were read back by a real decoder (OpenCV) when the test was written, and a phone reads the same bits
    for t, size, want in SEEN:
        q = qr(t)
        ok(len(q) == size and hashlib.sha1("".join(q).encode()).hexdigest()[:10] == want, "the code of %d signs, %d wide" % (len(t), size))
    ok(qr("x" * 214) is None and qr("x" * 213) is not None, "too much for one is said, not cut")

    nm()
    s = json.loads(run("state").stdout)
    ok(s["ok"] and not s["on"] and s["share"]["ssid"] == 'My;Wi"Fi' and s["share"]["password"] == "pass:word1", "the network you are on, for a guest")
    ok(s["share"]["qr"] == qr(r'WIFI:T:WPA;S:My\;Wi\"Fi;P:pass\:word1;;'), "its code, with the signs in the name written as they must be")
    ok(run("on", "Shadow", "kr\u00f3tkie").returncode == 1 and run("on", "Shadow", "short").returncode == 1 and run("on", "x" * 33, "longenough").returncode == 1, "a bad name or password is refused")
    ok(run("on", "Shadow").returncode == 0, "it starts")
    s = json.loads(run("state").stdout)
    pw = s["password"]
    ok(s["on"] and s["ssid"] == "Shadow" and len(pw) == 10 and s["qr"] and s["share"] is None, "with a password made up for you")
    run("off")
    run("on", "Shadow 2")
    s = json.loads(run("state").stdout)
    ok(s["ssid"] == "Shadow 2" and s["password"] == pw, "a new name, the password stays")
    run("off")
    ok(not json.loads(run("state").stdout)["on"], "and off")
    nm(cons={"Home: 5G": {"ssid": "Uni", "psk": "", "km": "wpa-eap"}})
    ok(json.loads(run("state").stdout)["share"] is None, "a network with a login of yours is not shared")
    nm(ap="no")
    s = json.loads(run("state").stdout)
    ok(not s["ok"] and "cannot" in s["why"], "a card that cannot do it says so")
print("1..%d" % n)
