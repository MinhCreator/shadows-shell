#!/usr/bin/env python3
"""niri: the parts of its config the shell's look depends on, and that the cards of the bar can come up more than once."""
import glob
import importlib.machinery
import importlib.util
import os
import re

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
import sys
sys.dont_write_bytecode = True
loader = importlib.machinery.SourceFileLoader("rice_niri", os.path.join(root, "bin", "rice-niri"))
rn = importlib.util.module_from_spec(importlib.util.spec_from_loader("rice_niri", loader))
loader.exec_module(rn)

qml = os.path.join(root, "quickshell", "rice-desktop")
f = rn.F((26, 4))
rules = "\n".join(rn.layer_rules(f, False))

# the wallpaper stays still behind the workspaces
back = re.search(r'match namespace="(\^\([^"]*mpvpaper[^"]*)"', rules).group(1)
for n in ("rice-backdrop", "awww-daemon", "swww-daemon", "mpvpaper", "rice-wallfx"):
    assert re.search(back, n), n
assert not re.search(back, "rice-bar") and not re.search(back, "rice-widget")

# every card of the shell blurs what is behind it, windows too; what lies on the wallpaper does not
yes = re.search(r'match namespace="(\^rice-)"', rules).group(1)
no = re.search(r'exclude namespace="([^"]*)"', rules).group(1)
names = set()
for p in glob.glob(qml + "/*.qml"):
    names.update(re.findall(r'WlrLayershell\.namespace: "([^"]+)"', open(p).read()))
assert "rice-taskview" in names and "rice-widget" in names
for n in names:
    over = bool(re.search(yes, n)) and not re.search(no, n)
    assert over == (n not in ("rice-widget", "rice-widget-editor", "rice-backdrop", "rice-desktop-click", "rice-wallfx")), n

# no blur without a niri that has it, or when it is off
assert "background-effect" not in "\n".join(rn.layer_rules(rn.F((25, 11)), False))
assert "background-effect" not in "\n".join(rn.layer_rules(f, True))

# niri's own hot corner is off: the bar has a button there
m = "\n".join(rn.misc(f, False, {}, False))
assert re.search(r"hot-corners \{\s*off\s*\}", m), m

# V9.2.9: the window of the bar's cards must not wait for something that is only visible inside of it
bar = open(qml + "/Bar.qml").read()
line = re.search(r"visible: bar\.visible && \((.*)\)\n", bar).group(1)
assert "barPop.visible" not in line and "trayMenu.visible" not in line, line
isl = open(qml + "/DynIsland.qml").read()
assert "cardShown: card.visible" not in isl

# the blur is there while something moves: nobody waits for the end of an animation
for p in glob.glob(qml + "/*.qml"):
    for x in re.findall(r"NiriBlur \{[^\n]*", open(p).read()):
        assert not re.search(r"on: [^;}]*\bt > 0?\.9", x), (os.path.basename(p), x)
print("niri: ok")
