#!/usr/bin/env python3
"""rice-usage: the days, the limits, forgetting; and that a broken file never breaks it."""
import datetime
import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
n = bad = 0


def ok(what, good):
    global n, bad
    n += 1
    bad += not good
    print(("ok %d - " if good else "not ok %d - ") % n + what)


with tempfile.TemporaryDirectory() as t:
    def run(*a):
        return subprocess.run([sys.executable, ROOT + "/bin/rice-usage", *a], capture_output=True, text=True, env={"HOME": t, "PATH": os.environ["PATH"], **({"TZ": os.environ["TZ"]} if "TZ" in os.environ else {})})

    def st(*a):
        return json.loads(run("state", *a).stdout)

    d = t + "/.local/share/rice/usage"
    s = st()
    ok("off until you turn it on, and nothing is made before", s["on"] is False and not os.path.exists(d))
    ok("seven days, today last", len(s["days"]) == 7 and s["days"][-1]["day"] == datetime.date.today().isoformat())
    os.makedirs(d)
    open(d + "/2020-01-01.json", "w").write("{}")
    open(d + "/notes.json", "w").write("{}")
    run("on")
    ok("on; days from years ago go, other files stay", st()["on"] and os.listdir(d) == ["notes.json"])
    y = (datetime.date.today() - datetime.timedelta(days=1)).isoformat()
    json.dump({"apps": {"a": 10, "b": 70, "c": -5, "d": "x"}, "hours": [80] + [0] * 23}, open("%s/%s.json" % (d, y), "w"))
    w = st()["days"][-2]
    ok("a day: the most used first, what is wrong left out", w["apps"] == [["b", 70], ["a", 10]] and w["total"] == 80 and w["hours"][0] == 80)
    for x in ("", "[]", "{\"apps\": 3}", "{\"hours\": [1]}"):
        open("%s/%s.json" % (d, y), "w").write(x)
        ok("a broken day is an empty one (%s)" % (x or "nothing"), st()["days"][-2]["total"] == 0)
    run("limit", "org.x.App", "90")
    run("limit", "b", "5")
    run("limit", "b", "0")
    ok("limits: set and taken away", st()["limits"] == {"org.x.App": 90})
    ok("a limit that is no number is refused", run("limit", "b", "much").returncode == 2)
    run("clear")
    ok("forgotten: the days, not your limits or other files", os.listdir(d) == ["notes.json"] and st()["limits"] == {"org.x.App": 90} and st()["on"])
    run("off")
    ok("off", st()["on"] is False)
    open(t + "/.config/rice/usage.json", "w").write("nope")
    ok("a broken settings file is a fresh start", st()["on"] is False and st()["limits"] == {})
sys.exit(bad > 0)
