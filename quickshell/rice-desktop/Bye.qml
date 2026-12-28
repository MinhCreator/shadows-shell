import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// V9.6.1: you shut down, restart or log out: a black hole pulls the desktop in (hole.frag), on every screen, and rice-moments, which
// rice-sys and logout wait for, goes on when it is dark. If the computer stays on after all (a program refused, a password is asked),
// the desktop is back after a few seconds, or at the first click. "TIME KIND ID" in ~/.cache/rice/bye; KIND "try": only a look.
Scope {
    id: by
    property bool open: false
    property string kind: ""
    property string num: ""
    property real t: 0
    property real back: 0                     // 1: the desktop is there again
    property bool dark: false                 // it is done
    property int ready: 0
    Trigger { name: "bye"; fresh: true
        onFired: function(o) {
            const w = o.split(/\s+/)
            if (w.length < 3 || by.open && !by.dark) return
            by.kind = w[1]; by.num = w[2]; by.t = 0; by.back = 0; by.dark = false; by.ready = 0
            by.say("")
            // gaming mode, no effects: right away
            if (Look.flat) { by.say(" done"); return }
            by.open = true; late.restart(); give.stop()
        } }
    FileView { id: ack; path: Quickshell.env("HOME") + "/.cache/rice/bye-ack"; printErrors: false; atomicWrites: false }
    function say(x) { if (kind !== "try") ack.setText(num + x + "\n") }
    // (a screen that gives no picture of itself: only the dark comes there)
    Timer { id: late; interval: 900; onTriggered: by.go() }
    function got() { ready++; if (ready >= Quickshell.screens.length) go() }
    function go() { if (run.running || dark || !open) return; late.stop(); Look.hush(2400); run.start() }
    NumberAnimation { id: run; target: by; property: "t"; from: 0; to: 1; duration: 2300; easing.type: Easing.Linear
        onFinished: { by.dark = true; by.say(" done"); give.interval = by.kind === "try" ? 350 : 9000; give.restart() } }
    Timer { id: give; onTriggered: backA.restart() }
    NumberAnimation { id: backA; target: by; property: "back"; from: 0; to: 1; duration: 620; easing.type: Easing.InOutCubic; onFinished: { by.open = false; by.t = 0; by.dark = false } }

    Variants {
        model: by.open ? Quickshell.screens : []
        PanelWindow {
            id: w
            required property var modelData
            screen: modelData
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "rice-bye"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            // the picture of this screen (grim, as in the screenshot tool), taken while this window still shows nothing
            readonly property string file: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/rice-bye-" + modelData.name + ".ppm"
            readonly property bool has: pic.status === Image.Ready
            property bool told: false
            function tell() { if (!told) { told = true; Qt.callLater(by.got) } }
            Process { running: true; command: ["grim", "-l", "0", "-t", "ppm", "-o", w.modelData.name, w.file]
                onExited: function(code) { if (code === 0) pic.source = "file://" + w.file; else w.tell() } }
            Component.onDestruction: Quickshell.execDetached(["rm", "-f", file])
            Image { id: pic; visible: false; asynchronous: true; cache: false; onStatusChanged: if (status === Image.Ready || status === Image.Error) w.tell() }
            MouseArea { anchors.fill: parent; cursorShape: run.running ? Qt.BlankCursor : Qt.ArrowCursor; onClicked: if (by.dark) backA.restart() }
            ShaderEffect {
                anchors.fill: parent
                visible: run.running || by.dark
                opacity: 1 - by.back
                fragmentShader: Qt.resolvedUrl("hole.frag.qsb")
                property var source: pic
                property real t: by.t
                property real asp: width / Math.max(1, height)
                property real pic: w.has ? 1 : 0
                property color glow: Look.accentHi
            }
        }
    }
}
