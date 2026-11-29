import QtQuick

Item {
    id: windows
    objectName: "windowLights"
    width: 1672
    height: 941
    transformOrigin: Item.TopLeft
    property real frame: 0

    Repeater {
        model: [
            {x: 338, y: 304, width: 56, height: 54, period: 320, on: 208, offset: 184},
            {x: 408, y: 266, width: 50, height: 51, period: 424, on: 288, offset: 384},
            {x: 337, y: 476, width: 53, height: 51, period: 488, on: 304, offset: 232},
            {x: 406, y: 514, width: 61, height: 61, period: 568, on: 344, offset: 480}
        ]

        Canvas {
            required property int index
            required property var modelData
            objectName: "windowLight" + index
            x: modelData.x
            y: modelData.y
            width: modelData.width
            height: modelData.height
            smooth: false
            antialiasing: false
            readonly property bool lit: (Math.floor(windows.frame) + modelData.offset)
                % modelData.period < modelData.on
            readonly property url artwork: Qt.resolvedUrl("window-unlit-" + index + ".png")
            property bool ready: false
            opacity: lit ? 0 : 1

            Component.onCompleted: loadImage(artwork)
            onImageLoaded: requestPaint()
            onPaint: {
                if (!isImageLoaded(artwork)) return
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                ctx.drawImage(artwork, 0, 0)
                // The unlit plate includes the sill and wall spill; feather only the outer masonry.
                ctx.globalCompositeOperation = "destination-in"
                const horizontal = ctx.createLinearGradient(0, 0, width, 0)
                horizontal.addColorStop(0, "transparent")
                horizontal.addColorStop(0.15, "white")
                horizontal.addColorStop(0.85, "white")
                horizontal.addColorStop(1, "transparent")
                ctx.fillStyle = horizontal
                ctx.fillRect(0, 0, width, height)
                const vertical = ctx.createLinearGradient(0, 0, 0, height)
                vertical.addColorStop(0, "transparent")
                vertical.addColorStop(0.15, "white")
                vertical.addColorStop(0.85, "white")
                vertical.addColorStop(1, "transparent")
                ctx.fillStyle = vertical
                ctx.fillRect(0, 0, width, height)
                ctx.globalCompositeOperation = "source-over"
                ready = true
            }
        }
    }
}
