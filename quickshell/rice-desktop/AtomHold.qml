import QtQuick

// Beside an atom that is on the screen: while on is true, AtomLife looks at the processor and the music.
Instantiator {
    property bool on: false
    model: on ? 1 : 0
    delegate: QtObject { Component.onCompleted: AtomLife.users++; Component.onDestruction: AtomLife.users = Math.max(0, AtomLife.users - 1) }
}
