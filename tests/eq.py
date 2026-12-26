#!/usr/bin/env python3
"""rice-equalizer: the curves, what is turned down first, and that every output keeps its own (with a PipeWire made of paper)."""
import json
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = open(ROOT + "/bin/rice-equalizer").read()
g = {"__name__": "rice-equalizer"}
exec(compile(SRC, "bin/rice-equalizer", "exec"), g)
n = bad = 0


def ok(what, good):
    global n, bad
    n += 1
    bad += not good
    print(("ok %d - " if good else "not ok %d - ") % n + what)


ok("a flat curve turns nothing down", g["pre"]([0] * 10) == 0)
ok("a curve that only takes away turns nothing down", abs(g["pre"]([-6] * 10)) < 0.01)
ok("everything up: at least that much down", g["pre"]([12] * 10) <= -12)
ok("one band up: about that much down", -6.6 < g["pre"]([0, 0, 0, 0, 0, 6, 0, 0, 0, 0]) <= -5.9)
ok("no more than 12 dB", g["clean"]([99] + [0] * 8 + [-99]) == [12.0] + [0.0] * 8 + [-12.0])
ok("nine numbers, words and NaN are not a curve", all(g["clean"](x) is None for x in ([1] * 9, ["a"] * 10, ["nan"] * 10, [])))
q = open(ROOT + "/quickshell/rice-desktop/Eq.qml").read()
qml = {k: json.loads("[" + v + "]") for k, v in re.findall(r"(\w+): \[(-?[\d.]+(?:, -?[\d.]+){9})\]", q)}
ok("the card draws the curves PipeWire gets", qml == {k: v for k, v in g["PRESETS"].items()})

with tempfile.TemporaryDirectory() as t:
    os.makedirs(t + "/b")
    fake = {"pw-dump": "cat \"$HOME/dump\"", "pw-cli": 'echo "$@" >>"$HOME/cli"', "wireplumber": 'echo "Compiled with libwireplumber $(cat "$HOME/wp")"',
            "pipewire": 'python3 - "$HOME" <<P\nimport json,sys\nf=sys.argv[1]+"/dump"\nd=json.load(open(f))\nd.append({"id":77,"type":"PipeWire:Interface:Node","info":{"props":{"node.name":"rice_eq"}}})\njson.dump(d,open(f,"w"))\nP\ntrap "kill %1" TERM\nsleep 60 &\nwait'}
    for k, v in fake.items():
        with open(t + "/b/" + k, "w") as f:
            f.write("#!/bin/bash\n" + v + "\n")
        os.chmod(t + "/b/" + k, 0o755)

    def out(name):
        try:
            d = [x for x in json.load(open(t + "/dump")) if x["type"].endswith("Node")]
        except (OSError, ValueError):
            d = []
        json.dump(d + [{"id": 1, "type": "PipeWire:Interface:Metadata", "metadata": [{"key": "default.audio.sink", "value": {"name": name}}]}], open(t + "/dump", "w"))

    def run(*a):
        return subprocess.run([sys.executable, ROOT + "/bin/rice-equalizer", *a], capture_output=True, text=True, env={"HOME": t, "PATH": t + "/b:" + os.environ["PATH"]})

    def st():
        return json.loads(run("state").stdout)

    open(t + "/wp", "w").write("0.4.17")
    out("speakers")
    s = st()
    ok("an old WirePlumber: it says so", s["ok"] is False and "0.5" in s["why"])
    ok("... and does not start", run("on").returncode == 1 and st()["on"] is False)
    open(t + "/wp", "w").write("0.5.10")
    ok("0.5.10 is new enough", st()["ok"] is True)
    run("preset", "bass")
    ok("a curve before it is on: saved, not started", st()["preset"] == "bass" and not os.path.exists(t + "/cli"))
    ok("on", run("on").returncode == 0 and st()["on"] and st()["runs"])
    run("gains", *"1 2 3 4 5 6 7 8 9 10".split())
    ok("your own curve goes to PipeWire", '"b10:Gain" 10.0' in open(t + "/cli").read().splitlines()[-1])
    out("headphones")
    run("output", "headphones")
    ok("new headphones start flat", st()["preset"] == "flat" and '"b10:Gain" 0.0' in open(t + "/cli").read().splitlines()[-1])
    run("preset", "clear")
    out("speakers")
    run("output", "speakers")
    ok("back on the speakers: their curve", st()["gains"] == [float(x) for x in range(1, 11)])
    ok("the headphones kept theirs", json.load(open(t + "/.config/rice/eq.json"))["devices"]["headphones"]["preset"] == "clear")
    run("preset", "night")
    run("preset", "own")
    ok("your curve waits while you try a ready one", st()["gains"][9] == 10.0)
    before = open(t + "/.config/rice/eq.json").read()
    ok("nonsense is refused", run("gains", "1", "2").returncode == 2 and run("preset", "x").returncode == 2 and run("band", "11", "3").returncode == 2)
    run("live", *["0"] * 10)
    run("output", "rice_eq")
    ok("listening saves nothing, and it never becomes its own output", open(t + "/.config/rice/eq.json").read() == before)
    pid = int(open(t + "/.cache/rice/eq.pid").read())
    run("off")
    ok("off, and its process is gone", st()["on"] is False and not (os.path.exists("/proc/%d" % pid) and open("/proc/%d/cmdline" % pid).read()))
    other = subprocess.Popen(["sleep", "60"])
    open(t + "/.cache/rice/eq.pid", "w").write(str(other.pid))
    run("off")
    ok("a number that belongs to another program now is left alone", other.poll() is None)
    other.kill()
    open(t + "/.config/rice/eq.json", "w").write("{broken")
    ok("a broken file is a fresh start", st()["on"] is False)
sys.exit(bad > 0)
