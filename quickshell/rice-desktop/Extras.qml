import Quickshell
import Quickshell.Io
import QtQuick

// V9.1.8: what the extras need from the start (shell.qml makes one). The password window, once you turned it on: the other agents of this session
// stop first (polkit takes one), then ours registers; a Quickshell without polkit, or a refusal, gives the place back.
Scope {
    id: ex
    property bool want: false
    property bool ready: false
    property int tries: 0
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/extras.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { let j = {}; try { j = JSON.parse(text()) } catch (e) { } ex.want = j.askpass === true }
        onLoadFailed: ex.want = false
    }
    onWantChanged: { tries = 0; if (want) takeT.restart(); else ready = false }
    // (a moment after the start: the window manager starts its own agent at login too, that one has to be there to be stopped)
    Timer { id: takeT; interval: ex.tries === 0 ? 1500 : 4000; onTriggered: if (ex.want) take.running = true }
    Process { id: take; command: [Quickshell.env("HOME") + "/.local/bin/rice-extras", "take-over"]; onExited: { ex.ready = true; lookT.restart() } }
    LazyLoader { id: ld; active: ex.want && ex.ready; source: "AskPass.qml" }
    Timer { id: lookT; interval: 2500; onTriggered: {
        if (!ex.want || (ld.item && ld.item.registered)) return
        ex.ready = false
        if (ld.item && ++ex.tries < 3) takeT.restart()
        else { console.warn("[askpass] could not register; the other password window is started again"); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-extras", "give-back"]) }
    } }
}
