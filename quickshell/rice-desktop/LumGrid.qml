import QtQuick

// How bright a wallpaper is in each part of the screen (a 64 x 36 grid), for Look.lumGrid: the desktop's (WallLum.qml) and the
// lock screen's widgets (LockWidgets.qml) choose dark or light text by it. It works once for every new picture.
Item {
    id: wl
    property string path: ""
    property real sw: 1920
    property real sh: 1080
    property real ratio: 16 / 9      // width / height of the wallpaper picture
    width: 2; height: 2; clip: true

    // only to learn the shape of the picture (decoded small)
    Image {
        id: probe
        visible: false
        asynchronous: true
        cache: false
        sourceSize.width: 64
        source: wl.path !== "" ? "file://" + wl.path : ""
        onStatusChanged: if (status === Image.Ready && implicitHeight > 0) { wl.ratio = implicitWidth / implicitHeight; cv.requestPaint() }
    }

    Canvas {
        id: cv
        width: Look.lumW
        height: Look.lumH
        opacity: 0.01
        renderTarget: Canvas.Image
        property string src: wl.path !== "" ? "file://" + wl.path : ""
        property string loadedSrc: ""
        // V9.2.1: small from the start (Qt 6.7 and newer; an older one reads it in full, as before): a 4K wallpaper is 33 MB,
        // an 8K one 130 MB, for 64 x 36 numbers. It is stretched to the right shape below, so 192 x 108 is always enough
        function read(u) { loadImage(u, Qt.size(192, 108)) }
        onSrcChanged: {
            if (loadedSrc !== "") unloadImage(loadedSrc)
            loadedSrc = src
            if (src !== "") read(src)
        }
        Component.onCompleted: if (src !== "") { loadedSrc = src; read(src) }
        onImageLoaded: requestPaint()
        onPaint: {
            if (src === "") return
            if (!isImageLoaded(src)) { read(src); return }
            const c = getContext("2d")
            c.reset()
            const W = Look.lumW, H = Look.lumH
            // fill the screen like the wallpaper does: the picture covers it, the extra is cut off
            const sa = wl.sw / wl.sh, ra = wl.ratio
            // the grid is stretched to the screen, so measure the picture in screen shape:
            // wider than the screen: height fits, width is cut; taller: width fits, height is cut
            const dW = ra > sa ? W * ra / sa : W
            const dH = ra > sa ? H : H * sa / ra
            c.drawImage(src, (W - dW) / 2, (H - dH) / 2, dW, dH)
            const px = c.getImageData(0, 0, W, H).data
            const g = new Array(W * H)
            for (let i = 0; i < g.length; i++) g[i] = (0.2126 * px[i * 4] + 0.7152 * px[i * 4 + 1] + 0.0722 * px[i * 4 + 2]) / 255
            Look.lumGrid = g
            // V4.96: the whole wallpaper picture (a 4K one is 33 MB, 8K 130 MB) stayed in memory after this one
            // measurement; it is dropped now and loaded again only for the next one
            unloadImage(src)
        }
    }
}
