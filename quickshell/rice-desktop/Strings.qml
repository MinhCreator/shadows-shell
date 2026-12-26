import QtQuick

// V9.1.7: the visualizer of the shell: four strings that the music plucks (strings.frag), on the bar (BarViz.qml) and on the
// desktop (VizWidget.qml). take(bands) feeds it one cava frame (CavaFeed.bands: 64 levels 0..100).
Item {
    id: st
    property color c1: "#9ec9bd"
    property color c2: c1
    property real thick: 2
    property real fillA: 0.16
    property real gain: 1
    // four parts of the music: they rise at once and fall softly
    property var lv: [0, 0, 0, 0]
    property real ph: 0
    property real loud: 0.35                      // the loudest of the last seconds: quiet music swings them too
    property bool quiet: true
    function reset() { lv = [0, 0, 0, 0]; quiet = true }
    function take(b) {
        if (!b || b.length < 32) return
        const cut = [0, 5, 14, 30, 50], q = []
        let most = 0
        for (let i = 0; i < 4; i++) {
            let s = 0, m = 0
            for (let j = cut[i]; j < cut[i + 1]; j++) { s += b[j]; if (b[j] > m) m = b[j] }
            const v = (0.5 * s / (cut[i + 1] - cut[i]) + 0.5 * m) / 100
            q.push(v); if (v > most) most = v
        }
        loud = Math.max(0.3, most, loud * 0.994)
        let any = 0
        const o = []
        for (let i = 0; i < 4; i++) {
            const t = Math.min(1, Math.pow(q[i] / loud, 0.85) * gain * (1 + 0.12 * i)), a = lv[i]
            const v = t > a ? a + (t - a) * 0.55 : a * 0.86 + t * 0.14
            o.push(v < 0.002 ? 0 : v); if (v > any) any = v
        }
        // a pause in the song: nothing moves, so nothing is drawn
        if (any < 0.004 && quiet) return
        quiet = any < 0.004
        ph = (ph + 0.07 + 0.2 * Math.min(1, any)) % 6283.2
        lv = o
    }
    ShaderEffect {
        anchors.fill: parent
        readonly property real dpr: Screen.devicePixelRatio || 1
        property real ph: st.ph
        property vector2d res: Qt.vector2d(Math.max(1, width * dpr), Math.max(1, height * dpr))
        property vector4d lv: Qt.vector4d(st.lv[0], st.lv[1], st.lv[2], st.lv[3])
        property color ca: st.c1
        property color cb: st.c2
        property real thick: st.thick * dpr
        property real fill: st.fillA
        readonly property bool small: height < 60
        property real many: small ? 1 : 1 + Math.min(1, width / Math.max(1, height) / 16)
        property real ends: small ? 0.7 : 1.3
        property real shine: small ? 0.16 : 0.34
        fragmentShader: "strings.frag.qsb"
    }
}
