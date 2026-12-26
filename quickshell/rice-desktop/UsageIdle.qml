import Quickshell.Wayland
import QtQuick

// nobody at the computer (Usage.qml): in a file of its own, for a Quickshell that has no IdleMonitor
QtObject {
    readonly property bool away: im.isIdle
    property IdleMonitor im: IdleMonitor { enabled: true; timeout: 180; respectInhibitors: true }
}
