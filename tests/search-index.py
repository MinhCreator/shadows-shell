#!/usr/bin/env python3
"""What the search of Settings can find: quickshell/rice-settings/search.json, written from the pages themselves.

  tests/search-index.py            is it up to date? (CI)
  tests/search-index.py --write    write it again (after you added, renamed or moved a setting)

One line per setting: [page, name, section, the line under it, "section" or "row"], in English (Settings translates them).
A name from a list in the code stands in EXTRA; one that only your computer knows (a font, a screen) is not in it."""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = ROOT + "/quickshell/rice-settings/"
OUT = DIR + "search.json"
STR = r'(?:I18n\.t\()?"((?:[^"\\]|\\.)*)"'

def text(s):
    return json.loads('"%s"' % s)


def first(rx, s):
    m = re.search(rx, s)
    return text(m.group(1)) if m else ""


def block(s, i):
    """the text of the item whose { is at i (strings and comments skipped)"""
    d, j, n = 0, i, len(s)
    while j < n:
        c = s[j]
        if c in "\"'`":
            j += 1
            while j < n and s[j] != c:
                j += 2 if s[j] == "\\" else 1
        elif s.startswith("//", j):
            j = s.find("\n", j)
            if j < 0:
                return s[i:]
        elif c == "{":
            d += 1
        elif c == "}":
            d -= 1
            if not d:
                return s[i:j + 1]
        j += 1
    return s[i:]


def own(b):
    """an item without the items in it: only its own properties"""
    out, d, j = [], 0, 0
    while j < len(b):
        c = b[j]
        if c in "\"'`":
            k = j + 1
            while k < len(b) and b[k] != c:
                k += 2 if b[k] == "\\" else 1
            if d == 1:
                out.append(b[j:k + 1])
            j = k + 1
            continue
        if b.startswith("//", j):
            k = b.find("\n", j)
            j = len(b) if k < 0 else k
            continue
        d += c == "{"
        if d == 1:
            out.append(c)
        d -= c == "}"
        j += 1
    return "".join(out)


FILES = {f[:-4]: open(DIR + f, encoding="utf-8").read() for f in os.listdir(DIR) if f.endswith(".qml")}


def is_row(comp, seen=()):
    """a setting: a SettingRow, or a component made from one"""
    if comp == "SettingRow":
        return True
    if comp in seen or comp not in FILES:
        return False
    m = re.search(r"^(\w+)\s*\{", FILES[comp], re.M)
    return bool(m) and is_row(m.group(1), seen + (comp,))


ROWS = {c for c in FILES if is_row(c)}


def scan(src, out, part=None, want=None, depth=0):
    """walks an item in the order it stands in the file"""
    # rows made on the spot: component Foo: ToggleRow { }
    rows = ROWS | {m.group(1) for m in re.finditer(r"\bcomponent\s+(\w+)\s*:\s*(\w+)", src) if m.group(2) in ROWS}
    skip = [(m.start(), m.start() + len(block(src, src.index("{", m.start())))) for m in re.finditer(r"\bcomponent\s+\w+\s*:\s*\w+\s*\{", src)]
    here, end = None, -1
    for m in re.finditer(r"(?<![\w.])([A-Z]\w+)\s*\{", src):
        i = m.start()
        if any(a <= i < b for a, b in skip) or src.rfind("//", src.rfind("\n", 0, i) + 1, i) >= 0:
            continue
        comp = m.group(1)
        b = block(src, m.end() - 1)
        if comp == "Part":
            here, end = first(r'\bof:\s*"(\w+)"', b), i + len(b)
            continue
        if i > end:
            here = None
        if want is not None and here != want:
            continue
        if comp == "SectionTitle":
            o = own(b)
            name = first(r"\btext\s*:\s*" + STR, o)
            out.append(("section", name, first(r"\bsub\s*:\s*" + STR, o)))
        elif comp in rows:
            o = own(b)
            name = first(r"\blabel\s*:\s*" + STR, o)
            if name:
                out.append(("row", name, first(r"\bdesc\s*:\s*" + STR, o)))
        elif comp in FILES and depth < 4 and re.search(r"\b(SectionTitle|%s)\s*\{" % "|".join(sorted(ROWS)), FILES[comp]) and comp not in ("PageScroll", "PageSlot"):
            scan(FILES[comp], out, depth=depth + 1)


