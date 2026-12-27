#!/usr/bin/env python3
"""rice-tone: dark, light and by the clock; the apps follow (gsettings, GTK files, matugen), and yours stays yours"""
import json
import os
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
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


def wait(f, t=8):
    end = time.time() + t
    while time.time() < end:
        try:
            if f():
                return True
        except Exception:
            pass
        time.sleep(0.05)
    return False


with tempfile.TemporaryDirectory() as h:
    run = h + "/run"
    os.makedirs(run)
    put(h + "/fake/gsettings", '#!/bin/sh\n[ "$1" = get ] && { echo "\'adw-gtk3-dark\'"; exit; }\necho "$@" >> "$HOME/gs"\n', True)
    put(h + "/.config/quickshell/hyprquickpaper/commands.sh", 'echo "$RICE_COLORS_ONLY $1 $(cat "$HOME/.config/rice/tone.json")" >> "$HOME/applied"\n')
    put(h + "/w.png", "x")
    put(h + "/.cache/hyprquickpaper-current", h + "/w.png\n")
    ini = "[Settings]\ngtk-application-prefer-dark-theme=1\ngtk-theme-name=adw-gtk3-dark\ngtk-font-name=Mine 12\n"
    put(h + "/.config/gtk-3.0/settings.ini", ini)
    put(h + "/.config/gtk-4.0/settings.ini", ini.replace("adw-gtk3-dark", "MyOwnTheme"))
    env = dict(os.environ, HOME=h, XDG_RUNTIME_DIR=run, PATH=h + "/fake:" + os.environ["PATH"])
    env.pop("XDG_CONFIG_HOME", None)

    def tone(*a, **k):
        return subprocess.run([sys.executable, ROOT + "/bin/rice-tone", *a], env=dict(env, **k), capture_output=True, text=True)

    def state():
        return json.loads(tone("state").stdout)

    def read(p):
        return open(h + "/" + p).read()

    ok(state() == {"mode": "dark", "light": False, "from": "07:00", "to": "19:00"}, "dark, as it always was, until you change it")
    tone("dark")
    time.sleep(0.4)
    ok(not os.path.exists(h + "/applied"), "nothing is made again when nothing changes")
    tone("light")
    ok(state()["light"] is True, "light at once")
    ok(wait(lambda: "color-scheme prefer-light" in read("gs") and "gtk-theme adw-gtk3" in read("gs")), "GTK apps are told")
    ok(wait(lambda: read("applied").startswith("1 " + h + "/w.png")), "the colors are made again, the wallpaper stays")
    ok(wait(lambda: "prefer-dark-theme=0" in read(".config/gtk-3.0/settings.ini")), "GTK 3 settings: light")
    t3, t4 = read(".config/gtk-3.0/settings.ini"), read(".config/gtk-4.0/settings.ini")
    ok("gtk-theme-name=adw-gtk3\n" in t3 and "Mine 12" in t3, "the light twin of the theme, your font stays")
    ok("gtk-theme-name=MyOwnTheme" in t4, "a theme of your own stays")
    tone("toggle")
    ok(state()["mode"] == "dark" and wait(lambda: "gtk-theme-name=adw-gtk3-dark" in read(".config/gtk-3.0/settings.ini")), "and back")
    wait(lambda: read(".cache/rice/tone-apps").strip() == "0")
    for x in ("light", "dark", "light", "dark", "light"):
        tone(x)
    ok(wait(lambda: read(".cache/rice/tone-apps").strip() == "1" and '"light": true' in read("applied").strip().split("\n")[-1]), "five quick changes: the last one counts")
    now = time.localtime()
    m = now.tm_hour * 60 + now.tm_min
    hm = lambda v: "%02d:%02d" % divmod(v % 1440, 60)
    tone("times", hm(m - 60), hm(m + 60))
    tone("auto")
    ok(state()["light"] is True, "by the clock: day")
    tone("times", hm(m + 60), hm(m - 60))
    ok(state()["light"] is False, "by the clock: night, also over midnight")
    ok(tone("times", "25:00", "8:00").returncode != 0 and tone("times", "8:00", "8:00").returncode != 0, "nonsense times are refused")
    put(h + "/.config/rice/tone.json", "{broken")
    ok(state()["mode"] == "dark", "a broken file is dark")

# commands.sh asks matugen for light colors only on the light desktop
sh = open(ROOT + "/quickshell/hyprquickpaper/commands.sh").read()
ok("cmd+=(-m light)" in sh and "tone.json" in sh, "the wallpaper's colors follow too")
print("1..%d" % n)
