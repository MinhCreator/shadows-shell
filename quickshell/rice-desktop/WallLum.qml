import Quickshell
import Quickshell.Wayland
import QtQuick

// Reads how bright your wallpaper is in each part of the screen (a 64 x 36 grid) and gives it to Look.lumGrid.
// The widgets use it to choose dark text on a light wallpaper and light text on a dark one.
// It lives in a 2 x 2 pixel surface at the very back, takes no input and does nothing between wallpaper changes.
PanelWindow {
    screen: Mon.widgetScreen
    id: wl
    property string path: ""
    property real sw: 1920
    property real sh: 1080

    visible: Look.adapt && path !== ""
    implicitWidth: 2
    implicitHeight: 2
    color: "transparent"
    anchors { left: true; top: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "rice-wallum"
    mask: Region { }

    LumGrid { path: wl.path; sw: wl.sw; sh: wl.sh }
}
