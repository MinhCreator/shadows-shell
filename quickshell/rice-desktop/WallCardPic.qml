import QtQuick

// A picture on a card of the wallpaper picker: cropped to fill it, with round corners, in one go (wallcard.frag).
ShaderEffect {
    id: cp
    property alias file: im.source
    property alias readW: im.sourceSize.width
    property alias readH: im.sourceSize.height
    readonly property bool ready: im.status === Image.Ready
    property real rad: 22
    property real dim: 0
    property color base: "transparent"
    property real show: ready ? 1 : 0
    Behavior on show { NumberAnimation { duration: 180 } }
    readonly property size size: Qt.size(width, height)
    readonly property point sc: {
        const a = im.implicitWidth / Math.max(1, im.implicitHeight), c = width / Math.max(1, height)
        return !ready ? Qt.point(1, 1) : a > c ? Qt.point(c / a, 1) : Qt.point(1, a / c)
    }
    property var source: im
    fragmentShader: Qt.resolvedUrl("wallcard.frag.qsb")
    Image { id: im; visible: false; asynchronous: true; cache: true }
}
