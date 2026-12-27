import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick

// V9.2.6: the controls: the first side of the panel in the middle (Hub.qml; SUPER + A). What plays on the left, big; your switches
// in the middle, the ones you use most the biggest; the sound, the microphone and the brightness as columns; the way out below.
// It has the names the tiles of the control center (CcTile.qml) ask for, so both use the same ones.
Item {
    id: cc
    readonly property var self: cc             // (a tile has a property of the same name)
    property bool open: false
    property var pal: null
    property var nf: null
    signal away()
    function hide() { away() }
    property real sw: 1920
    readonly property color primary: pal.primary
    readonly property color inkPrimary: pal.inkPrimary
    readonly property color container: pal.container
    readonly property color inkContainer: pal.inkContainer
    readonly property color card: pal.card
    readonly property color cardHi: pal.cardHi
    readonly property color fg: pal.fg
    readonly property color dim: pal.dim
    onOpenChanged: if (open) { refresh(); inA.restart() }
    Component.onCompleted: if (open) refresh()

    // ---------- data ----------
    property var sv: ({})
    property string ssid: ""
    property string btDev: ""
    property int bright: -1
    property bool recording: false
    property real recStart: 0
    property var now: new Date()
    readonly property var batt: UPower.displayDevice
    readonly property bool hasBatt: !!batt && batt.isPresent && batt.isLaptopBattery
    readonly property int battPct: batt ? Math.round(batt.percentage * 100) : 0
    readonly property bool charging: !!batt && (batt.state === UPowerDeviceState.Charging || batt.state === UPowerDeviceState.FullyCharged)
    readonly property var wx: BarSvc.wx
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [cc.sink, cc.source] }
    function two(n) { return n < 10 ? "0" + n : "" + n }
    readonly property string recTime: {
        const s = Math.max(0, Math.floor(now.getTime() / 1000 - recStart))
        return two(Math.floor(s / 3600)) + ":" + two(Math.floor(s / 60) % 60) + ":" + two(s % 60)
    }
    Process {
        id: svProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-services\" state 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { cc.sv = JSON.parse(text) } catch (e) { } } }
    }
    Process {
        id: netProc
        command: ["bash", "-c", [
            "echo \"ssid=$(nmcli -t -f active,ssid dev wifi 2>/dev/null | sed -n 's/^yes://p' | head -1)\"",
            "echo \"bt=$(bluetoothctl devices Connected 2>/dev/null | head -1 | cut -d' ' -f3-)\"",
            "command -v brightnessctl >/dev/null && echo \"br=$(brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d %)\""
        ].join("; ")]
        stdout: StdioCollector {
            onStreamFinished: {
                text.split("\n").forEach(function(l) {
                    const i = l.indexOf("="); if (i < 0) return
                    const k = l.substring(0, i), v = l.substring(i + 1).trim()
                    if (k === "ssid") cc.ssid = v
                    else if (k === "bt") cc.btDev = v
                    else if (k === "br") { const n = parseInt(v); cc.bright = isNaN(n) ? -1 : n }
                })
            }
        }
    }
    Trigger {
        path: Quickshell.env("HOME") + "/.cache/rice/record.json"
        every: 2000
        onContent: function(t) {
            let j = null
            try { j = t.trim() !== "" ? JSON.parse(t) : null } catch (e) { j = null }
            cc.recording = j !== null
            if (j) cc.recStart = j.start || Date.now() / 1000
        }
    }
    function refresh() { if (!svProc.running) svProc.running = true; if (!netProc.running) netProc.running = true; now = new Date() }
    Timer { interval: 4000; running: cc.open; repeat: true; onTriggered: cc.refresh() }
    Timer { interval: 1000; running: cc.open; repeat: true; onTriggered: cc.now = new Date() }
    Timer { id: again; interval: 900; onTriggered: cc.refresh() }
    function bin(a) { Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/" + a[0] + "\" \"${@}\"", "_"].concat(a.slice(1))) }
    function sh(c) { Quickshell.execDetached(["bash", "-c", c]) }
    function flip(key) {
        const n = Object.assign({}, sv); n[key] = !sv[key]; sv = n
        if (key === "dnd" && nf && nf.shellMode) nf.setDnd(n.dnd)
        else bin(["rice-services", "set", key, n[key] ? "on" : "off"])
        again.restart()
    }

    function shotSoon() { shotT.restart() }
    Timer { id: shotT; interval: 450; onTriggered: cc.bin(["rice-hotcorner", "shot", "region"]) }
    function nextProfile() {
        const p = sv.profile || "", next = p === "power-saver" ? "balanced" : (p === "balanced" ? "performance" : "power-saver")
        const n = Object.assign({}, sv); n.profile = next; sv = n
        bin(["rice-services", "profile", next]); again.restart()
    }

    // ---------- how it comes in: one part after another ----------
    property real go: 1
    NumberAnimation { id: inA; target: cc; property: "go"; from: 0; to: 1; duration: Look.ms(640); easing.type: Easing.Linear }
    function at(i) { const p = Math.max(0, Math.min(1, (go - i * 0.05) / 0.5)); return 1 - Math.pow(1 - p, 4) }

    // ---------- what plays ----------
    Rectangle {
        id: mus
        width: 290; height: parent.height; radius: Look.sq ? 0 : 28; color: cc.card; clip: true
        opacity: cc.at(0); transform: Translate { y: (1 - cc.at(0)) * 26 }
        Instantiator { model: cc.open ? 1 : 0; delegate: QtObject { Component.onCompleted: Player.hold(); Component.onDestruction: Player.release() } }
        Floaty { seed: 9; from: 0.02; base: 200; strong: 0.9; color: cc.primary; count: 6; running: cc.open }
        Item {
            id: cv
            anchors.horizontalCenter: parent.horizontalCenter; y: 26; width: Math.min(216, mus.height - 250); height: width
            WavyArc { anchors.fill: parent; value: Player.frac; moving: Player.playing && cc.open; thick: 5; color: cc.primary; track: Look.veil(0.12) }
            ShapeImage { anchors.centerIn: parent; width: parent.width * 0.8; height: width; kind: Look.shape; source: Player.art; empty: cc.container; fallbackColor: cc.inkContainer
                SlowSpin { turn: 360; period: 26000; running: cc.open && Player.playing } }
        }
        Column {
            x: 20; y: cv.y + cv.height + 16; width: parent.width - 40; spacing: 3
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: Player.title; color: cc.fg; font.family: Fonts.main; font.pixelSize: 19; font.weight: Font.Bold }
            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: Player.has ? Player.artist : Tr.t("Play something and it shows up here"); color: cc.dim; font.family: Fonts.main; font.pixelSize: 13 }
        }
        WavyLine { x: 24; anchors.bottom: ctl.top; anchors.bottomMargin: 12; width: parent.width - 48; height: 22; visible: Player.has; value: Player.frac; moving: Player.playing && cc.open; seekable: true
            color: cc.primary; track: Look.veil(0.12); onMoved: function(v) { Player.seekTo(v) } }
        Row {
            id: ctl
            anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 22; spacing: 8
            Repeater {
                model: [["skip_previous", 0], ["", 1], ["skip_next", 2]]
                delegate: Rectangle {
                    id: pb
                    required property var modelData
                    readonly property bool big: modelData[1] === 1
                    width: big ? 92 : 58; height: 56; radius: Look.sq ? 0 : (pbm.pressed ? 14 : (big && Player.playing ? 20 : 28)); color: big ? cc.primary : (pbm.containsMouse ? cc.cardHi : Look.veil(0.08))
                    opacity: Player.has ? 1 : 0.45
                    Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                    MIcon { anchors.centerIn: parent; size: pb.big ? 28 : 22; filled: true; name: pb.big ? (Player.playing ? "pause" : "play_arrow") : pb.modelData[0]; glyph: ""; color: pb.big ? cc.inkPrimary : cc.fg }
                    MouseArea { id: pbm; anchors.fill: parent; hoverEnabled: true; enabled: Player.has; cursorShape: Qt.PointingHandCursor
                        onClicked: { Sfx.play("click"); if (pb.modelData[1] === 1) Player.toggle(); else if (pb.modelData[1] === 0) Player.prev(); else Player.next() } }
                }
            }
        }
    }

    // ---------- the switches ----------
    readonly property real gx: mus.width + 12
    readonly property real sideW: 3 * 66 + 2 * 10
    readonly property real gw: width - gx - sideW - 12
    readonly property real gh: height - 76 - 12
    readonly property real cw: (gw - 30) / 4
    readonly property real ch: (gh - 40) / 5
    // [what, column, row, wide, high, name, sign]
    readonly property var tiles: [["wifi", 0, 0, 2, 2, "Wi-Fi", "wifi"], ["bluetooth", 2, 0, 2, 1, "Bluetooth", "bluetooth"], ["dnd", 2, 1, 1, 1, "Do Not Disturb", "do_not_disturb_on"], ["tone", 3, 1, 1, 1, "Light mode", "light_mode"],
        ["nightlight", 0, 2, 1, 1, "Night light", "nightlight"], ["awake", 1, 2, 1, 1, "Keep awake", "coffee"], ["profile", 2, 2, 2, 1, "Power mode", "balance"],
        ["vpn", 0, 3, 2, 1, "VPN", "vpn_key"], ["airplane", 2, 3, 1, 1, "Airplane", "airplanemode_active"], ["picker", 3, 3, 1, 1, "Color picker", "colorize"],
        ["record", 0, 4, 1, 1, "Record", "radio_button_checked"], ["shot", 1, 4, 1, 1, "Screenshot", "screenshot_region"], ["wallpaper", 2, 4, 1, 1, "Wallpaper", "wallpaper"], ["files", 3, 4, 1, 1, "Files", "folder"]]
    Repeater {
        model: cc.tiles
        delegate: CcTile {
            required property var modelData
            required property int index
            readonly property real p: cc.at(1 + (modelData[1] + modelData[2]) * 0.7)
            cc: self
            k: modelData[0]; w: modelData[3]; h: modelData[4]; def: [modelData[5], modelData[6], [1, 1], [1, 1], [4, 2]]
            x: cc.gx + modelData[1] * (cc.cw + 10); y: modelData[2] * (cc.ch + 10)
            width: modelData[3] * (cc.cw + 10) - 10; height: modelData[4] * (cc.ch + 10) - 10
            opacity: p; scale: 0.9 + 0.1 * p
        }
    }
    // ---------- the columns ----------
    Repeater {
        model: [["volume", "Volume", "volume_up"], ["mic", "Microphone", "mic"], ["bright", "Brightness", "brightness_6"]]
        delegate: CcTile {
            required property var modelData
            required property int index
            readonly property real p: cc.at(5 + index)
            readonly property bool here: modelData[0] !== "bright" || cc.bright >= 0
            cc: self
            k: modelData[0]; w: 1; h: 5; def: [modelData[1], modelData[2], [1, 1], [1, 1], [1, 5]]; live: here
            x: cc.width - cc.sideW + index * 76; y: (1 - p) * 40; width: 66; height: cc.gh
            opacity: p * (here ? 1 : 0.35)
        }
    }
    // ---------- the way out ----------
    property string armed: ""
    Timer { id: disarm; interval: 3000; onTriggered: cc.armed = "" }
    property string up: ""
    Process { running: cc.open; command: ["cut", "-d.", "-f1", "/proc/uptime"]
        stdout: StdioCollector { onStreamFinished: { const m = Math.floor(parseInt(text) / 60), h = Math.floor(m / 60); cc.up = h > 0 ? h + " h " + (m % 60) + " min" : m + " min" } } }
    readonly property string b: "\"$HOME/.local/bin/"
    readonly property var outs: [["lock", "Lock", "lock", b + "rice-power\" lock", false], ["suspend", "Sleep", "bedtime", b + "rice-power\" lock; sleep 0.6; " + b + "rice-sys\" suspend", false], ["logout", "Log out", "logout", b + "logout\"", true],
        ["reboot", "Restart", "restart_alt", b + "rice-sys\" reboot", true], ["poweroff", "Shut down", "power_settings_new", b + "rice-sys\" poweroff", true]]
    Row {
        x: cc.gx; y: cc.height - 76; spacing: 10
        opacity: cc.at(7); transform: Translate { y: (1 - cc.at(7)) * 26 }
        Repeater {
            model: cc.outs
            delegate: Rectangle {
                id: ot
                required property var modelData
                readonly property bool hot: cc.armed === modelData[0]
                readonly property bool red: modelData[0] === "poweroff"
                width: (cc.width - cc.gx - 40) / 5; height: 76
                radius: Look.sq ? 0 : (hot ? 18 : otm.pressed ? 16 : 28); clip: true
                color: hot ? (red ? Look.bad : cc.primary) : (otm.containsMouse ? cc.cardHi : cc.card)
                readonly property color ink: hot ? (red ? (Look.light ? "#ffffff" : "#3b0a0a") : cc.inkPrimary) : (red ? Look.bad : cc.fg)
                Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                Column { anchors.centerIn: parent; spacing: 5
                    MIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 23; name: ot.modelData[2]; glyph: ""; color: ot.ink }
                    Text { width: ot.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: ot.hot ? Tr.t("Sure?") : Tr.t(ot.modelData[1]); color: ot.ink; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold } }
                MouseArea { id: otm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const m = ot.modelData
                        if (m[4] && !ot.hot) { cc.armed = m[0]; disarm.restart(); Sfx.play("click"); return }
                        Sfx.play("select"); cc.armed = ""; cc.hide()
                        Quickshell.execDetached(["bash", "-c", "sleep 0.3; " + m[3]])
                    } }
            }
        }
    }
}
