import QtQuick

// Scrollable page body: put rows inside, they stack in a Column.
// V9.2.7: the card on top of the page (PageHero.qml) stands at its beginning and scrolls away with it: the page leaves room for it
// (`head`) and tells the window how far it is scrolled. Its sections can be folded (SectionTitle.qml).
Item {
    id: ps
    default property alias content: col.data
    property alias column: col
    property alias body: flick
    property alias wheel: flickWheel
    property real side: 14
    property real tail: 24
    property alias spacing: col.spacing
    // the page this is (PageSlot.qml); a list inside another page has none of its own
    property var slot: null
    readonly property real head: slot ? slot.head : 0
    function meet() {
        if (slot) return
        let p = ps.parent
        while (p && !(p.isPageSlot === true)) p = p.parent
        if (p && !p.scroller) { slot = p; p.scroller = flick }
    }
    onParentChanged: meet()
    Component.onCompleted: { meet(); if (!slot) Qt.callLater(meet) }
    Component.onDestruction: if (slot && slot.scroller === flick) slot.scroller = null

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.leftMargin: ps.side; anchors.rightMargin: ps.side
        contentWidth: width
        contentHeight: col.y + col.implicitHeight + ps.tail
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Behavior on contentY {
            enabled: !flick.dragging && !flick.flicking && !flickWheel.active
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
        WheelScroll { id: flickWheel; flick: flick }

        FoldColumn {
            id: col
            y: ps.head
            width: flick.width
            foldId: ps.slot ? String(ps.slot.idx) : ""
        }
    }
}
