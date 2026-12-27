import QtQuick

// V9.2.2: shapes that float over a card: rings, squares, discs and your own shape. Each one goes its own slow way and turns a little;
// they shy away from the pointer, and a click sends them all for a spin. Thirty steps a second are plenty for something this slow,
// and nothing runs while the card is not on the screen.
Item {
    id: dr
    property color color: Look.accentHi
    property bool running: visible
    property real strong: 1                    // how clearly they show
    property real from: 0.3                    // where they may be: a part of the width
    property int seed: 0                       // another card, another arrangement
    property int count: 7
    property real base: height                 // how big they are goes by this (a tall card sets it lower)
    anchors.fill: parent
    property real t: 20 + seed * 3.7
    property real push: 0
    function kick() { pushA.restart() }
    NumberAnimation { id: pushA; target: dr; property: "push"; from: 1; to: 0; duration: 2400; easing.type: Easing.OutCubic }
    Timer { interval: 33; repeat: true; running: dr.running && dr.visible && !Look.sq && !Look.eco; onTriggered: dr.t += 0.033 * (1 + 7 * dr.push) }
    TapHandler { onTapped: dr.kick() }
    HoverHandler { id: hv }
    function rnd(i, k) { const v = Math.sin((i + 1) * 12.9898 + (k + 1) * 78.233 + dr.seed * 37.719) * 43758.5453; return v - Math.floor(v) }

    Repeater {
        model: Look.sq ? 0 : dr.count
        delegate: Item {
            id: fl
            required property int index
            readonly property string kind: ["ring", "square", "shape", "disc", "square", "ring", "shape", "disc", "square"][index % 9]
            // the first ones are big and faint, the last ones small and clear
            readonly property real r: Math.max(9, dr.base * [0.5, 0.33, 0.24, 0.12, 0.13, 0.17, 0.1, 0.07, 0.08][index % 9] * (0.85 + 0.3 * dr.rnd(index, 1)))
            readonly property real wide: dr.width * (1 - dr.from)
            // spread evenly along the card, so they never end up in one heap
            readonly property real bx: dr.width * dr.from + wide * (((index * 0.618 + dr.rnd(0, 2)) % 1) * 0.94 + 0.04)
            readonly property real by: dr.height * (0.12 + 0.76 * dr.rnd(index, 3))
            readonly property real w1: 0.11 + 0.1 * dr.rnd(index, 4)
            readonly property real w2: 0.13 + 0.12 * dr.rnd(index, 5)
            readonly property real cx: bx + dr.base * 0.34 * Math.sin(dr.t * w1 + index * 2.1)
            readonly property real cy: by + dr.base * 0.2 * Math.sin(dr.t * w2 + index * 1.3)
            // away from the pointer
            readonly property real dx: cx - hv.point.position.x
            readonly property real dy: cy - hv.point.position.y
            readonly property real far: Math.max(1, Math.hypot(dx, dy))
            readonly property real shy: hv.hovered ? Math.max(0, 1 - far / (r + 70)) * 46 : 0
            property real ox: shy * dx / far
            property real oy: shy * dy / far
            Behavior on ox { SpringAnimation { spring: 1.6; damping: 0.22; epsilon: 0.3 } }
            Behavior on oy { SpringAnimation { spring: 1.6; damping: 0.22; epsilon: 0.3 } }
            x: cx + ox - r; y: cy + oy - r
            width: 2 * r; height: 2 * r
            rotation: dr.t * (index % 2 ? 7 : -5) * (0.7 + dr.rnd(index, 6)) + index * 40
            opacity: dr.strong * [0.13, 0.13, 0.17, 0.3, 0.2, 0.2, 0.3, 0.36, 0.26][index % 9]
            Rectangle { visible: fl.kind === "ring"; anchors.fill: parent; radius: width / 2; color: "transparent"; border.width: Math.max(3, fl.r * 0.36); border.color: dr.color; antialiasing: true }
            Rectangle { visible: fl.kind === "disc"; anchors.fill: parent; radius: width / 2; color: dr.color; antialiasing: true }
            Rectangle { visible: fl.kind === "square"; anchors.centerIn: parent; width: fl.r * 1.62; height: width; radius: width * 0.27; color: dr.color; antialiasing: true }
            Blob { visible: fl.kind === "shape"; anchors.fill: parent; kind: Look.shape; color: dr.color }
        }
    }
}
