import Quickshell
import Quickshell.Io
import QtQuick

// Settings > Appearance > Look of Settings (V9.2.7): how see-through this window is, how much of your wallpaper's color is in it, the
// card on top of the pages. The window itself is the picture of it: every change shows at once.
Item {
    id: page
    property var ctl: Prefs.win
    property var gs: ({ steps: ({}), blur: true })
    readonly property var hv: ctl ? ctl.hv : ({})
    Process { id: stP; running: true; command: [Quickshell.env("HOME") + "/.local/bin/rice-glass", "state"]; stdout: StdioCollector { onStreamFinished: { try { page.gs = JSON.parse(text) } catch (e) { } } } }
    readonly property bool blurOn: ctl ? !ctl.noBlur && !ctl.flat : true
    // the step nearest to the size and passes Hyprland has now
    readonly property int step: {
        const v = (k, d) => { const x = page.hv["decoration.blur." + k]; return x === undefined || x === null ? d : Number(x) }
        const r = v("size", 8) * Math.pow(2, v("passes", 2) - 1); let best = 5, d = 1e9
        for (const k in gs.steps) { const s = gs.steps[k], x = Math.abs(s[0] * Math.pow(2, s[1] - 1) - r); if (x < d) { d = x; best = Number(k) } }
        return best
    }
    function setStep(n) {
        const s = gs.steps[n]
        if (s && ctl.hv) { const v = Object.assign({}, ctl.hv); v["decoration.blur.size"] = s[0]; v["decoration.blur.passes"] = s[1]; ctl.hv = v }
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-glass", "strength", String(n)])
    }

    // [key, name, what, see-through, color, card]
    readonly property var looks: [["calm", "Calm", "Grey glass, a hint of color", 38, 22, "soft"], ["ice", "Ice", "The most blur", 62, 12, "soft"], ["graphite", "Graphite", "No color at all", 34, 0, "plain"],
                                  ["color", "Full color", "Everything in the color of your wallpaper", 16, 100, "color"], ["solid", "Solid", "Nothing shines through", 0, 22, "soft"]]
    function use(l) { Prefs.setWithGlass(false); Prefs.setClear(l[3]); Prefs.setTint(l[4]); Prefs.setHero(l[5]); ctl.status = I18n.t("Applied") }
    function isOn(l) { return !Prefs.withGlass && Prefs.clear === l[3] && Prefs.tint === l[4] && Prefs.hero === l[5] }

    PageScroll {
        anchors.fill: parent

        SectionTitle { text: I18n.t("One press"); sym: "format_paint"; topPadding: 10; sub: I18n.t("Pick one, then change what you like below. You see it on this window at once.") }
        Grid {
            id: gr
            width: parent.width; spacing: 10
            columns: width > 700 ? 5 : 3
            Repeater {
                model: page.looks
                Rectangle {
                    id: lk
                    required property var modelData
                    readonly property bool on: page.isOn(modelData)
                    width: (gr.width - (gr.columns - 1) * 10) / gr.columns; height: 168
                    radius: M3.sq ? 0 : (lm.pressed ? M3.rM : M3.rL)
                    color: on ? M3.secondaryContainer : lm.containsMouse ? M3.cardHi : M3.card
                    border.width: on ? 2 : 0; border.color: M3.primary
                    Behavior on radius { NumberAnimation { duration: 160 } } Behavior on color { ColorAnimation { duration: 160 } }
                    // a small window of that look over a piece of sky
                    Item {
                        id: mini
                        readonly property real k: lk.modelData[4] / 100
                        readonly property real a: 1 - lk.modelData[3] / 100
                        function c(l, s) { return Qt.hsla(M3.hue, M3.sat * s * k, l, 1) }
                        x: 12; y: 12; width: parent.width - 24; height: 88
                        Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : 14
                            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: M3.primary } GradientStop { position: 0.55; color: Qt.darker(M3.primary, 2.2) } GradientStop { position: 1; color: M3.tertiary } } }
                        Rectangle { x: 8; y: 8; width: parent.width - 16; height: parent.height - 16; radius: M3.sq ? 0 : 9; color: M3.alpha(mini.c(0.07, 0.5), mini.a)
                            Column { x: 7; y: 9; spacing: 5; Repeater { model: 4; Rectangle { required property int index; width: 20; height: 7; radius: M3.sq ? 0 : 3.5; color: index === 0 ? M3.primary : Qt.rgba(1, 1, 1, 0.22) } } }
                            Rectangle { x: 34; y: 7; width: parent.width - 41; height: 20; radius: M3.sq ? 0 : 6
                                color: lk.modelData[5] === "plain" ? "transparent" : M3.alpha(Qt.hsla(M3.hue, M3.sat * 0.8 * (0.3 + 0.7 * mini.k), 0.3, 1), lk.modelData[5] === "color" ? 1 : 0.75)
                                Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.4; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, 0.75) } }
                            Column { x: 34; y: 32; spacing: 4; Repeater { model: 2; Rectangle { width: mini.width - 57; height: 13; radius: M3.sq ? 0 : 4; color: M3.alpha(mini.c(0.17, 0.42), Math.max(0.42, mini.a * 0.94)) } } } }
                    }
                    Icon { visible: lk.on; anchors.right: parent.right; anchors.rightMargin: 12; y: 108; name: "check_circle"; glyph: "\uf00c"; size: 18; color: M3.primary; filled: true }
                    T { x: 14; y: 108; text: I18n.t(lk.modelData[1]); font.pixelSize: 14; font.weight: Font.DemiBold }
                    T { x: 14; y: 128; width: parent.width - 26; text: I18n.t(lk.modelData[2]); font.pixelSize: 11; color: M3.inkDim; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                    MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); page.use(lk.modelData) } }
                }
            }
        }

        SectionTitle { text: I18n.t("Glass"); sym: "blur_on"; sub: page.blurOn ? I18n.t("The more see-through, the more blur you see") : I18n.t("The blur is off, so this window stays solid. Turn it on in Glass & blur.") }
        ToggleRow { label: I18n.t("Like the rest of the shell"); desc: I18n.t("As see-through as the bar and the menus (Glass & blur)"); checked: Prefs.withGlass; dflt: false; onToggled: function(v) { Prefs.setWithGlass(v) } }
        SliderRow { visible: !Prefs.withGlass; label: I18n.t("See-through"); desc: I18n.t("This window only"); from: 0; to: 75; step: 1; unit: "%"; dflt: 38; value: Prefs.clear
            onShownChanged: if (dragging) Prefs.clear = Math.round(shown)
            onCommitted: function(v) { Prefs.setClear(v) } }
        SliderRow { visible: page.blurOn && Object.keys(page.gs.steps).length > 0; label: I18n.t("Strength of the blur"); desc: I18n.t("For the whole desktop: it is one setting of the window manager"); from: 1; to: 10; step: 1; value: page.step
            onCommitted: function(v) { page.setStep(Math.round(v)) } }
        Btn { text: I18n.t("Glass & blur"); sym: "blur_on"; icon: "\uf043"; onClicked: page.ctl.page = 13 }

        SectionTitle { text: I18n.t("Color"); sym: "palette"; sub: I18n.t("From your wallpaper. Buttons and switches always keep it.") }
        SliderRow { label: I18n.t("Color in the surfaces"); desc: I18n.t("0 is plain grey, 100 is how it was in 9.2.6"); from: 0; to: 100; step: 1; unit: "%"; dflt: 22; value: Prefs.tint
            onShownChanged: if (dragging) Prefs.tint = Math.round(shown)
            onCommitted: function(v) { Prefs.setTint(v) } }

        SectionTitle { text: I18n.t("The card on top"); sym: "web_asset"; sub: I18n.t("With the name of the page. It scrolls away with it.") }
        SegRow { label: I18n.t("Its look"); options: [{ label: I18n.t("Soft"), value: "soft" }, { label: I18n.t("Filled"), value: "color" }, { label: I18n.t("Only the words"), value: "plain" }]; current: Prefs.hero; dflt: "soft"
            onChosen: function(v) { Prefs.setHero(v) } }
        ToggleRow { label: I18n.t("Shapes that float in it"); checked: Prefs.shapes; dflt: true; onToggled: function(v) { Prefs.setShapes(v) } }

        SectionTitle { text: I18n.t("Behind the pages"); sym: "auto_awesome" }
        ToggleRow { label: I18n.t("Falling stars"); desc: M3.light ? I18n.t("Stars need the dark: you see them with the dark desktop") : I18n.t("A quiet sky with shooting stars in your color. It rests when you do nothing"); checked: Prefs.stars; dflt: true
            onToggled: function(v) { Prefs.setStars(v) } }
    }
}
