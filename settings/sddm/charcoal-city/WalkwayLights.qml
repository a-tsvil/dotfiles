import QtQuick
import QtQuick.Window

Item {
    id: lights
    objectName: "walkwayLights"
    width: 1672
    height: 941
    transformOrigin: Item.TopLeft
    property real frame: 0

    Repeater {
        model: [
            {x: 355, y: 609, width: 110, height: 100, centerX: 49, centerY: 29},
            {x: 523, y: 665, width: 106, height: 100, centerX: 47, centerY: 29}
        ]

        Canvas {
            required property int index
            required property var modelData
            objectName: "walkwayLight" + index
            x: modelData.x
            y: modelData.y
            width: modelData.width
            height: modelData.height
            smooth: false
            antialiasing: false
            readonly property int phase: Math.floor(lights.frame) % 64
            readonly property bool blink: index === 1 && (phase === 28 || phase === 32 || phase === 37)
            readonly property real baseBrightness: 0.75 + 0.30
                * Math.cos((lights.frame + index * 24) * Math.PI / 32)
            readonly property real brightness: baseBrightness * (blink ? 0.22 : 1)
            readonly property url artwork: Qt.resolvedUrl("background.png")
            readonly property url unlit: Qt.resolvedUrl("walkway-unlit-" + index + ".png")
            property var sampledPixels: null
            property int maskedPixels: 0

            Component.onCompleted: { loadImage(artwork); loadImage(unlit) }
            onImageLoaded: requestPaint()
            onBrightnessChanged: requestPaint()
            onPaint: {
                if (!isImageLoaded(artwork) || !isImageLoaded(unlit)) return
                const ctx = getContext("2d")
                if (sampledPixels === null) {
                    // Read both plates on the same native artwork grid, independent of display scale.
                    ctx.save()
                    ctx.scale(1 / Screen.devicePixelRatio, 1 / Screen.devicePixelRatio)
                    ctx.drawImage(artwork, x, y, width, height, 0, 0, width, height)
                    const pixels = ctx.getImageData(0, 0, width, height).data
                    ctx.drawImage(unlit, 0, 0)
                    const ambient = ctx.getImageData(0, 0, width, height).data
                    ctx.restore()
                    const samples = []
                    for (let row = 0; row < height; row++) {
                        for (let col = 0; col < width; col++) {
                            const i = (row * width + col) * 4
                            const r = pixels[i], g = pixels[i + 1], b = pixels[i + 2]
                            const across = col - modelData.centerX
                            const below = row - modelData.centerY - across * 0.35
                            // Follow the warm spill on the sloping walkway, excluding the city behind it.
                            const edge = Math.max(0, Math.min(1, col / 8, (width - 1 - col) / 8,
                                (below + 20) / 8, (42 - below) / 8))
                            const core = Math.abs(across) <= 14 && Math.abs(below) <= 5
                                && r > 180 && g > 160 && b > 100
                            const warm = r >= g - 5 && r > 50
                                ? Math.max(0, Math.min(1, (r - b - 8) / 35)) : 0
                            const weight = edge * (core ? 1 : warm)
                            if (weight > 0) samples.push({x: col, y: row, r: r, g: g, b: b,
                                offR: ambient[i], offG: ambient[i + 1], offB: ambient[i + 2], weight: weight})
                        }
                    }
                    sampledPixels = samples
                    maskedPixels = samples.length
                }
                ctx.clearRect(0, 0, width, height)
                for (const pixel of sampledPixels) {
                    const change = (brightness - 1) * pixel.weight
                    ctx.fillStyle = Qt.rgba(Math.max(0, Math.min(255, pixel.r + change * (pixel.r - pixel.offR))) / 255,
                        Math.max(0, Math.min(255, pixel.g + change * (pixel.g - pixel.offG))) / 255,
                        Math.max(0, Math.min(255, pixel.b + change * (pixel.b - pixel.offB))) / 255, 1)
                    ctx.fillRect(pixel.x, pixel.y, 1, 1)
                }
            }
        }
    }
}
