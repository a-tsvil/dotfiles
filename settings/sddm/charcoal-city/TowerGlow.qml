import QtQuick
import QtQuick.Window

Canvas {
    id: glow
    objectName: "towerGlow"
    width: 64
    height: 278
    smooth: false
    antialiasing: false
    transformOrigin: Item.TopLeft

    property real frame: 0
    readonly property real scanY: (height - 1) * (1 + Math.cos(frame * Math.PI / 48)) / 2
    readonly property url artwork: Qt.resolvedUrl("background.png")
    property int maskedPixels: 0
    property var sampledPixels: null

    Component.onCompleted: loadImage(artwork)
    onImageLoaded: requestPaint()
    onScanYChanged: requestPaint()

    function energyAt(y) {
        return Math.exp(-Math.pow((y - scanY) / 42, 2) / 2)
    }

    function brightnessAt(y) {
        return 0.45 + 3.57 * energyAt(y)
    }
    onPaint: {
        if (!isImageLoaded(artwork)) return
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        if (sampledPixels === null) {
            // Canvas pixel reads use device pixels; sample the artwork at native resolution.
            ctx.save()
            ctx.scale(1 / Screen.devicePixelRatio, 1 / Screen.devicePixelRatio)
            ctx.drawImage(artwork, 536, 136, width, height, 0, 0, width, height)
            sampledPixels = ctx.getImageData(0, 0, width, height).data
            ctx.restore()
            ctx.clearRect(0, 0, width, height)
        }
        const pixels = sampledPixels
        let count = 0
        // Layer stepped cyan halos around the painted strips, without blurring pixels.
        for (const strip of [[17, 7, 46], [43, 130, 166], [42, 230, 272]]) {
            for (let y = strip[1]; y <= strip[2]; y += 2) {
                const edge = Math.min(1, (y - strip[1] + 2) / 8, (strip[2] - y + 2) / 8)
                const spread = 2 * Math.round(10 * edge / 2)
                ctx.fillStyle = Qt.rgba(0.05, 0.7, 1, 0.18 * energyAt(y))
                ctx.fillRect(strip[0] - spread, y, spread * 2, 2)
                ctx.fillStyle = Qt.rgba(0.1, 0.9, 1, 0.22 * energyAt(y))
                ctx.fillRect(strip[0] - spread / 2, y, spread, 2)
            }
        }
        // Mask only emissive cyan pixels; the tower silhouette and sky stay still.
        for (let y = 0; y < height; y++) {
            for (let x = 0; x < width; x++) {
                const i = (y * width + x) * 4
                const inLight = (x >= 12 && x <= 23 && y >= 4 && y <= 50)
                    || (x >= 38 && x <= 49 && y >= 125 && y <= 172)
                    || (x >= 36 && x <= 48 && y >= 225 && y <= 274)
                if (inLight && pixels[i + 1] > 110 && pixels[i + 2] > 110
                        && pixels[i + 1] > pixels[i] * 2) {
                    const brightness = brightnessAt(y)
                    ctx.fillStyle = Qt.rgba(Math.min(1, pixels[i] / 255 * brightness + 0.48 * energyAt(y)),
                        Math.min(1, pixels[i + 1] / 255 * brightness),
                        Math.min(1, pixels[i + 2] / 255 * brightness), 1)
                    ctx.fillRect(x, y, 1, 1)
                    count++
                }
            }
        }
        maskedPixels = count
    }
}
