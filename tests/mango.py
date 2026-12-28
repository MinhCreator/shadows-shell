#!/usr/bin/env python3
"""MangoWM: its config is whole (every key once, every script there), your own keys win, and an older mango gets one it takes.

A stand-in for mango knows only what 0.18 knew: the keys must survive it (they are written another way there)."""
import importlib.machinery
import importlib.util
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
home = tempfile.mkdtemp()
os.environ["HOME"] = home
os.environ.pop("MANGO_INSTANCE_SIGNATURE", None)
os.environ.pop("XDG_CONFIG_HOME", None)
os.makedirs(home + "/.local/bin")
for b in os.listdir(root + "/bin"):
    if os.path.isfile(root + "/bin/" + b):
        os.symlink(root + "/bin/" + b, home + "/.local/bin/" + b)
fake = home + "/fake"
os.makedirs(fake)
os.environ["PATH"] = fake + ":" + os.environ["PATH"]


def mango(version, unknown):
    """a mango of that version: -v says it, -p complains about the option names it does not know, like the real one"""
    p = fake + "/mango"
    with open(p, "w") as fh:
        fh.write('''#!/usr/bin/env python3
import re, sys
if "-v" in sys.argv: print("mango %s(test)"); sys.exit(0)
f = sys.argv[sys.argv.index("-c") + 1]; bad = 0
for i, l in enumerate(open(f), 1):
    k = l.split("=")[0].strip()
    if l[:1] != "#" and "=" in l and re.fullmatch(r"%s", k):
        bad = 1; print("[ERROR]: Unknown keyword: %%s\\n[Index] %%s:%%d" %% (k, f, i))
sys.exit(bad)
''' % (version, unknown))
    os.chmod(p, os.stat(p).st_mode | stat.S_IEXEC)


def load():
    loader = importlib.machinery.SourceFileLoader("rice_mango", root + "/bin/rice-mango")
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader("rice_mango", loader))
    loader.exec_module(m)
    return m


def keys(text):
    return [",".join(v.split(",")[:2]).lower() for v in re.findall(r"(?m)^bind[a-z]*=(.*)$", text)]


try:
    mango("0.19.22", "nothing_at_all")
    rm = load()
    text, ok, msg = rm.fitting(rm.build())
    assert ok, msg
    k = keys(text)
    assert len(k) > 60 and len(k) == len(set(k)), [x for x in k if k.count(x) > 1]
    for want in ("super,return", "super,u", "super,tab", "alt,tab", "super,l", "super,0", "none,print"):
        assert want in k, want
    # the shell's programs that it calls are there
    for s in set(re.findall(r"/\.local/bin/([\w-]+)", text)):
        assert os.path.exists(root + "/bin/" + s), s
    # ten workspaces, each with a layout; the shell starts
    assert len(set(re.findall(r"(?m)^tag_rule=id:(\d+)", text))) == 10, re.findall(r"(?m)^tag_rule=.*$", text)
    assert "rice-desktop start" in text and "rice-mango apply" in text

    # a key of yours in user.conf is given up by the shell
    os.makedirs(home + "/.config/mango", exist_ok=True)
    open(home + "/.config/mango/user.conf", "w").write("bind=SUPER,u,spawn,firefox\nbind = Super+Shift , S , spawn, x\n")
    k2 = keys(rm.build(user=False))
    assert "super,u" not in k2 and "super+shift,s" not in k2 and "super,l" in k2

    # 0.18 (Arch in December 2026): keys that work once for each press were not there yet
    mango("0.18.2", r"bind[a-z]*n[a-z]*|animation_(duration|curve)_overview")
    rm = load()
    text, ok, msg = rm.fitting(rm.build())
    assert ok, msg
    assert set(keys(text)) == set(k2), set(k2) ^ set(keys(text))
    assert not re.search(r"(?m)^bind[a-z]*n[a-z]*=", text)
    assert "# (not in this mango) animation_duration_overview" in text

    # it is written once, and a config of yours is kept
    open(home + "/.config/mango/config.conf", "w").write("# mine\nbind=SUPER,q,quit\n")
    subprocess.run([home + "/.local/bin/rice-mango", "apply"], check=True)
    assert open(home + "/.config/mango/config.conf.before-darkshadow").read().startswith("# mine")
    t = os.stat(home + "/.config/mango/config.conf").st_mtime_ns
    subprocess.run([home + "/.local/bin/rice-mango", "apply"], check=True)
    assert os.stat(home + "/.config/mango/config.conf").st_mtime_ns == t, "written again without a change (mango would load it over and over)"

    # the list of keys in Settings and on the sheet is the one mango gets
    sheet = json.loads(subprocess.run([home + "/.local/bin/rice-mango", "binds"], capture_output=True, text=True, check=True).stdout)
    assert len(sheet) == len(keys(rm.build(user=False))), (len(sheet), len(k2))
finally:
    shutil.rmtree(home, ignore_errors=True)
print("mango: ok")