# settings whose names come from a list in the code (page, section: names). The test looks that each name is still in the code
EXTRA = [
    (18, "Over your wallpaper", ["Shooting stars", "Rain", "Storm", "Snow", "Petals", "Fireflies"]),
    (2, "Launcher icon", ["Logo color"]),
    (4, "", ["Inner gaps", "Outer gaps", "Workspace gaps"]),
    (11, "Lock screen", ["Clock font"]),
    (12, "Clock", ["Clock font"]),
    (16, "Gaming mode", ["Game bar  ·  SUPER + G", "Performance overlay", "Keys on screen", "Use a gaming workspace"]),
    (19, "", ["Titles", "Descriptions", "Numbers", "Monospace", "Icon font"]),
    (28, "Arrange your screens", ["Its name", "Main screen", "Desktop widgets"]),
    (30, "", ["Launcher: find and open apps", "Files", "Settings (this window)", "Wallpapers",
          "Control center and notifications", "Game bar", "Translate everything on the screen", "Emoji",
          "The day: month and weather; the Shadow Monitor", "Lock the screen", "Clipboard: everything you copied",
          "Close the window", "Float / tile the window", "Split the other way", "Pseudo-tile (keep its own size)",
          "Focus the window next to it", "Minimize the window", "Bring back the last minimized window",
          "The next window of the stack", "The previous window of the stack",
          "Put the window into the stack on the left", "Put the window into the stack on the right",
          "Drag to move the window", "Drag to resize the window", "Task view: every workspace and its windows",
          "Go to workspace 1 … 10", "Move the window to a workspace", "Next / previous workspace",
          "The hidden scratch workspace", "Screenshot of an area", "Screenshot of the whole screen",
          "Save the last moments of the screen (Clips)", "Louder, quieter, mute", "Louder / quieter / mute",
          "Louder / quieter", "Screen brighter / darker", "Music", "Edit the desktop widgets",
          "Every key on one sheet", "Log out"]),
    (35, "", ["Last update"]),
    (49, "The computer", ["Sound", "Memory"]),
    (49, "The desktop", ["Crashes", "Another bar", "Icons"]),
    (49, "To put right", ["The shell", "Notifications", "Portal", "Password window", "Helpers", "Network", "Room on the disk"]),
    (61, "", ["Report a problem"]),
    (62, "", ["Update with packages"]),
]


def build():
    pages = []
    sh = FILES["shell"]
    for m in re.finditer(r'PageSlot \{ nav: win; idx: (\d+);[^\n]*?(?:file: "(\w+)\.qml"(?:; part: "(\w+)")?|(HomePage) \{)', sh):
        pages.append((int(m.group(1)), m.group(2) or m.group(4), m.group(3)))
    res, seen = [], set()
    for n, f, part in sorted(pages):
        out, sect = [], ""
        scan(FILES[f], out, want=part)
        for kind, name, sub in out:
            if kind == "section":
                sect = name
                if not name:
                    continue
            e = [n, name, "" if kind == "section" else sect, sub, kind]
            if (n, name, e[2]) not in seen:
                seen.add((n, name, e[2]))
                res.append(e)
    code = "".join(FILES.values()) + open(ROOT + "/bin/rice-keymap", encoding="utf-8").read() + open(ROOT + "/bin/rice-check", encoding="utf-8").read()
    for n, sect, names in EXTRA:
        for name in names:
            if '"%s"' % name not in code:
                sys.exit("search-index.py: %r (EXTRA, page %d) is not in the code any more" % (name, n))
            if (n, name, sect) not in seen:
                res.append([n, name, sect, "", "row"])
    return sorted(res, key=lambda r: r[0])


def dump(rows):
    return "[\n" + ",\n".join(json.dumps(r, ensure_ascii=False) for r in rows) + "\n]\n"


if __name__ == "__main__":
    new = dump(build())
    if "--write" in sys.argv:
        open(OUT, "w", encoding="utf-8").write(new)
        print("search.json: %d settings and sections" % len(json.loads(new)))
        sys.exit(0)
    old = open(OUT, encoding="utf-8").read() if os.path.exists(OUT) else ""
    if old != new:
        a, b = ([] if not old else [json.dumps(r) for r in json.loads(old)]), [json.dumps(r) for r in json.loads(new)]
        for r in b:
            if r not in a:
                print("  new:  " + r)
        for r in a:
            if r not in b:
                print("  gone: " + r)
        sys.exit("search.json is not up to date: python3 tests/search-index.py --write")
    print("search-index: ok (%d)" % len(json.loads(new)))
