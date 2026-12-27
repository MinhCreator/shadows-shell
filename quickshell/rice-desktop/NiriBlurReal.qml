import Quickshell
import Quickshell.Wayland
import QtQuick

// The part of NiriBlur.qml that needs a Quickshell with BackgroundEffect and round regions (0.3 and newer). It is a file of
// its own, so an older Quickshell simply has no blur here.
// Each part is a Region bound to the item itself: Quickshell reads where the item is when the frame is about to be drawn, so
// the blur is never behind an animation. `poke` says that something moved.
QtObject {
    id: real
    property var win: null
    property var pool: []
    readonly property Region whole: Region { }
    readonly property Component one: Component {
        Region {
            id: rg
            property Item src: null
            property Item hole: null               // a soft inward corner (Ear.qml): the circle that is left out of it
            item: src
            Region { item: rg.hole; shape: RegionShape.Ellipse; intersection: Intersection.Subtract }
        }
    }
    function grow(n) {
        if (pool.length >= n) return
        const l = pool.slice()
        while (l.length < n) l.push(one.createObject(real))
        pool = l
        whole.regions = l
    }
    // part i: the item (null: nothing), its circle, and how round its corners are
    function put(i, item, hole, tl, tr, bl, br) {
        const r = pool[i]
        if (r.src !== item) r.src = item
        if (r.hole !== hole) r.hole = hole
        if (r.topLeftRadius !== tl) r.topLeftRadius = tl
        if (r.topRightRadius !== tr) r.topRightRadius = tr
        if (r.bottomLeftRadius !== bl) r.bottomLeftRadius = bl
        if (r.bottomRightRadius !== br) r.bottomRightRadius = br
    }
    function poke() { whole.changed() }
    function tell() { if (win) win.BackgroundEffect.blurRegion = whole }
    function clear() { if (win) win.BackgroundEffect.blurRegion = null }
}
