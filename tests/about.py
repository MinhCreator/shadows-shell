#!/usr/bin/env python3
"""rice-about: this computer without lspci. rice-settings watch: a window that stands still is closed and opened again"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
n = 0


def ok(good, what):
    global n
    n += 1
    print("%s %d - %s" % ("ok" if good else "not ok", n, what))
    if not good:
        sys.exit(1)


def put(p, t, x=False):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w") as f:
        f.write(t)
    if x:
        os.chmod(p, 0o755)


H = tempfile.mkdtemp()
R, B = H + "/root", H + "/.local/bin"
for i, (cls, v, d) in {"0000:00:02.0": ("0x030000", "0x8086", "0x3ea0"), "0000:01:00.0": ("0x030200", "0x10de", "0x1d13"),
                       "0000:02:00.0": ("0x010802", "0x144d", "0xa808"), "0000:03:00.0": ("0x038000", "0x1002", "0xffff")}.items():
    for k, t in (("class", cls), ("vendor", v), ("device", d)):
        put("%s/sys/bus/pci/devices/%s/%s" % (R, i, k), t + "\n")
put(R + "/usr/share/hwdata/pci.ids", "# x\n10de  NVIDIA Corporation\n\t1d13  GP108M [GeForce MX250]\n\t\t103c 1  sub\n8086  Intel Corporation\n\t3ea0  WhiskeyLake-U GT2 [UHD Graphics 620]\n")
put(R + "/etc/os-release", 'NAME="Arch"\nPRETTY_NAME="Arch Linux"\n')
put(R + "/etc/hostname", "box\n")
put(R + "/proc/cpuinfo", "processor : 0\nmodel name\t: Intel(R) Core(TM) i5\n")
put(R + "/proc/meminfo", "MemTotal:       16000000 kB\n")
put(R + "/proc/uptime", "93784.2 1\n")
put(R + "/proc/sys/kernel/random/boot_id", "one\n")
put(B + "/qs", '#!/bin/sh\necho x >>"%s/asked"\necho "Quickshell 0.3.2, by test"\n' % H, True)
put(B + "/lspci", '#!/bin/sh\necho x >>"%s/lspci"\n' % H, True)
put(B + "/rice-wm", "#!/bin/sh\necho Hyprland 0.56.2\n", True)
put(B + "/rice-update", "#!/bin/sh\necho 9.2.0\n", True)
env = dict(os.environ, HOME=H, PATH=B + ":" + os.environ["PATH"], RICE_ABOUT_ROOT=R)


def ask(*a):
    return subprocess.run([sys.executable, ROOT + "/bin/rice-about", *a], env=env, stdout=subprocess.PIPE, text=True, timeout=20).stdout


j = json.loads(ask())
ok(j["gpu"] == "NVIDIA Corporation GP108M [GeForce MX250]" and j["os"] == "Arch Linux" and j["cpu"] == "Intel(R) Core(TM) i5" and j["mem"] == "15.3 GB", "the card for games, the system, the processor, the memory")
ok((j["wm"], j["hypr"], j["qs"], j["version"], j["host"]) == ("Hyprland", "0.56.2", "0.3.2, by test", "9.2.0", "box"), "the versions")
ok(j["up"] == "1 day, 2 hours, 3 minutes", "how long it is on")
ok(ask("gpu").splitlines() == ["NVIDIA Corporation GP108M [GeForce MX250]", "Intel Corporation WhiskeyLake-U GT2 [UHD Graphics 620]", "AMD ffff"], "every graphics card, one without a name by its number")
json.loads(ask())
ok(open(H + "/asked").read().count("x") == 1, "Quickshell is asked once")
ok(not os.path.exists(H + "/lspci"), "lspci is not started")
put(R + "/proc/sys/kernel/random/boot_id", "two\n")
ask()
ok(open(H + "/asked").read().count("x") == 2, "and again after a restart of the computer")
put(H + "/.cache/rice/about.json", "{nope")
ok(json.loads(ask())["os"] == "Arch Linux", "a broken file is read anew")

# ---------- the one that looks after the window ----------
tool = H + "/rice-settings"
s = open(ROOT + "/bin/rice-settings").read()
shutil.copy(ROOT + "/bin/rice-settings", tool)
# shorter times, and a new window is only noted
s = s.replace("-t 8 l", "-t 1 l").replace("-t 3 l", "-t 0.5 l").replace('setsid -f "$0" 0', 'echo "$0 0" >>"%s/again" #' % H)
put(tool, s, True)
put(H + "/quickshell/rice-settings/x.py", "import time\ntime.sleep(60)\n")
C = H + "/.cache/rice"


def window():
    return subprocess.Popen([sys.executable, H + "/quickshell/rice-settings/x.py"])


def watch(p):
    return subprocess.Popen(["bash", tool, "watch", str(p.pid)], env=env, stdin=subprocess.PIPE, text=True)


w = window()
g = watch(w)
for _ in range(6):
    g.stdin.write("17\n")
    g.stdin.flush()
    time.sleep(0.5)
ok(w.poll() is None and g.poll() is None, "a window that answers is left alone")
g.stdin.close()
ok(g.wait(5) == 0 and w.poll() is None, "closed: it goes, the program stays")
g = watch(w)
g.stdin.write("17\n")
g.stdin.flush()
g.wait(30)
ok(w.wait(5) == -9, "one that stands still is closed")
t = open(C + "/settings-hang.log").read()
ok("stood still on page 17" in t and "python" in t, "where it stood is written down")
ok(open(H + "/again").read().count("rice-settings 0") == 1, "a new one opens on Home")
w = window()
g = watch(w)
g.wait(30)
ok(w.wait(5) == -9 and open(H + "/again").read().count("\n") == 1, "twice within two minutes: it stays closed")
o = subprocess.Popen(["sleep", "30"])
g = watch(o)
g.wait(10)
ok(o.poll() is None, "another program with that number is never closed")
o.kill()
shutil.rmtree(H)
print("1..%d" % n)
