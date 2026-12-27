//@ pragma Env QSG_ATLAS_WIDTH=512
//@ pragma Env QSG_ATLAS_HEIGHT=512
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// V9.2.1: the shell did not start (rice-desktop opens this then): no bar, no launcher, nobody to tell you. A small window with
// nothing in it that could break as well: one file, no fonts or colors of the shell's own. Try again, go back to the version
// you had before, or a terminal with rice-doctor.
ShellRoot {
    id: root
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"
    readonly property bool crash: Quickshell.env("RICE_WHY") === "crash"
    readonly property bool pl: (Quickshell.env("LANG") || "").indexOf("pl") === 0
    function t(en, p) { return pl ? p : en }
    property string now: ""
    property string before: ""
    property string state: ""            // "" | work | bad
    property string line: ""             // what went wrong, from the log

    Process { running: true; command: [root.bin + "rice-update", "back", "list", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); root.now = j.now || ""; root.before = j.before || "" } catch (e) { } } } }
    Process { running: true
        command: ["bash", "-c", "tail -n 80 \"$HOME/.cache/rice/desktop.log\" 2>/dev/null | sed 's/\\x1b\\[[0-9;]*m//g' | grep -E 'caused by|ERROR' | grep -v 'Failed to load configuration' | tail -1 | sed 's/^ *ERROR[: ]*//; s/^ *//' | cut -c1-180"]
        stdout: StdioCollector { onStreamFinished: root.line = text.trim() } }
    // the shell is up: this window is not needed any more
    function look(ok) { if (ok) Qt.quit(); else root.state = "bad" }
    // is it there? Asked here and not of rice-desktop: after going back that one is the older version's, which may not know
    readonly property string there: "for i in $(seq 60); do \"$HOME/.local/bin/rice-desktop\" status >/dev/null 2>&1 && awk '/^--- .* the shell starts/ { ok = 0 } /Configuration Loaded/ { ok = 1 } END { exit !ok }' \"$HOME/.cache/rice/desktop.log\" && exit 0; sleep 0.5; done; exit 1"
    Process { id: again; command: ["bash", "-c", "\"$HOME/.local/bin/rice-desktop\" restart; sleep 1; " + root.there]; onExited: function(c) { root.look(c === 0) } }
    Process { id: backP; command: ["bash", "-c", "\"$HOME/.local/bin/rice-update\" back --yes >\"$HOME/.cache/rice/back.log\" 2>&1 || exit 1; \"$HOME/.local/bin/rice-desktop\" status >/dev/null || \"$HOME/.local/bin/rice-desktop\" restart; sleep 1; " + root.there]
        onExited: function(c) { root.look(c === 0) } }

    PanelWindow {
        id: win
        color: "transparent"
        implicitWidth: 640; implicitHeight: card.height + 40
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "rice-rescue"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        Rectangle {
            id: card
            anchors.centerIn: parent
            width: 600; height: col.implicitHeight + 52
            radius: 28; color: "#1b1c21"; border.width: 1; border.color: "#33353d"
            opacity: 0; scale: 0.96
            Component.onCompleted: { opacity = 1; scale = 1 }
            Behavior on opacity { NumberAnimation { duration: 260 } }
            Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
            Column {
                id: col
                x: 28; y: 26; width: parent.width - 56; spacing: 12
                Text { width: parent.width; wrapMode: Text.WordWrap; color: "#f3f2f5"; font.pixelSize: 22; font.weight: Font.DemiBold
                    text: root.crash ? root.t("The shell keeps crashing", "Shell ciągle się wywala") : root.t("The shell did not start", "Shell się nie uruchomił") }
                Text { width: parent.width; wrapMode: Text.WordWrap; color: "#b6b6c0"; font.pixelSize: 14; lineHeight: 1.15
                    text: root.state === "work" ? root.t("Working on it ...", "Już się robi ...")
                        : root.state === "bad" ? root.t("That did not help. Go back to the version before, or open a terminal: rice-doctor says what is wrong.", "To nie pomogło. Wróć do poprzedniej wersji albo otwórz terminal: rice-doctor powie, co jest nie tak.")
                        : root.t("Your windows and files are fine, only the bar and the launcher are missing. Your settings stay whatever you choose.", "Twoje okna i pliki są całe, brakuje tylko paska i launchera. Ustawienia zostają, cokolwiek wybierzesz.") }
                Rectangle { visible: root.line !== "" && root.state !== "work"; width: parent.width; height: lt.implicitHeight + 18; radius: 12; color: "#121317"
                    Text { id: lt; x: 12; y: 9; width: parent.width - 24; wrapMode: Text.WrapAnywhere; color: "#e59a8f"; font.pixelSize: 11; font.family: "monospace"; text: root.line } }
                Rectangle { visible: root.state === "work"; width: parent.width; height: 4; radius: 2; color: "#33353d"; clip: true
                    Rectangle { width: parent.width * 0.3; height: 4; radius: 2; color: "#a9b7ff"
                        SequentialAnimation on x { running: root.state === "work"; loops: Animation.Infinite
                            NumberAnimation { from: -160; to: 550; duration: 1300; easing.type: Easing.InOutCubic } } } }
                Flow {
                    width: parent.width; spacing: 8; topPadding: 6
                    visible: root.state !== "work"
                    component B: Rectangle {
                        id: b
                        property string text: ""
                        property bool main: false
                        signal hit()
                        width: bt.implicitWidth + 36; height: 42; radius: ma.pressed ? 12 : 21
                        color: main ? (ma.containsMouse ? "#c1cbff" : "#a9b7ff") : (ma.containsMouse ? "#383a44" : "#2a2c34")
                        Behavior on radius { NumberAnimation { duration: 160 } }
                        Text { id: bt; anchors.centerIn: parent; text: b.text; color: b.main ? "#14161f" : "#f3f2f5"; font.pixelSize: 13; font.weight: Font.DemiBold }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.hit() }
                    }
                    B { visible: root.before !== ""; main: true; text: root.t("Go back to V", "Wróć do V") + root.before; onHit: { root.state = "work"; backP.running = true } }
                    B { main: root.before === ""; text: root.t("Try again", "Spróbuj jeszcze raz"); onHit: { root.state = "work"; again.running = true } }
                    B { text: root.t("Terminal", "Terminal"); onHit: Quickshell.execDetached(["bash", "-c", "t=\"$HOME/.local/bin/rice-term\"; [ -x \"$t\" ] || t=\"${TERMINAL:-kitty}\"; exec \"$t\" -e bash -c '\"$HOME/.local/bin/rice-doctor\"; exec \"${SHELL:-bash}\"'"]) }
                    B { text: root.t("Close", "Zamknij"); onHit: Qt.quit() }
                }
            }
        }
    }
}
