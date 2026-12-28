pragma Singleton
import QtQuick

// V9.6.1: what the atom on the bar lives from: how busy the processor is (Stats.qml, a look every two seconds) and the beat of the
// music (the visualizer's sound, only while something plays). Nothing of it runs while no atom shows (AtomHold.qml).
Item {
    id: al
    property int users: 0
    readonly property real load: users > 0 ? Math.max(0, Math.min(1, ((Stats.st.cpu || 0) - 4) / 90)) : 0
    property real beat: 0
    property real base: 0
    StatsHold { on: al.users > 0 }
    CavaUser { active: al.users > 0 && Player.playing }
    Connections { target: CavaFeed; enabled: al.users > 0
        function onFrame() {
            // the low notes, against what they were a moment ago: a drum is a jump, a loud song is not a beat all the time
            const b = CavaFeed.bands; let s = 0
            const n = Math.max(1, Math.min(8, b.length)); for (let i = 0; i < n; i++) s += b[i] || 0
            const v = s / n / 100
            const hit = Math.max(0, v - al.base) * 2.6
            al.base += (v - al.base) * 0.12
            al.beat = Math.max(Math.min(1, hit), al.beat * 0.80)
        }
    }
    Connections { target: Player; function onPlayingChanged() { if (!Player.playing) offA.restart() } }
    NumberAnimation { id: offA; target: al; property: "beat"; to: 0; duration: 500 }
}
