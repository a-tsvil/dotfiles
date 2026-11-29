import QtQuick

Item {
    id: smoke
    objectName: "smoke"
    width: 180
    height: 210
    transformOrigin: Item.TopLeft
    property real frame: 0
    // Split the normal hold between poses that share a body and only change wisps.
    readonly property var poseSequence: [0, 1, 2, 2, 3, 3, 4, 5, 6, 6, 7, 7, 8, 9, 10, 10, 11, 11]
    readonly property int animationFrame: poseSequence[Math.floor(frame) % poseSequence.length]
    readonly property bool ready: backdrop.ready && sprite.status === Image.Ready

    Canvas {
        id: backdrop
        x: -20
        y: -20
        width: 220
        height: 240
        smooth: false
        antialiasing: false
        property bool ready: false
        readonly property url cleanSky: Qt.resolvedUrl("smoke-sky.png")
        Component.onCompleted: loadImage(cleanSky)
        onImageLoaded: requestPaint()
        onPaint: {
            if (!isImageLoaded(cleanSky)) return
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.drawImage(cleanSky, 0, 0)
            ctx.globalCompositeOperation = "destination-in"
            const horizontal = ctx.createLinearGradient(0, 0, width, 0)
            horizontal.addColorStop(0, "transparent")
            horizontal.addColorStop(0.08, "white")
            horizontal.addColorStop(0.92, "white")
            horizontal.addColorStop(1, "transparent")
            ctx.fillStyle = horizontal
            ctx.fillRect(0, 0, width, height)
            const top = ctx.createLinearGradient(0, 0, 0, 16)
            top.addColorStop(0, "transparent")
            top.addColorStop(1, "white")
            ctx.fillStyle = top
            ctx.fillRect(0, 0, width, height)
            // Keep the original roof and vent cap in front of the replacement sky.
            ctx.globalCompositeOperation = "destination-out"
            ctx.fillStyle = "white"
            ctx.fillRect(95, 194, 54, height - 194)
            for (let y = 196; y < height; y++) {
                const roofEnd = Math.max(0, Math.min(width, Math.ceil((y - 208) / 0.42 + 29)))
                ctx.fillRect(0, y, roofEnd, 1)
            }
            ctx.globalCompositeOperation = "source-over"
            ready = true
        }
    }

    Item {
        objectName: "smokeViewport"
        x: -9
        y: -7
        width: 180
        height: 220
        clip: true
        opacity: 0.7

        Image {
            id: sprite
            objectName: "smokeSprite"
            source: "smoke-frames-refined.png"
            width: parent.width * 3
            height: parent.height * 4
            x: -(smoke.animationFrame % 3) * parent.width
            y: -Math.floor(smoke.animationFrame / 3) * parent.height
            smooth: false
            mipmap: false
        }
    }
}
