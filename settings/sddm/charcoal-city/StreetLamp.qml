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
