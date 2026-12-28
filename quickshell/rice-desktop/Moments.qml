pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// V9.6.1: New Year's Eve. The last hour is counted down on the island, the last ten seconds big on the screen (NewYear.qml), and at
// midnight there are fireworks: over everything for a moment, then over your wallpaper for ten minutes. All year long this is one
// look at the clock a minute. rice-moments (Settings > Appearance > Christmas) turns it off, or shows it now.
Singleton {
    id: mo
    property bool newyear: true
    property bool bye: true
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/moments.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: { let j = {}; try { j = JSON.parse(text()) || {} } catch (e) { return } mo.newyear = j.newyear !== false; mo.bye = j.bye !== false }
        onLoadFailed: { mo.newyear = true; mo.bye = true }
    }
    property real shift: 0                    // ms: "see it now" sets the clock of this forward
    readonly property bool trying: shift !== 0
    property int togo: 9999999                // seconds until midnight of the 31st of December
    property int year: 0                      // the year that comes; after midnight: the new one
    property bool show: false                 // the first moments after midnight
    property bool party: false                // the fireworks over the wallpaper
    readonly property bool soon: (newyear || trying) && togo <= 3600
    readonly property bool close: soon && togo <= 10
    function two(n) { return (n < 10 ? "0" : "") + n }
    readonly property string clock: two(Math.floor(togo / 60) % 60) + ":" + two(togo % 60)
    // the seconds until the next New Year from a time, and which one it is
    function until(ms) { const n = new Date(ms), y = n.getFullYear() + 1; return [(new Date(y, 0, 1).getTime() - ms) / 1000, y] }
    function look() {
        const u = until(Date.now() + shift), was = togo
        // it went past midnight just now (and not while the computer slept)
        if (was <= 5 && u[0] > 86400) { if (newyear || trying) midnight(); togo = 9999999 }
        else { togo = Math.max(0, Math.ceil(u[0] - 0.02)); year = u[1] }
        // to the next whole second in the last hour; before that once a minute
        t.interval = togo <= 3602 ? Math.max(20, Math.round((u[0] % 1) * 1000) + 8) : Math.min(60000, Math.max(1000, (u[0] - 3601) * 1000))
        t.restart()
    }
    function midnight() { show = true; party = true; showT.restart(); partyT.interval = trying ? 26000 : 600000; partyT.restart() }
    function tryNow() { if (trying) return; const u = until(Date.now()); shift = (u[0] - 13) * 1000; togo = 13; look() }
    Timer { id: t; interval: 1500; running: true; onTriggered: mo.look() }
    Timer { id: showT; interval: 17000; onTriggered: { mo.show = false; if (mo.trying) { mo.shift = 0; mo.togo = 9999999; mo.look() } } }
    Timer { id: partyT; onTriggered: mo.party = false }
    Trigger { name: "newyear"; onFired: mo.tryNow() }
}
