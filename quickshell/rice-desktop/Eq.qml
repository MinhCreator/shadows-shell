pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick

// V9.1.6: the equalizer (rice-equalizer does the work, PipeWire makes the sound). Every output has its own curve: when the sound goes
// to another one, its curve comes along. While you drag, the newest curve is sent as soon as the one before it arrived.
Singleton {
    id: eq
    property bool on: false
    property var devices: ({})
    property bool ok: true
    property string why: ""
    readonly property var freqs: ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-equalizer"
    // the same curves as in rice-equalizer
    readonly property var presets: ({
        flat: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], bass: [6, 5.5, 4, 1.5, 0, 0, 0, 0, 0, 0], warm: [2.5, 3, 2.5, 2, 1, 0, -0.5, -1, -1.5, -2],
        voice: [-6, -4, -1.5, 0.5, 2, 3, 3.5, 2.5, 0, -1.5], clear: [-1, -1, -0.5, 0, 0, 0.5, 1.5, 3, 4, 4.5], smile: [5, 4.5, 2.5, 0, -2, -2, 0, 2.5, 4, 4.5],
        small: [-9, -3, 3, 4, 2, 0, 1, 2, 2.5, 1.5], night: [-8, -6, -3, 0, 1.5, 2, 1.5, 0, -2, -3]
    })
    readonly property var names: ({ flat: "Flat", bass: "Bass", warm: "Warm", voice: "Voices", clear: "Treble", smile: "Lively", small: "Laptop", night: "Late night", own: "Yours" })
    readonly property string sink: { const s = Pipewire.defaultAudioSink; return s && (s.name || "").indexOf("rice_eq") !== 0 ? (s.name || "") : "" }
    readonly property var mine: devices[sink] || ({})
    readonly property var own: mine.own && mine.own.length === 10 ? mine.own : null
    readonly property string preset: mine.preset === "own" ? (own ? "own" : "flat") : (presets[mine.preset] ? mine.preset : "flat")
    readonly property var gains: preset === "own" ? own : presets[preset]

    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/eq.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { const j = JSON.parse(text()); eq.devices = j.devices || ({}); eq.on = j.on === true } catch (e) { } }
        onLoadFailed: { eq.on = false; eq.devices = ({}) }
    }
    // another output, or the sound came back: the curve that belongs to it (and the equalizer, if it is not running)
    onSinkChanged: if (sink !== "") follow.restart()
    onOnChanged: if (on) follow.restart()
    Timer { id: follow; interval: 500; onTriggered: if (eq.on && eq.sink !== "") Quickshell.execDetached([eq.bin, "output", eq.sink]) }

    function put(d) { const a = Object.assign({}, devices); a[sink] = Object.assign({}, a[sink] || {}, d); devices = a }
    function turn(v) { if (!ok) return; on = v; Quickshell.execDetached([bin, v ? "on" : "off"]) }
    // (one after another in one go: the second would wait for the first anyway)
    function save(words) { Quickshell.execDetached(["bash", "-c", "b=\"$1\"; w=\"$2\"; shift 2; \"$b\" \"$@\" && [ \"$w\" = 1 ] && \"$b\" on; exit 0", "_", bin, on ? "0" : "1"].concat(words)); on = true }
    function pick(k) { if (!ok || (k === "own" && !own)) return; put({ preset: k }); save(["preset", k]) }
    function set(g) { if (!ok) return; const v = g.map(function(x) { return Math.round(x * 10) / 10 }); put({ preset: "own", own: v }); save(["gains"].concat(v.map(String))) }
    property var next: null
    function hear(g) { if (!on) return; next = g; pump() }
    function pump() { if (liveP.running || !next) return; liveP.command = [bin, "live"].concat(next.map(function(x) { return x.toFixed(1) })); next = null; liveP.running = true }
    Process { id: liveP; onExited: eq.pump() }
    // can it work here? asked when the page is first looked at
    property bool asked: false
    function ask() { if (asked) return; asked = true; askP.running = true }
    Process { id: askP; command: [eq.bin, "state"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); eq.ok = j.ok !== false; eq.why = j.why || "" } catch (e) { } } } }
}
