pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// V9.1.6: screen time. Off until you turn it on (rice-usage on). It counts the seconds of the focused app, not while the screen
// is locked, not while you are away (three minutes without the mouse or a key; a film holds that off). Only the app's
// name is kept, in one small file a day on this computer. Nothing runs between two changes of the window but one slow timer.
Singleton {
    id: us
    property bool on: false
    property var limits: ({})
    property real cleared: 0
    property string day: ""
    property var apps: ({})                  // app -> seconds today
    property var hours: []                   // 24, seconds
    property int total: 0
    property bool ready: false               // today's file was read
    property bool locked: false
    property bool away: false
    property var quiet: ({})                 // app -> no more reminders today
    property var next: ({})                  // app -> the minute of the next reminder
    readonly property string home: Quickshell.env("HOME")
    readonly property var win: ToplevelManager.activeToplevel
    readonly property string app: win ? (win.appId || "") : ""
    readonly property bool counts: on && ready && !locked && !away && app !== ""
    property string counting: ""
    property double since: 0

    function stamp(d) { return Qt.formatDate(d, "yyyy-MM-dd") }
    function none() { const h = []; for (let i = 0; i < 24; i++) h.push(0); return h }
    onCountsChanged: step()
    onAppChanged: step()
    // what went by since the last look belongs to the app that was there
    function step() {
        const now = Date.now(), dt = (now - since) / 1000
        if (counting !== "" && ready) {
            // much longer than the timer: the computer slept
            const s = Math.max(0, dt > 90 ? 0 : dt), d = new Date()
            if (s > 0) {
                if (stamp(d) !== day) { save(); fresh(d) }
                const a = Object.assign({}, apps), h = hours.slice(), i = d.getHours()
                a[counting] = (a[counting] || 0) + s; h[i] = Math.min(3600, (h[i] || 0) + s)
                apps = a; hours = h; total = Object.keys(a).reduce(function(t, k) { return t + a[k] }, 0)
                dirty = true
                remind(counting)
            }
        }
        since = now
        counting = counts ? app : ""
    }
    function fresh(d) { day = stamp(d); apps = ({}); hours = none(); total = 0; quiet = ({}); next = ({}) }
    Timer { interval: 30000; repeat: true; running: us.on; onTriggered: { us.step(); if (us.dirty) us.save() } }

    // ---------- today's file ----------
    property bool dirty: false
    function save() {
        if (!ready || !dirty || day === "") return
        const a = {}
        for (const k in apps) if (apps[k] >= 1) a[k] = Math.round(apps[k])
        dirty = false
        out.path = home + "/.local/share/rice/usage/" + day + ".json"
        out.setText(JSON.stringify({ apps: a, hours: hours.map(function(x) { return Math.round(x) }) }) + "\n")
    }
    FileView { id: out; printErrors: false; atomicWrites: true; preload: false }
    onOnChanged: { if (on) { ready = false; readP.running = true } else { step(); save(); ready = false } }
    Process {
        id: readP
        command: ["bash", "-c", "umask 077; d=\"$HOME/.local/share/rice/usage\"; mkdir -p \"$d\"; cat \"$d/$1.json\" 2>/dev/null; true", "_", us.stamp(new Date())]
        stdout: StdioCollector { onStreamFinished: {
            us.fresh(new Date())
            try {
                const j = JSON.parse(text), a = {}
                for (const k in j.apps) if (Number(j.apps[k]) > 0) a[k] = Number(j.apps[k])
                us.apps = a; us.total = Object.keys(a).reduce(function(t, k) { return t + a[k] }, 0)
                if (j.hours && j.hours.length === 24) us.hours = j.hours.map(Number)
            } catch (e) { }
            us.since = Date.now(); us.counting = ""; us.ready = true
        } }
    }
    FileView {
        path: us.home + "/.config/rice/usage.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let j = {}
            try { j = JSON.parse(text()) } catch (e) { return }
            // everything was forgotten: here too
            if (us.cleared > 0 && Number(j.cleared || 0) > us.cleared && us.ready) { us.dirty = false; us.fresh(new Date()); us.since = Date.now() }
            us.cleared = Math.max(1, Number(j.cleared || 0))
            us.limits = j.limits || ({}); us.on = j.on === true
        }
        onLoadFailed: us.on = false
    }
    function turn(v) { Quickshell.execDetached([home + "/.local/bin/rice-usage", v ? "on" : "off"]) }

    // ---------- your limits ----------
    function remind(a) {
        const l = Number(limits[a] || 0)
        if (l <= 0 || quiet[a]) return
        const m = apps[a] / 60, n = next[a] || l
        // over it since before the shell started: from now on every quarter of an hour
        if (m < n) return
        const x = Object.assign({}, next); x[a] = Math.max(n, Math.floor(m)) + 15; next = x
        told.createObject(us, { app: a, mins: Math.floor(m) })
    }
    Component { id: told
        Process { id: tp; property string app: ""; property int mins: 0
            command: [us.home + "/.local/bin/rice-usage", "reached", app, us.nameOf(app), String(mins)]
            running: true
            stdout: StdioCollector { onStreamFinished: if (text.indexOf("enough") >= 0) { const q = Object.assign({}, us.quiet); q[tp.app] = true; us.quiet = q } }
            onExited: tp.destroy(500) } }

    // ---------- away, locked ----------
    // (a Quickshell without idle monitors: it counts on, until the screen locks)
    Loader { active: us.on; source: "UsageIdle.qml"; onLoaded: us.away = Qt.binding(function() { return item ? item.away : false }) }
    Trigger { name: us.on ? "arrive" : ""; fresh: true; onFired: function(o) { us.locked = o.trim().split(/\s+/)[1] === "lock" } }

    // ---------- names ----------
    function entry(a) { return DesktopEntries.heuristicLookup(/quickshell/i.test(a) ? "darkshadow-settings" : a) }
    // (windows of our own say "Quickshell")
    function nameOf(a) { if (/quickshell/i.test(a)) return "DarkShadowShell"; const e = entry(a); if (e && e.name) return e.name; const s = a.split(".").pop().replace(/[-_]/g, " "); return s.charAt(0).toUpperCase() + s.slice(1) }
    function iconOf(a) { const e = entry(a); return e && e.icon ? e.icon : a }
    function dur(s) { const m = Math.floor(s / 60); return m < 60 ? (m < 1 && s >= 1 ? "< 1" : m) + " min" : Math.floor(m / 60) + " h" + (m % 60 ? " " + (m % 60) + " min" : "") }
}
