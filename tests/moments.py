#!/usr/bin/env python3
"""The black hole must never hold up a shutdown (rice-moments bye): off, locked, no shell, a shell that hangs. And the switches."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
H = tempfile.mkdtemp()
BIN, CACHE = H + "/.local/bin", H + "/.cache/rice"
os.makedirs(BIN)
os.makedirs(CACHE)
for f in ("rice-moments", "rice-sys", "logout"):
    shutil.copy(ROOT + "/bin/" + f, BIN)


def fake(name, text, d=BIN):
    open(d + "/" + name, "w").write("#!/bin/sh\n" + text + "\n")
    os.chmod(d + "/" + name, 0o755)


os.makedirs(H + "/fake")
for n in ("systemctl", "loginctl", "sudo", "reboot", "poweroff"):
    fake(n, 'echo "' + n + ' $*" >> "$HOME/done"', H + "/fake")
fake("pgrep", "exit 1", H + "/fake")
fake("id", "echo 1000", H + "/fake")
fake("rice-wm", 'echo "rice-wm $*" >> "$HOME/done"')
env = dict(os.environ, HOME=H, PATH=H + "/fake:" + os.environ["PATH"])
n = bad = 0


def ok(c, what):
    global n, bad
    n += 1
    bad += not c
    print(("ok " if c else "not ok ") + str(n) + " - " + what)


def run(*a):
    open(H + "/done", "w").close()
    t = time.time()
    p = subprocess.run([BIN + "/" + a[0], *a[1:]], env=env, capture_output=True, text=True, timeout=30)
    return time.time() - t, open(H + "/done").read(), p


def shell(finish):
    """a shell that answers (and is done after a second, or never)"""
    def go():
        end = time.time() + 8
        while time.time() < end:
            try:
                w = open(CACHE + "/bye").read().split()
                if len(w) == 3:
                    open(CACHE + "/bye-ack", "w").write(w[2] + "\n")
                    if finish:
                        time.sleep(1)
                        open(CACHE + "/bye-ack", "w").write(w[2] + " done\n")
                    return
            except OSError:
                pass
            time.sleep(0.02)
    for f in ("bye", "bye-ack"):
        if os.path.exists(CACHE + "/" + f):
            os.remove(CACHE + "/" + f)
    t = threading.Thread(target=go, daemon=True)
    t.start()
    return t


try:
    ok(json.loads(run("rice-moments", "state")[2].stdout) == {"newyear": True, "bye": True}, "both are on from the start")
    fake("rice-running", "exit 1")
    t, d, _ = run("rice-sys", "poweroff")
    ok("poweroff" in d and t < 1, "no shell: it shuts down right away (%.1f s)" % t)
    fake("rice-running", "exit 0")
    t, d, _ = run("rice-sys", "poweroff")
    ok("poweroff" in d and t < 2.5, "a shell that says nothing: %.1f s" % t)
    th = shell(True)
    t, d, _ = run("rice-sys", "reboot")
    ok("reboot" in d and 0.9 < t < 2.5, "the black hole first, then the restart (%.1f s)" % t)
    th = shell(False)
    t, d, _ = run("rice-sys", "poweroff")
    ok("poweroff" in d and t < 6.5, "a shell that hangs half way: it goes on (%.1f s)" % t)
    open(CACHE + "/lock-active", "w").close()
    t, d, _ = run("rice-sys", "poweroff")
    ok("poweroff" in d and t < 1, "from the lock screen: right away (%.1f s)" % t)
    os.remove(CACHE + "/lock-active")
    t, d, _ = run("rice-sys", "suspend")
    ok("suspend" in d and t < 1, "sleep is not a goodbye")
    run("rice-moments", "set", "bye", "off")
    ok(json.loads(run("rice-moments", "state")[2].stdout) == {"newyear": True, "bye": False}, "turned off, the other one stays on")
    t, d, _ = run("logout")
    ok(d.strip() == "rice-wm exit" and t < 1, "off: log out right away (%.1f s)" % t)
    ok(run("rice-moments", "set", "bye", "maybe")[2].returncode != 0, "only on or off")
finally:
    shutil.rmtree(H, ignore_errors=True)
print("1..%d" % n)
sys.exit(1 if bad else 0)
