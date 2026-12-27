import QtQuick

// V9.2.5: big quiet shapes that float behind the head of an app (like the ones in Settings). They only move while `on`.
Item {
    id: f
    property bool on: true
    clip: true
    Repeater {
        model: [{ k: "clover8", x: 0.46, y: 0.12, s: 120, d: 17, c: 0 }, { k: "square", x: 0.62, y: 0.7, s: 74, d: 13, c: 1 },
                { k: "circle", x: 0.86, y: 0.2, s: 96, d: 15, c: 2 }, { k: "cookie7", x: 0.32, y: 0.86, s: 88, d: 19, c: 2 }, { k: "diamond", x: 0.98, y: 0.86, s: 110, d: 21, c: 0 }]
        Shape {
            id: s
            required property var modelData
            required property int index
            kind: modelData.k
            width: modelData.s; height: modelData.s
            property real p: 0
            // (never into a round corner: the clip is a plain box)
            x: Math.max(44, Math.min(f.width - width - 44, f.width * modelData.x - width / 2)) + Math.sin(p) * 14
            y: f.height * modelData.y - height / 2 + Math.cos(p * 2 + index) * 9
            rotation: p * 180 / Math.PI * (index % 2 ? -1 : 1) + index * 30
            color: [Theme.primary, Theme.tertiary, Theme.secondary][modelData.c]
            opacity: 0.13
            NumberAnimation on p { from: 0; to: Math.PI * 2; duration: s.modelData.d * 1000 * 3; loops: Animation.Infinite; running: true; paused: !f.on }
        }
    }
}
