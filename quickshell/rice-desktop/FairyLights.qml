import QtQuick

// A string of lights that hangs from its top edge, from one end to the other (Fest.qml). Pictures only (xmas/*.svg): the wire with the
// bulbs dark, and every second bulb lit in two more that take turns, so it costs three pictures and no drawing.
// `up`: the string lies on an edge below it (a bar at the bottom).
Item {
    id: ga
    property bool up: false
    property string bulbs: Fest.bulbs
    property bool still: Fest.lights !== "twinkle" || Fest.calm
    property real step: 120                    // about as wide as one swag
    readonly property int n: Math.max(1, Math.round(width / step))
    readonly property real one: width / n
    height: 34
    transform: Scale { origin.y: ga.height / 2; yScale: ga.up ? -1 : 1 }
    onVisibleChanged: count()
    property bool counted: false
    function count() { if (visible === counted) return; counted = visible; Fest.seen += visible ? 1 : -1 }
    Component.onCompleted: count()
    Component.onDestruction: if (counted) Fest.seen--
    component Pics: Item {
        id: pi
        property string part: ""
        anchors.fill: parent
        Repeater {
            model: ga.n
            delegate: Image { required property int index; x: index * ga.one; width: ga.one; height: ga.height
                source: Fest.art("lights-" + ga.bulbs + pi.part + ".svg"); sourceSize: Qt.size(240, 68); smooth: true; mipmap: true }
        }
    }
    Pics { }
    Pics { part: "-a"; opacity: ga.still || Fest.lit === 0 ? 1 : 0.12; Behavior on opacity { NumberAnimation { duration: 460; easing.type: Easing.InOutSine } } }
    Pics { part: "-b"; opacity: ga.still || Fest.lit === 1 ? 1 : 0.12; Behavior on opacity { NumberAnimation { duration: 460; easing.type: Easing.InOutSine } } }
}
