import QtQuick

// What moves over your wallpaper: shooting stars, rain, a storm, snow, petals, fireflies (Settings > Wallpaper), and the stars
// behind Settings. One picture that the graphics card works out from the time (sky.frag): no pictures in memory and nothing
// for the processor to do. It is only made while it is on, and only runs while somebody can see it.
Item {
    id: sk
    property string kind: "stars"
    property real amount: 0.6                 // 0 .. 1
    property bool running: true
    property real flow: 1                     // how fast the time goes
    property bool light: false                // on battery: about 22 pictures a second
    property color glow: "#a8c7fa"            // your theme's color
    property bool low: false                  // stars: also low on the picture (over a wallpaper they fade above the ground)
    property real fall: 1                     // stars: the shooting ones
    property real dpr: 1
    property real near: 1                     // less: a piece of the picture, larger (small previews)
    // the time starts again before the numbers get too big to be exact; it is dark for a moment then
    property real t: 40 + Math.random() * 300
    readonly property real end: 1500
    function step(s) { t = t > end ? 20 : t + Math.min(0.07, s) * flow }
    readonly property bool going: running && visible && width > 0
    FrameAnimation { running: sk.going && !sk.light; onTriggered: sk.step(frameTime) }
    Timer { interval: 45; repeat: true; running: sk.going && sk.light; onTriggered: sk.step(0.045) }

    // drawn no larger than this many lines (a 4K screen has four times the pixels, and nobody sees it in rain); the glowing
    // ones are soft anyway: at half the size
    readonly property real lines: Math.max(1, Math.round(Math.min(height * dpr * (kind === "fireflies" ? 0.5 : 1), kind === "fireflies" ? 640 : 1440)))
    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("sky.frag.qsb")
        opacity: Math.min(1, Math.max(0, (sk.t - 20) / 1.2), Math.max(0, (sk.end - sk.t) / 1.2))
        layer.enabled: sk.lines < Math.round(sk.height * sk.dpr)
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(1, Math.round(sk.lines * asp)), sk.lines)
        property real t: sk.t
        property real style: ({ stars: 0, rain: 1, storm: 2, snow: 3, petals: 4, fireflies: 5 })[sk.kind] || 0
        property real asp: sk.width / Math.max(1, sk.height)
        property real px: sk.near / sk.lines
        property real amount: sk.amount
        property real low: sk.low ? 1 : 0
        property point look: Qt.point(0, 0)
        property color glow: sk.glow
        property real fall: sk.fall
        property real near: sk.near
    }
}
