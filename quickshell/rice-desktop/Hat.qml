import QtQuick

// A red hat on the corner of something round: `size` is how wide that is (Fest.qml). It sits a little askew.
Image {
    property real size: 40
    width: size * 0.66; height: width * 0.93
    x: size * 0.46; y: -size * 0.25
    rotation: 24
    source: Fest.art("hat.png"); sourceSize.width: 160; smooth: true; mipmap: true
}
