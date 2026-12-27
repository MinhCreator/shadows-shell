import QtQuick
import QtQuick.Shapes

// V8.10: a soft inward corner: where a card meets the bar it grows out of, and under the ends of the Flow bar. It is the
// corner between two edges that meet at (0, 0); turn: 0 top left, 1 top right, 2 bottom right, 3 bottom left.
Item {
    id: e
    property color fill: "#141414"
    property real r: 20
    property int turn: 0
    width: r; height: r
    visible: r > 0.5 && !Look.sq
    // the circle that is cut out of it (NiriBlur.qml: the blur has the same shape)
    readonly property Item ball: Item { parent: e; width: 2 * e.r; height: width; x: e.turn === 0 || e.turn === 3 ? 0 : -e.r; y: e.turn < 2 ? 0 : -e.r }
    Shape {
        width: e.r; height: e.r
        rotation: e.turn * 90
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1; strokeColor: "transparent"; fillColor: e.fill
            startX: 0; startY: 0
            PathLine { x: e.r; y: 0 }
            PathArc { x: 0; y: e.r; radiusX: e.r; radiusY: e.r; direction: PathArc.Counterclockwise }
            PathLine { x: 0; y: 0 }
        }
    }
}
