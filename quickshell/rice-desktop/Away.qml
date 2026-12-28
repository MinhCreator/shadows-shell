import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects

// V9.8.0: the picture while you are away (Settings > Lock & login > When you're away): nobody touched anything for a while, and a scene
// (Scene.qml) comes over every screen, before it is locked. The first key or movement takes it away again. hypridle says when
// ("rice-lock away on"); "TIME on|try|off|rest" in ~/.cache/rice/away. rest: the screens are off, nothing has to move.
Scope {
    id: aw
    property string wallpaper: ""
    property bool open: false
    property bool rest: false
    property real t: 0
    property real gone: 0
    property string style: "atom"
    property var cfg: ({})
    property var pics: []
    property double since: 0
    Trigger { name: "away"; fresh: true
        onFired: function(o) {
            const w = o.split(/\s+/)[1] || ""
            if (w === "on" || w === "try") aw.show(w === "try" ? o.split(/\s+/)[2] || "" : "")
            else if (w === "rest") aw.rest = true
            else aw.hide()
        } }
    // the lock screen is there: this one goes without a word
    Trigger { name: "arrive"; onFired: function(o) { if (o.split(" ")[1] === "lock") aw.off() } }
    property string want: ""
    function show(only) { want = only; rest = false; if (open && gone === 0) { if (only !== "") style = only; return } cfgP.running = false; cfgP.running = true }
    Process { id: cfgP; command: [Quickshell.env("HOME") + "/.local/bin/rice-lock", "state"]
        stdout: StdioCollector { onStreamFinished: {
            try { aw.cfg = JSON.parse(text) } catch (e) { aw.cfg = {} }
            aw.style = aw.want || aw.cfg.away || "atom"
            if (aw.style === "slides") picsP.running = true
            outA.stop(); aw.t = 0; aw.gone = 0; aw.since = Date.now(); aw.open = true; inA.restart()
        } } }
    Process { id: picsP; command: [Quickshell.env("HOME") + "/.local/bin/rice-walls", "list"]
        stdout: StdioCollector { onStreamFinished: { try {
            const l = (JSON.parse(text).walls || []).map(function(x) { return typeof x === "string" ? x : x.path || x.file || "" }).filter(function(x) { return /\.(png|jpe?g|webp)$/i.test(x) })
            for (let i = l.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); const y = l[i]; l[i] = l[j]; l[j] = y }
            aw.pics = l.slice(0, 200).map(aw.url)
        } catch (e) { } } } }
    function url(p) { return p === "" ? "" : "file://" + p.split("/").map(encodeURIComponent).join("/") }
    function hide() { if (!open || outA.running) return; inA.stop(); outA.restart() }
    function off() { inA.stop(); outA.stop(); open = false; gone = 0; t = 0; pics = [] }
    NumberAnimation { id: inA; target: aw; property: "t"; from: 0; to: 1; duration: 2100 }
    NumberAnimation { id: outA; target: aw; property: "gone"; from: 0; to: 1; duration: 480; easing.type: Easing.InOutCubic; onFinished: aw.off() }

    NPal { id: pal; theme: "shell"; alpha: 1; dark: true }
    SystemClock { id: clk; precision: SystemClock.Minutes }
    function two(n) { return n < 10 ? "0" + n : "" + n }
    readonly property bool stage: open && style === "stage"
    LyricsUser { active: aw.stage }
    CavaUser { active: aw.stage && Player.playing && !aw.rest }

    Variants {
        model: aw.open ? Quickshell.screens : []
        PanelWindow {
            id: w
            required property var modelData
            screen: modelData
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "rice-away"
            WlrLayershell.keyboardFocus: aw.gone > 0 ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
            Item {
                anchors.fill: parent; focus: true
                Keys.onPressed: function(e) { e.accepted = true; aw.hide() }
                opacity: Math.min(1, aw.t * 3.2) * (1 - aw.gone)
                Rectangle { anchors.fill: parent; color: "black" }
                // it wanders a few pixels, so nothing burns into an OLED screen
                Scene {
                    id: sc
                    readonly property real walk: aw.since > 0 ? tm / 60 : 0
                    width: parent.width; height: parent.height; scale: 1.02
                    x: 11 * Math.sin(walk * 1.3); y: 8 * Math.cos(walk * 0.9)
                    mode: "away"; style: aw.style; live: aw.open && !aw.rest; fps: Look.eco ? 30 : 60; sq: Look.sq
                    hh: aw.cfg.clock_24h === false ? String((clk.hours + 11) % 12 + 1) : aw.two(clk.hours); mm: aw.two(clk.minutes)
                    dateText: { const d = clk.date; return Tr.day(d.getDay()) + ", " + d.getDate() + " " + Tr.month(d.getMonth(), true) }
                    font: Fonts.main; num: Fonts.numbers; shape: Look.shape
                    wall: aw.url(Walls.of(w.modelData.name) || aw.wallpaper); pics: aw.pics
                    primary: pal.primary; inkPrimary: pal.inkPrimary; container: pal.container; inkContainer: pal.inkContainer; surface: Qt.rgba(pal.surface.r, pal.surface.g, pal.surface.b, 1); dim: pal.dim; fg: "#f2f2f5"
                    t: aw.t; gone: aw.gone * 0.6
                    hasMusic: aw.stage && Player.has; title: Player.title; artist: Player.artist; art: Player.art; playing: Player.playing; frac: Player.frac
                    words: aw.stage ? Lyrics.textAt(Lyrics.cur) : ""; words2: aw.stage && Lyrics.lines.length > 0 ? Lyrics.textAt(Lyrics.cur + 1) : ""; bands: aw.stage && Player.playing ? CavaFeed.bands : []
                    soft: Component { Item {
                        property string src: ""
                        Image { id: sim; anchors.fill: parent; visible: false; source: parent.src; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; sourceSize.width: 480 }
                        MultiEffect { anchors.fill: parent; source: sim; visible: sim.status === Image.Ready; autoPaddingEnabled: false; blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.1; saturation: 0.1 }
                    } }
                }
            }
            // the first movement: not the one that a window coming up under the pointer makes
            MouseArea {
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.BlankCursor
                property real x0: -1
                property real y0: -1
                onPositionChanged: function(m) { if (x0 < 0 || Date.now() - aw.since < 700) { x0 = m.x; y0 = m.y; return } if (Math.hypot(m.x - x0, m.y - y0) > 6) aw.hide() }
                onPressed: aw.hide(); onWheel: aw.hide()
            }
        }
    }
}
