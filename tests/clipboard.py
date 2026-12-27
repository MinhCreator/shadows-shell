#!/usr/bin/env python3
"""rice-clip with a cliphist that keeps its things in a folder (and the real one when it is there)"""
import json
import os
import subprocess
import sys
import tempfile
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
n = 0


def ok(good, what):
    global n
    n += 1
    print("%s %d - %s" % ("ok" if good else "not ok", n, what))
    if not good:
        sys.exit(1)


FAKE = r'''#!/usr/bin/env python3
import os, sys
d = os.environ["HOME"] + "/hist"
a = [x for x in sys.argv[1:]]
wide = 100
while a and a[0].startswith("-"):
    if a[0] == "-preview-width":
        if os.path.exists(d + "/old"):
            sys.exit(1)
        wide = int(a[1])
    a = a[2:]
fs = sorted((int(x) for x in os.listdir(d) if x.isdigit()), reverse=True)
if a[0] == "list":
    for i in fs:
        b = open("%s/%d" % (d, i), "rb").read()
        print("%d\t%s" % (i, ("binary data image/png" if os.path.exists(d + "/old") else "[[ binary data %d B png 40x20 ]]" % len(b)) if b[:4] == b"\x89PNG" else " ".join(b.decode().split())[:wide]))
else:
    p = "%s/%s" % (d, sys.stdin.read().split("\t")[0])
    if a[0] == "decode":
        sys.stdout.buffer.write(open(p, "rb").read())
    else:
        os.remove(p)
'''


def png(w, h):
    def part(t, b):
        return len(b).to_bytes(4, "big") + t + b + zlib.crc32(t + b).to_bytes(4, "big")
    return b"\x89PNG\r\n\x1a\n" + part(b"IHDR", w.to_bytes(4, "big") + h.to_bytes(4, "big") + b"\x08\x02\0\0\0") + part(b"IDAT", zlib.compress((b"\0" + b"\x20\x80\xc0" * w) * h)) + part(b"IEND", b"")


with tempfile.TemporaryDirectory() as h:
    os.makedirs(h + "/bin")
    os.makedirs(h + "/hist")

    def tool(name, text):
        open(h + "/bin/" + name, "w").write(text)
        os.chmod(h + "/bin/" + name, 0o755)

    tool("cliphist", FAKE)
    tool("wl-copy", '#!/bin/sh\n[ "$1" = -- ] && printf %s "$2" >"$HOME/copied" || cat >"$HOME/copied"\n')
    tool("wtype", "#!/bin/sh\n")
    tool("xdg-user-dir", "#!/bin/sh\nexit 1\n")
    tool("xdg-open", '#!/bin/sh\necho "$1" >"$HOME/opened"\n')
    tool("tesseract", '#!/bin/sh\n[ "$1" = --list-langs ] && echo eng && exit; echo head; for w in Total:96 149,99:91 "|:95" kj4a:22 Faktura:88; do printf "5\\t1\\t1\\t1\\t1\\t1\\t0\\t0\\t9\\t9\\t%s\\t%s\\n" "${w#*:}" "${w%:*}"; done\n')
    env = dict(os.environ, HOME=h, PATH=h + "/bin:" + os.environ["PATH"], LANG="C.UTF-8")

    def put(i, b):
        open("%s/hist/%d" % (h, i), "wb").write(b)

    def run(*a):
        return subprocess.run([sys.executable, "-B", ROOT + "/bin/rice-clip", *a], env=env, capture_output=True, text=True)

    long = "The first line\n" + "word " * 60 + "needle\nend"
    put(1, long.encode())
    put(2, b"https://example.org/a?b=1&c=2")
    put(3, png(900, 300))
    j = json.loads(run("list").stdout)
    e = {x["id"]: x for x in j["items"]}
    ok([x["id"] for x in j["items"]] == [3, 2, 1] and e[3]["kind"] == "image" and "img" not in e[3] and j["todo"] == 1, "the list does not wait for pictures")
    ok("needle" in e[1]["text"], "it has more than the first 100 letters")
    l = [json.loads(x) for x in run("fill").stdout.splitlines()]
    ok(os.path.isfile(l[0]["img"]) and l[0]["words"] == "" and "149,99" in l[-1]["words"] and "|" not in l[-1]["words"] and "kj4a" not in l[-1]["words"], "the picture comes first, then its words")
    j = json.loads(run("list").stdout)
    ok(j["todo"] == 0 and "Faktura" in j["items"][0]["words"] and os.path.isfile(j["items"][0]["img"]) and run("fill").stdout == "", "they are kept: made only once")
    f = json.loads(run("full", "1").stdout)
    ok(f["text"] == long and f["lines"] == 3 and f["words"] == 65, "all of a text")
    ok(run("full", "99").returncode == 1, "an entry that is gone")
    run("copy", "1")
    ok(open(h + "/copied").read() == long, "copied back as it was")
    run("words", "3")
    ok("Faktura" in open(h + "/copied").read(), "the words of a picture")
    p = run("save", "3").stdout.strip()
    ok(p.startswith(h + "/Pictures/Clipboard/") and open(p, "rb").read() == png(900, 300), "a picture saved, as big as it was")
    ok(run("save", "1").returncode == 1 and run("open-it", "1").returncode == 1 and not os.path.exists(h + "/opened"), "a text is no picture and no link")
    run("open-it", "2")
    subprocess.run(["sleep", "0.3"])
    ok(open(h + "/opened").read().strip() == "https://example.org/a?b=1&c=2", "a link opens")
    run("pin", "2")
    ok(json.loads(run("list").stdout)["pins"] == ["https://example.org/a?b=1&c=2"], "pinned")
    open(h + "/hist/old", "w").close()
    ok([x["kind"] for x in json.loads(run("list").stdout)["items"]] == ["image", "text", "text"], "an older cliphist works too")
    run("delete", "3")
    ok([x["id"] for x in json.loads(run("list").stdout)["items"]] == [2, 1], "removed")
print("1..%d" % n)
