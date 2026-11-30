import QtQuick
import QtQuick.Window

Canvas {
    id: visor
    objectName: "cameraVisor"
    width: 32
    height: 32
    smooth: false
    antialiasing: false
    transformOrigin: Item.TopLeft

    property real frame: 0
    readonly property real phase: (frame * 1.2) % 128
    readonly property real pulse: phase >= 32 && phase <= 72
        ? Math.pow(Math.sin((phase - 32) * Math.PI / 40), 2) : 0
    readonly property real brightness: 1 - 0.65 * pulse
    readonly property url artwork: Qt.resolvedUrl("background.png")
    property var sampledPixels: null
    property int maskedPixels: 0

    Component.onCompleted: loadImage(artwork)
    onImageLoaded: requestPaint()
    onBrightnessChanged: requestPaint()
    onPaint: {
        if (!isImageLoaded(artwork)) return
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        if (sampledPixels === null) {
            // Canvas pixel reads use device pixels; sample the artwork at native resolution.
            ctx.save()
            ctx.scale(1 / Screen.devicePixelRatio, 1 / Screen.devicePixelRatio)
            ctx.drawImage(artwork, 1238, 158, width, height, 0, 0, width, height)
            sampledPixels = ctx.getImageData(0, 0, width, height).data
            ctx.restore()
            ctx.clearRect(0, 0, width, height)
        }
        const pixels = sampledPixels
        let count = 0
        for (let row = 7; row <= 27; row++) {
            for (let col = 1; col <= 25; col++) {
                const i = (row * width + col) * 4
                // Follow the cyan face and its reflection, leaving neutral metal highlights alone.
                if (pixels[i + 1] > 80 && pixels[i + 2] > 90
                        && pixels[i + 1] - pixels[i] > 25 && pixels[i + 2] - pixels[i] > 25) {
                    ctx.fillStyle = Qt.rgba(pixels[i] / 255 * brightness,
                        pixels[i + 1] / 255 * brightness, pixels[i + 2] / 255 * brightness, 1)
                    ctx.fillRect(col, row, 1, 1)
                    count++
                }
            }
        }
        maskedPixels = count
    }
}
