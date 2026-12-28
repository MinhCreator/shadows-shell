import Quickshell
import Quickshell.Wayland
import QtQuick

// The sky (Sky.qml) on your other screens: a window over their wallpaper that lets every click through. On the main one it is
// drawn in a window that is there anyway (DeskMenu.qml). Hidden while windows are on that screen.
Variants {
    model: Walls.sky !== "" ? Mon.others : []
    PanelWindow {
        id: w
        required property var modelData
        screen: modelData
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        // where the widgets live on a screen that is not the shell's, it has to be under them for sure (made later, it would lie
        // on top of them in the same layer)
        WlrLayershell.layer: modelData === Mon.widgetScreen ? WlrLayer.Background : WlrLayer.Bottom
        WlrLayershell.namespace: "rice-sky"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region { }
        readonly property bool free: !Wm.taken(modelData.name)
        Sky {
            anchors.fill: parent
            kind: Walls.sky || "stars"; amount: Walls.amount; glow: Look.accent; light: Look.eco; dpr: Math.max(1, w.modelData.devicePixelRatio || 1)
            opacity: w.free ? 1 : 0; visible: opacity > 0.01; running: w.free
            Behavior on opacity { NumberAnimation { duration: 500 } }
        }
    }
}
