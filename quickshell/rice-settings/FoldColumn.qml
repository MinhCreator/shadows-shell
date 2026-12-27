import QtQuick

// V9.2.7: a column whose sections can be folded (SectionTitle.qml): what stands under one glides when it folds or opens.
Column {
    id: fc
    property string foldId: ""
    readonly property bool foldable: foldId !== ""
    property bool folding: false
    function fold() { folding = true; foldT.restart() }
    property Timer foldT: Timer { interval: 420; onTriggered: fc.folding = false }
    property Transition glide: Transition { NumberAnimation { property: "y"; duration: M3.d(340); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
    move: folding ? glide : null
    spacing: 10
}
