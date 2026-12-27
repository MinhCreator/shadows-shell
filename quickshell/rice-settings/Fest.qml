pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Christmas (Settings > Appearance > Christmas; rice-season): what of it is on. The same file is in the desktop, in Settings and on the
// lock screen, like the parts that draw it: FairyLights.qml (lights), SnowCap.qml (snow on an edge), Snowfall.qml, Hat.qml.
// With it off nothing of them is made.
Singleton {
    id: fest
    property var c: ({})
    readonly property bool on: c.on === true
    readonly property string lights: on && c.lights !== "off" ? (c.lights || "twinkle") : ""      // "" | still | twinkle
    readonly property string bulbs: ["gold", "ice", "candy"].indexOf(c.bulbs) >= 0 ? c.bulbs : "classic"
    readonly property string snow: on && c.snow !== "off" ? (c.snow || "light") : ""              // "" | light | full
    readonly property bool caps: on && c.caps !== false
    // V9.3.1: snow that gathers and that you sweep off (SnowPile.qml): on windows, on widgets. Off until you turn it on
    readonly property bool onWins: on && c.pile_win === true
    readonly property bool onWids: on && c.pile_wid === true
    readonly property bool hats: on && c.hats !== false
    readonly property bool launcher: on && c.launcher !== false
    readonly property bool settings: on && c.settings !== false
    readonly property bool lock: on && c.lock !== false
    // the lights change places every now and then: one clock for all of them, and it only runs while some are seen
    property int lit: 0
    property int seen: 0
    // V9.3.2: on battery it goes on, a little lighter (20 pictures a second instead of 30). It used to stop there, and the snow hung still
    // in the air. Only with "Rest on battery" it goes away until the charger is in; in gaming mode always
    property bool battery: false
    property bool quiet: false
    readonly property bool calm: quiet || battery && c.rest_batt === true
    readonly property int beat: battery ? 50 : 33
    Timer { interval: 1700; repeat: true; running: fest.lights === "twinkle" && fest.seen > 0 && !fest.calm; onTriggered: fest.lit = 1 - fest.lit }
    function art(n) { return "file://" + Quickshell.shellPath("../rice-desktop/xmas/" + n) }       // (the pictures are there once, for all three)

    function take(t) { let j = {}; try { j = t.trim() !== "" ? JSON.parse(t) : {} } catch (e) { return } c = j }
    FileView {
        id: fv
        path: Quickshell.env("HOME") + "/.config/rice/season.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: fest.take(text())
        onLoadFailed: if (fest.c.on !== undefined) fest.c = {}
    }
    // (a file that is not there yet cannot be watched)
    Timer { interval: fest.c.on === undefined ? 4000 : 30000; repeat: true; running: true; onTriggered: fv.reload() }
}
