import QtQuick

Canvas {
    objectName: "streetLamp"
    width: 80
    height: 60
    smooth: false
    antialiasing: false
    transformOrigin: Item.TopLeft
    property real frame: 0
    readonly property int phase: frame % 52
    // At 8 FPS: single tick, 2 seconds lit, double tick, 4 seconds lit.
    readonly property real dip: phase === 0 || phase === 17 || phase === 19 ? 1 : 0
    readonly property real brightness: 0.9 - 0.66 * dip
    opacity: brightness

    Canvas {
        objectName: "streetLampGlow"
        x: -80
        y: 30
        width: 240
        height: 176
        z: -1
        smooth: false
        antialiasing: false

        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            // Widen the warm spill below the glass, fading both its edges and its reach.
            for (let row = 0; row < height; row += 2) {
                const spread = 26 + row * 0.48
                const alpha = 0.32 * Math.pow(1 - row / height, 1.6)
                const glow = ctx.createLinearGradient(width / 2 - spread, 0, width / 2 + spread, 0)
                glow.addColorStop(0, Qt.rgba(1, 0.75, 0.4, 0))
                glow.addColorStop(0.25, Qt.rgba(1, 0.75, 0.4, alpha))
                glow.addColorStop(0.75, Qt.rgba(1, 0.75, 0.4, alpha))
                glow.addColorStop(1, Qt.rgba(1, 0.75, 0.4, 0))
                ctx.fillStyle = glow
                ctx.fillRect(width / 2 - spread, row, spread * 2, 2)
            }
        }
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        const rows = [[18, 20, 16], [16, 22, 24], [18, 24, 30], [20, 26, 32],
            [24, 28, 32], [28, 30, 32], [32, 32, 30], [38, 34, 24],
            [44, 36, 16], [48, 38, 10]]
        // Stepped halos follow the angled glass, keeping the metal housing visible.
        for (const row of rows) {
            ctx.fillStyle = "#14ffae52"
            ctx.fillRect(row[0] - 8, row[1] - 6, row[2] + 16, 14)
        }
        for (const row of rows) {
            ctx.fillStyle = "#38ffbe65"
            ctx.fillRect(row[0] - 4, row[1] - 2, row[2] + 8, 6)
        }
        for (const row of rows) {
            ctx.fillStyle = "#d9ffd18a"
            ctx.fillRect(row[0], row[1], row[2], 2)
        }
    }
}
