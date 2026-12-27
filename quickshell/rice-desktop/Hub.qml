import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Shapes

// V9.2.4: one big panel in the middle of the screen. Its first side is the controls (V9.2.6; SUPER + A, HubControls.qml). Then the day
// (SUPER + ALT + D; rice-dashboard day): the time,
// how much of the day and the year is gone, a month you can turn, the holidays that come and the weather. The other side is the Shadow
// Monitor: what the computer does, over the last two minutes, and what takes the most. Tab turns it over, Esc closes it.
PanelWindow {
    id: hub
    screen: Mon.screen
    property bool open: false
    property int side: 0                       // 0 the controls, 1 the day, 2 the monitor
    property var nf: null                      // the notifications (Do Not Disturb)
    property real t: 0
    Behavior on t { NumberAnimation { duration: Look.ms(hub.open ? 460 : 220); easing.type: hub.open ? Easing.OutBack : Easing.InCubic; easing.overshoot: 0.7 * Look.give } }
    onOpenChanged: { t = open ? 1 : 0; if (open) { off = 0; now = new Date(); if (!wxP.running) wxP.running = true; keysI.forceActiveFocus() } }
    NPal { id: pal; theme: "shell"; alpha: Look.panel; cardAlpha: Look.tiles }
    readonly property var colors: pal
    Trigger {
        name: "hub-open"; fresh: true
        onFired: function(o) {
            const s = Math.max(0, ["controls", "day", "monitor"].indexOf(o.split(/\s+/)[1]))
            if (hub.open && hub.side === s) { hub.open = false; return }
            hub.side = s; hub.open = true; Sfx.play("click")
        }
    }
    property date now: new Date()
    Timer { interval: 1000; repeat: true; running: hub.open; onTriggered: hub.now = new Date() }
    visible: open || t > 0.01
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-hub"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    NiriBlur { win: hub; items: [card]; radius: Look.sq ? 0 : 38; on: hub.open && hub.t > 0.97 }
    StatsHold { on: hub.open && hub.side === 2 }

    // ---------- the day ----------
    property int off: 0
    readonly property date shown: new Date(now.getFullYear(), now.getMonth() + off, 1)
    readonly property var hol: Holi.of(shown.getFullYear())
    function same(a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate() }
    function holOn(d) { for (const h of hol) if (same(h[0], d)) return h; return null }
    function yday(d) { return Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(d.getFullYear(), 0, 0)) / 86400000) }
    readonly property int ylen: yday(new Date(now.getFullYear(), 11, 31))
    readonly property int soFar: now.getHours() * 60 + now.getMinutes()
    function hm(d) { return Qt.formatTime(d, "HH:mm") }
    readonly property string hello: { const h = now.getHours(); return h < 5 ? Tr.t("Good night") : h < 12 ? Tr.t("Good morning") : h < 18 ? Tr.t("Good afternoon") : Tr.t("Good evening") }
    // the next three holidays
    readonly property var coming: {
        const t0 = new Date(now.getFullYear(), now.getMonth(), now.getDate()), l = Holi.of(now.getFullYear()).concat(Holi.of(now.getFullYear() + 1))
        return l.filter(h => h[0] >= t0).sort((a, b) => a[0] - b[0]).slice(0, 3).map(h => ({ d: h[0], n: h[1], free: h[2], left: Math.round((h[0] - t0) / 86400000) }))
    }
    property var wx: null
    Process { id: wxP; command: [Quickshell.env("HOME") + "/.local/bin/rice-weather", "json"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text.trim().split("\n").pop()); if (j && j.temp !== undefined) hub.wx = j } catch (e) { } } } }
    function nightAt(h) { return h < 6 || h >= 20 }

    // ---------- the monitor ----------
    readonly property var st: Stats.st
    property var procs: []
    property int sure: 0
    Timer { id: calmT; interval: 2500; onTriggered: hub.sure = 0 }
    Timer { interval: 2500; repeat: true; triggeredOnStart: true; running: hub.open && hub.side === 2; onTriggered: if (!ps.running) ps.running = true }
    Process {
        id: ps
        command: ["bash", "-c", "ps -eo pid=,pcpu=,rss=,comm= --sort=-pcpu | awk '{n=$4; for(i=5;i<=NF;i++) n=n\" \"$i; if(n==\"ps\"||n==\"awk\") next; if(!(n in c)){o[++k]=n; p[n]=$1} c[n]+=$2; m[n]+=$3} END{for(i=1;i<=k;i++) printf \"%d\\t%.1f\\t%d\\t%s\\n\",p[o[i]],c[o[i]],m[o[i]],o[i]}' | sort -t$'\\t' -k2 -nr | head -7; nproc"]
        stdout: StdioCollector { onStreamFinished: {
            const l = text.trim().split("\n"), cores = Math.max(1, Number(l.pop()) || 1)
            hub.procs = l.map(x => { const f = x.split("\t"); return { pid: Number(f[0]), cpu: Number(f[1]) / cores, mb: Number(f[2]) / 1024, n: f[3] || "?" } })
        } }
    }
    function gb(v) { return v >= 100 ? Math.round(v) : Number(v || 0).toFixed(1) }
    function sp(b) { b = b || 0; return b >= 1048576 ? (b / 1048576).toFixed(1) + " MB/s" : Math.round(b / 1024) + " kB/s" }

    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, (Look.light ? 0.2 : 0.34) * Math.min(1, hub.t)) }
    MouseArea { anchors.fill: parent; onClicked: hub.open = false }
    Item { id: keysI; focus: true
        Keys.onEscapePressed: hub.open = false
        Keys.onTabPressed: { hub.side = (hub.side + 1) % 3; Sfx.play("select") }
        Keys.onBacktabPressed: { hub.side = (hub.side + 2) % 3; Sfx.play("select") }
        Keys.onLeftPressed: if (hub.side === 1) hub.off--
        Keys.onRightPressed: if (hub.side === 1) hub.off++
        Keys.onPressed: function(e) { if (e.key === Qt.Key_Home) hub.off = 0 } }

    component T1: Text { color: pal.fg; font.family: Fonts.main; font.pixelSize: 13 }
    component Tile: Rectangle { radius: Look.sq ? 0 : 28; color: pal.card; clip: true }
    // (one with something drawn up to its edges: cut to its corners)
    component TileC: ClippingRectangle { radius: Look.sq ? 0 : 28; color: pal.card }
    component RoundBtn: Rectangle { id: rb; property string sym: ""; signal hit(); width: 36; height: 36; radius: Look.sq ? 0 : (rbm.pressed ? 12 : 18); color: rbm.containsMouse ? pal.container : pal.cardHi
        Behavior on radius { NumberAnimation { duration: 150 } } Behavior on color { ColorAnimation { duration: 130 } }
        MIcon { anchors.centerIn: parent; size: 19; name: rb.sym; glyph: ""; color: pal.fg }
        MouseArea { id: rbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); rb.hit() } } }

    Rectangle {
        id: card
        Frame { }
        anchors.centerIn: parent
        width: Math.min(parent.width - 60, 1020); height: Math.min(parent.height - 90, 640)
        radius: Look.sq ? 0 : 38; color: pal.surface; border.width: 1; border.color: pal.line
        opacity: Math.min(1, hub.t * 1.8); scale: 0.93 + 0.07 * hub.t
        transform: Translate { y: (1 - hub.t) * 34 }
        MouseArea { anchors.fill: parent }

        // ---------- the head: hello, and the two sides ----------
        Rectangle {
            id: head
            x: 14; y: 14; width: parent.width - 28; height: 92; radius: Look.sq ? 0 : 28; color: pal.container; clip: true
            Floaty { id: fl; color: pal.primary; running: hub.open; from: 0.3; seed: 5 }
            Connections { target: hub; function onSideChanged() { fl.kick() } }
            Item { id: sig; x: 18; anchors.verticalCenter: parent.verticalCenter; width: 58; height: 58
                Blob { anchors.fill: parent; kind: Look.shape; color: pal.primary; rotation: hub.side * 60; Behavior on rotation { NumberAnimation { duration: 600; easing.type: Easing.OutBack } } }
                MIcon { anchors.centerIn: parent; size: 27; filled: true; name: ["tune", "calendar_month", "monitoring"][hub.side]; glyph: ""; color: pal.inkPrimary } }
            Column { x: 92; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                T1 { text: hub.side < 2 ? hub.hello + ", " + (Quickshell.env("USER") || "").replace(/^./, c => c.toUpperCase()) : "Shadow Monitor"; color: pal.inkContainer; font.pixelSize: 23; font.weight: Font.Bold }
                T1 { text: hub.side === 0 ? hub.hm(hub.now) + (ctl.up !== "" ? "  \u00b7  " + Tr.t("On for %1").replace("%1", ctl.up) : "") + (ctl.hasBatt ? "  \u00b7  " + ctl.battPct + "%" : "") : hub.side === 1 ? Tr.day(hub.now.getDay()) + ", " + hub.now.getDate() + " " + Tr.month(hub.now.getMonth(), true) : Tr.t("The last two minutes of this computer"); color: pal.inkContainer; opacity: 0.8 } }
            Rectangle {
                anchors.right: xb.left; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; width: sw.width + 8; height: 44; radius: Look.sq ? 0 : 22; color: pal.surface
                Rectangle { y: 4; height: 36; radius: Look.sq ? 0 : 18; color: pal.primary; x: 4 + [0, s0.width, s0.width + s1.width][hub.side]; width: [s0, s1, s2][hub.side].width
                    Behavior on x { NumberAnimation { duration: 340; easing.type: Easing.OutBack } } Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } } }
                Row { id: sw; x: 4; y: 4
                    component Side: Item { id: sd; property int nth: 0; property string sym: ""; property string text: ""; width: sdr.implicitWidth + 30; height: 36
                        Row { id: sdr; anchors.centerIn: parent; spacing: 7
                            MIcon { anchors.verticalCenter: parent.verticalCenter; size: 17; name: sd.sym; glyph: ""; color: hub.side === sd.nth ? pal.inkPrimary : pal.fg }
                            T1 { anchors.verticalCenter: parent.verticalCenter; text: sd.text; font.weight: Font.DemiBold; color: hub.side === sd.nth ? pal.inkPrimary : pal.fg } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { hub.side = sd.nth; Sfx.play("select") } } }
                    Side { id: s0; nth: 0; sym: "tune"; text: Tr.t("Controls") }
                    Side { id: s1; nth: 1; sym: "calendar_month"; text: Tr.t("Day") }
                    Side { id: s2; nth: 2; sym: "monitoring"; text: Tr.t("Monitor") }
                }
            }
            RoundBtn { id: xb; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; sym: "close"; onHit: hub.open = false }
        }

        Item {
            id: stage
            x: 14; y: 118; width: parent.width - 28; height: parent.height - 132; clip: true
            property real go: hub.side
            Behavior on go { NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }

            // =============== the controls ===============
            HubControls {
                id: ctl
                pal: hub.colors; nf: hub.nf; sw: hub.width; open: hub.open && hub.side === 0
                onAway: hub.open = false
                x: -stage.go * (width + 14); width: parent.width; height: parent.height; opacity: Math.max(0, 1 - stage.go); visible: opacity > 0.01
            }

            // =============== the day ===============
            Item {
                id: day
                x: (1 - stage.go) * (width + 14); width: parent.width; height: parent.height; opacity: 1 - Math.abs(1 - stage.go); visible: opacity > 0.01
                readonly property real lw: 300
                Tile {
                    width: day.lw; height: 236
                    // the time; the ring round the seconds
                    Text { x: 22; y: 14; text: Qt.formatTime(hub.now, "HH:mm"); color: pal.fg; font.family: Fonts.numbers; font.pixelSize: 76; font.weight: Font.Bold; font.letterSpacing: -2 }
                    T1 { x: 25; y: 106; text: Tr.t("week") + " " + (() => { const t = new Date(hub.now.getFullYear(), hub.now.getMonth(), hub.now.getDate()); t.setDate(t.getDate() + 3 - (t.getDay() + 6) % 7); const w = new Date(t.getFullYear(), 0, 4); return 1 + Math.round(((t - w) / 86400000 - 3 + (w.getDay() + 6) % 7) / 7) })() + "  \u00b7  " + Tr.t("day") + " " + hub.yday(hub.now); color: pal.dim }
                    component Prog: Item { id: pg; property string name: ""; property string val: ""; property real v: 0; width: parent.width - 44; height: 38
                        T1 { text: pg.name; font.weight: Font.Medium } T1 { anchors.right: parent.right; text: pg.val; color: pal.dim }
                        WavyLine { y: 17; width: parent.width; height: 18; value: pg.v; moving: hub.open && hub.side === 1; color: pal.primary; track: pal.track } }
                    Prog { x: 22; y: 138; name: Tr.t("Day"); v: hub.soFar / 1440; val: Math.round(hub.soFar / 14.4) + "%" }
                    Prog { x: 22; y: 184; name: Tr.t("Year"); v: hub.yday(hub.now) / hub.ylen; val: hub.yday(hub.now) + " / " + hub.ylen }
                }
                // what comes
                Tile {
                    y: 248; width: day.lw; height: day.height - y
                    T1 { x: 22; y: 16; text: Tr.t("Coming up"); font.pixelSize: 15; font.weight: Font.Bold }
                    Column { x: 12; y: 46; width: parent.width - 24; spacing: 6
                        Repeater { model: hub.coming
                            delegate: Rectangle { id: cm; required property var modelData; width: parent.width; height: 50; radius: Look.sq ? 0 : 20; color: pal.cardHi
                                Rectangle { x: 7; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 38; radius: Look.sq ? 0 : 14; color: cm.modelData.free ? pal.primary : pal.container
                                    Column { anchors.centerIn: parent; spacing: -3
                                        T1 { anchors.horizontalCenter: parent.horizontalCenter; text: cm.modelData.d.getDate(); font.family: Fonts.numbers; font.pixelSize: 16; font.weight: Font.Bold; color: cm.modelData.free ? pal.inkPrimary : pal.inkContainer }
                                        T1 { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.month(cm.modelData.d.getMonth()).slice(0, 3); font.pixelSize: 10; color: cm.modelData.free ? pal.inkPrimary : pal.inkContainer } } }
                                T1 { x: 58; y: 8; width: parent.width - 70; elide: Text.ElideRight; text: cm.modelData.n; font.weight: Font.DemiBold }
                                T1 { x: 58; y: 26; text: cm.modelData.left === 0 ? Tr.t("Today") : cm.modelData.left === 1 ? Tr.t("Tomorrow") : Tr.t("in %1 days").replace("%1", cm.modelData.left); color: pal.dim; font.pixelSize: 12 } } } }
                }
                // the month
                Tile {
                    id: mon
                    x: day.lw + 12; width: day.width - x; height: 318
                    WheelHandler { onWheel: function(e) { hub.off += e.angleDelta.y < 0 ? 1 : -1 } }
                    T1 { x: 22; y: 17; text: Tr.month(hub.shown.getMonth()) + " " + hub.shown.getFullYear(); font.pixelSize: 19; font.weight: Font.Bold }
                    Row { anchors.right: parent.right; anchors.rightMargin: 14; y: 11; spacing: 6
                        Rectangle { visible: hub.off !== 0; height: 36; width: bt.implicitWidth + 28; radius: Look.sq ? 0 : 18; color: btm.containsMouse ? pal.container : pal.cardHi; T1 { id: bt; anchors.centerIn: parent; text: Tr.t("Back to today") } MouseArea { id: btm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hub.off = 0 } }
                        RoundBtn { sym: "chevron_left"; onHit: hub.off-- } RoundBtn { sym: "chevron_right"; onHit: hub.off++ } }
                    readonly property real cw: (width - 28) / 7
                    Row { x: 14; y: 56; Repeater { model: Tr.week(false); T1 { required property string modelData; required property int index; width: mon.cw; horizontalAlignment: Text.AlignHCenter; text: modelData; color: index === 6 ? pal.primary : pal.dim; font.pixelSize: 12; font.weight: Font.Medium } } }
                    Grid {
                        id: gr
                        x: 14; y: 78; columns: 7
                        readonly property int lead: (hub.shown.getDay() + 6) % 7
                        // a new month comes in from its side
                        transform: Translate { id: grT }
                        property int was: 0
                        Connections { target: hub; function onOffChanged() { grA.from = hub.off > gr.was ? 60 : -60; gr.was = hub.off; grA.restart(); grO.restart() } }
                        NumberAnimation { id: grA; target: grT; property: "x"; to: 0; duration: 360; easing.type: Easing.OutCubic }
                        NumberAnimation { id: grO; target: gr; property: "opacity"; from: 0; to: 1; duration: 300 }
                        Repeater {
                            model: 42
                            delegate: Item {
                                id: dc
                                required property int index
                                readonly property date d: new Date(hub.shown.getFullYear(), hub.shown.getMonth(), index - gr.lead + 1)
                                readonly property bool mine: d.getMonth() === hub.shown.getMonth()
                                readonly property bool today: hub.same(d, hub.now)
                                readonly property var h: hub.holOn(d)
                                width: mon.cw; height: 38
                                Rectangle { anchors.centerIn: parent; width: parent.width - 8; height: 33; radius: Look.sq ? 0 : (dcm.containsMouse ? 11 : 16.5)
                                    color: dc.today ? pal.primary : dc.h && dc.h[2] ? Qt.rgba(Look.bad.r, Look.bad.g, Look.bad.b, 0.16) : dcm.containsMouse ? pal.cardHi : "transparent"
                                    border.width: dc.h && !dc.today ? 1.5 : 0; border.color: dc.h && dc.h[2] ? Look.bad : pal.primary; opacity: dc.mine ? 1 : 0.4
                                    Behavior on radius { NumberAnimation { duration: 180 } } Behavior on color { ColorAnimation { duration: 140 } }
                                    T1 { anchors.centerIn: parent; text: dc.d.getDate(); font.family: Fonts.numbers; font.pixelSize: 14; font.weight: dc.today ? Font.Bold : Font.Medium; color: dc.today ? pal.inkPrimary : dc.h && dc.h[2] ? Look.bad : dc.index % 7 === 6 ? pal.primary : pal.fg } }
                                MouseArea { id: dcm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
                                ToolTipLite { text: dc.h ? dc.h[1] : ""; show: dcm.containsMouse && !!dc.h; pal: pal }
                            }
                        }
                    }
                }
                // the weather
                Tile {
                    x: day.lw + 12; y: 330; width: day.width - x; height: day.height - y
                    WxIcon { x: 24; y: (parent.height - 64) / 2; size: 58; cond: hub.wx ? hub.wx.cond : ""; night: hub.nightAt(hub.now.getHours()); color: pal.primary }
                    Column { x: 98; width: 120; anchors.verticalCenter: parent.verticalCenter; spacing: -1
                        Text { text: hub.wx ? hub.wx.temp + "\u00b0" : "--"; color: pal.fg; font.family: Fonts.numbers; font.pixelSize: 42; font.weight: Font.Bold }
                        T1 { width: parent.width; elide: Text.ElideRight; text: hub.wx ? Tr.wx(hub.wx.cond) : Tr.t("Looking outside..."); font.weight: Font.DemiBold }
                        T1 { width: parent.width; elide: Text.ElideRight; text: hub.wx ? hub.wx.place : ""; color: pal.dim; font.pixelSize: 12 } }
                    Row { id: hrs; x: 228; anchors.verticalCenter: parent.verticalCenter; spacing: 7
                        Repeater { model: hub.wx && hub.wx.hours ? hub.wx.hours.slice(0, 5) : []
                            delegate: Rectangle { id: hr; required property var modelData; required property int index; width: 52; height: 116; radius: Look.sq ? 0 : 26; color: index === 0 ? pal.container : pal.cardHi
                                T1 { anchors.horizontalCenter: parent.horizontalCenter; y: 12; text: (hr.modelData.h < 10 ? "0" : "") + hr.modelData.h + ":00"; font.pixelSize: 11; color: pal.dim }
                                WxIcon { anchors.horizontalCenter: parent.horizontalCenter; y: 34; size: 22; cond: hr.modelData.c; night: hub.nightAt(hr.modelData.h); color: hr.index === 0 ? pal.inkContainer : pal.primary }
                                T1 { anchors.horizontalCenter: parent.horizontalCenter; y: 65; text: hr.modelData.t + "\u00b0"; font.family: Fonts.numbers; font.pixelSize: 15; font.weight: Font.Bold; color: hr.index === 0 ? pal.inkContainer : pal.fg }
                                T1 { visible: hr.modelData.rain > 0; anchors.horizontalCenter: parent.horizontalCenter; y: 89; text: hr.modelData.rain + "%"; font.pixelSize: 11; color: pal.primary } } } }
                    Column { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 9; visible: parent.width > hrs.x + hrs.width + 150
                        Repeater { model: hub.wx && hub.wx.days ? hub.wx.days.slice(0, 4) : []
                            delegate: Row { id: dy; required property var modelData; spacing: 9
                                T1 { width: 26; text: Tr.day(new Date(dy.modelData.d + "T12:00").getDay()).slice(0, 3); font.pixelSize: 12; color: pal.dim }
                                WxIcon { size: 17; cond: dy.modelData.c; night: false; color: pal.primary }
                                T1 { width: 58; horizontalAlignment: Text.AlignRight; text: dy.modelData.hi + "\u00b0 / " + dy.modelData.lo + "\u00b0"; font.family: Fonts.numbers; font.pixelSize: 12; font.weight: Font.DemiBold } } } }
                }
            }

            // =============== the Shadow Monitor ===============
            Item {
                id: mo
                x: (2 - stage.go) * (width + 14); width: parent.width; height: parent.height; opacity: Math.max(0, stage.go - 1); visible: opacity > 0.01
                readonly property var big: {
                    const s = hub.st, l = [{ k: "cpu", n: Tr.t("Processor"), i: "memory", v: s.cpu || 0, d: (s.cores ? s.cores + " " + Tr.t("threads") : "") + (s.temp > 0 ? (s.cores ? "  \u00b7  " : "") + s.temp + "\u00b0C" : ""), hot: s.temp >= 88 },
                        { k: "ram", n: Tr.t("Memory"), i: "sd_card", v: s.ram || 0, d: hub.gb(s.ramu) + " / " + hub.gb(s.ramt) + " GB", hot: s.ram >= 92 }]
                    if (Stats.haveGpu) l.push({ k: "gpu", n: Tr.t("Graphics"), i: "videogame_asset", v: s.gpu || 0, d: s.gtemp > 0 ? s.gtemp + "\u00b0C" : "", hot: s.gtemp >= 88 })
                    return l
                }
                Row {
                    id: bigs
                    width: parent.width; height: 210; spacing: 12
                    Repeater {
                        model: mo.big
                        delegate: TileC {
                            id: bg
                            required property var modelData
                            width: (bigs.width - 12 * (mo.big.length - 1)) / mo.big.length; height: 210
                            readonly property color tone: modelData.hot ? Look.bad : pal.primary
                            // two minutes as a hill: soft line, the ground under it filled
                            Shape {
                                id: hill
                                anchors.fill: parent; anchors.topMargin: 92; preferredRendererType: Shape.CurveRenderer
                                readonly property var pts: { const h = Stats.hist[bg.modelData.k] || [], n = 60, l = []; for (let i = 0; i < n; i++) { const v = h[h.length - n + i]; l.push(Qt.point(width * i / (n - 1), height * (1 - Math.min(100, v || 0) / 100 * 0.94) - 2)) } return l }
                                ShapePath { strokeWidth: -1; fillColor: Qt.rgba(bg.tone.r, bg.tone.g, bg.tone.b, 0.2); PathPolyline { path: [Qt.point(0, hill.height)].concat(hill.pts, [Qt.point(hill.width, hill.height), Qt.point(0, hill.height)]) } }
                                ShapePath { strokeWidth: 2.5; strokeColor: bg.tone; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathPolyline { path: hill.pts } }
                            }
                            Rectangle { x: 18; y: 18; width: 38; height: 38; radius: Look.sq ? 0 : 14; color: pal.container; MIcon { anchors.centerIn: parent; size: 20; name: bg.modelData.i; glyph: ""; color: pal.inkContainer } }
                            T1 { x: 68; y: 18; text: bg.modelData.n; font.pixelSize: 15; font.weight: Font.Bold }
                            T1 { x: 68; y: 38; width: parent.width - 170; elide: Text.ElideRight; text: bg.modelData.d; color: bg.modelData.hot ? Look.bad : pal.dim; font.pixelSize: 12 }
                            Text { anchors.right: parent.right; anchors.rightMargin: 18; y: 10; text: Math.round(bg.modelData.v) + "%"; color: bg.modelData.hot ? Look.bad : pal.fg; font.family: Fonts.numbers; font.pixelSize: 38; font.weight: Font.Bold }
                        }
                    }
                }
                // the disk, the swap and the net
                Column {
                    y: 222; width: 300; spacing: 12
                    Repeater {
                        model: [{ n: Tr.t("Disk"), i: "hard_drive", v: hub.st.disk || 0, d: hub.gb(hub.st.disku) + " / " + hub.gb(hub.st.diskt) + " GB" }, { n: "Swap", i: "swap_horiz", v: hub.st.swap || 0, d: hub.st.swapt > 0 ? hub.gb(hub.st.swapu) + " / " + hub.gb(hub.st.swapt) + " GB" : Tr.t("Off") }]
                        delegate: TileC { id: sm; required property var modelData; width: 300; height: 74
                            Rectangle { height: parent.height; width: parent.width * Math.min(1, sm.modelData.v / 100); color: Qt.rgba(pal.primary.r, pal.primary.g, pal.primary.b, 0.2); Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } } }
                            Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; radius: Look.sq ? 0 : 15; color: pal.container; MIcon { anchors.centerIn: parent; size: 20; name: sm.modelData.i; glyph: ""; color: pal.inkContainer } }
                            T1 { x: 68; y: 18; text: sm.modelData.n; font.pixelSize: 14; font.weight: Font.Bold } T1 { x: 68; y: 38; text: sm.modelData.d; color: pal.dim; font.pixelSize: 12 }
                            Text { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; text: Math.round(sm.modelData.v) + "%"; color: pal.fg; font.family: Fonts.numbers; font.pixelSize: 21; font.weight: Font.Bold } }
                    }
                    TileC { width: 300; height: Math.max(80, mo.height - 222 - 172)
                        Sparkline { x: 0; y: parent.height * 0.45; width: parent.width; height: parent.height * 0.55; values: Stats.hist.rx || []; peak: Math.max(65536, Math.max.apply(null, (Stats.hist.rx || [0]).concat([0]))); color: pal.primary; opacity: 0.5 }
                        T1 { x: 18; y: 14; text: Tr.t("Network"); font.pixelSize: 14; font.weight: Font.Bold }
                        Row { x: 18; y: 38; spacing: 18
                            Repeater { model: [["south", "rx"], ["north", "tx"]]; delegate: Row { id: nr; required property var modelData; spacing: 5; MIcon { anchors.verticalCenter: parent.verticalCenter; size: 15; name: nr.modelData[0]; glyph: ""; color: pal.primary } T1 { anchors.verticalCenter: parent.verticalCenter; text: hub.sp(hub.st[nr.modelData[1]]); font.family: Fonts.numbers; font.weight: Font.DemiBold } } } } }
                }
                // what takes the most
                Tile {
                    x: 312; y: 222; width: parent.width - x; height: parent.height - y
                    T1 { x: 22; y: 15; text: Tr.t("What takes the most"); font.pixelSize: 15; font.weight: Font.Bold }
                    T1 { anchors.right: parent.right; anchors.rightMargin: 60; y: 17; text: Tr.t("memory") + "      CPU"; color: pal.dim; font.pixelSize: 11 }
                    Repeater {
                        model: Math.max(0, Math.min(7, Math.floor((parent.height - 50) / 34)))
                        delegate: Rectangle {
                            id: pr
                            required property int index
                            readonly property var md: hub.procs[index] || null
                            visible: md !== null
                            x: 12; y: 42 + index * 34; width: parent.width - 24; height: 30; radius: Look.sq ? 0 : 15; color: prm.containsMouse || km.containsMouse ? pal.cardHi : "transparent"; clip: true
                            Rectangle { height: parent.height; radius: parent.radius; color: pal.primary; opacity: 0.18; width: Math.max(0, parent.width * Math.min(1, (pr.md ? pr.md.cpu : 0) / 100)); Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } } }
                            MouseArea { id: prm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
                            T1 { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 210; elide: Text.ElideRight; text: pr.md ? pr.md.n : ""; font.weight: Font.Medium }
                            T1 { anchors.right: cT.left; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: pr.md ? (pr.md.mb >= 1024 ? (pr.md.mb / 1024).toFixed(1) + " GB" : Math.round(pr.md.mb) + " MB") : ""; color: pal.dim; font.family: Fonts.numbers; font.pixelSize: 12 }
                            T1 { id: cT; anchors.right: kl.left; anchors.rightMargin: 8; width: 42; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: pr.md ? (pr.md.cpu >= 10 ? Math.round(pr.md.cpu) : pr.md.cpu.toFixed(1)) + "%" : ""; font.family: Fonts.numbers; font.weight: Font.DemiBold }
                            Rectangle { id: kl; readonly property bool hot: pr.md !== null && hub.sure === pr.md.pid
                                anchors.right: parent.right; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24; radius: Look.sq ? 0 : 12; color: hot ? Look.bad : km.containsMouse ? pal.container : "transparent"
                                MIcon { anchors.centerIn: parent; size: 14; name: kl.hot ? "check" : "close"; glyph: ""; color: kl.hot ? (Look.light ? "#ffffff" : "#3b0a0a") : pal.dim }
                                MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { const p = pr.md.pid; if (hub.sure !== p) { hub.sure = p; calmT.restart(); return } hub.sure = 0; Quickshell.execDetached(["kill", String(p)]) } } }
                        }
                    }
                }
            }
        }
    }
}
