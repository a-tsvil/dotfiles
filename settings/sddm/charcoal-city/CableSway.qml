import QtQuick
import QtQuick.Window

Canvas {
    id: cables
    objectName: "cableSway"
    width: 1672
    height: 221
    smooth: false
    antialiasing: false
    transformOrigin: Item.TopLeft

    property real frame: 0
    // Two complete sway cycles fit the twelve-second baked video.
    readonly property int wind: Math.round(20 * Math.sin(frame * Math.PI / 24))
    readonly property url artwork: Qt.resolvedUrl("background.png")
    readonly property url cleanPlate: Qt.resolvedUrl("cables-background-full.png")
    readonly property var guides: [
        [
            [0, 18], [50, 42], [100, 63], [150, 81], [200, 96], [250, 108],
            [300, 118], [400, 133], [500, 141], [550, 143], [580, 144], [600, 144], [645, 144], [670, 143],
            [700, 142], [750, 138], [800, 134], [850, 131], [900, 125], [950, 118],
            [1000, 109], [1060, 97], [1120, 82], [1160, 70]
        ],
        [
            [0, 35], [50, 61], [100, 85], [150, 101], [200, 113], [250, 126],
            [300, 135], [400, 149], [500, 156], [600, 160], [645, 160], [670, 160],
            [700, 159], [750, 158], [800, 156], [850, 154], [900, 149], [950, 144],
            [1000, 133], [1080, 112], [1140, 95], [1160, 88]
        ],
        [
            [1218, 68], [1300, 60], [1400, 49], [1500, 38], [1600, 25], [1671, 15]
        ]
    ]
    readonly property var lampGuide: [[1010,772], [1030,781], [1050,791], [1070,802],
                                      [1090,814], [1110,829], [1130,846], [1150,866], [1180,901]]
    property var strokes: null
    property var erasures: null
    property bool ready: false
    property int inkCount: 0

    Component.onCompleted: { loadImage(artwork); loadImage(cleanPlate) }
    onImageLoaded: requestPaint()
    onWindChanged: requestPaint()

    function offsetAt(wire, col) {
        const start = wire === 2 ? 1218 : 0
        const end = wire === 2 ? 1671 : 1160
        if (col <= start || col >= end) return 0
        const envelope = Math.sin(Math.PI * Math.min(col - start, end - col) / (end - start))
        return Math.round(wind / 4 * envelope * envelope)
    }

    function behindLamp(col, row) {
        const points = lampGuide
        for (let i = 1; i < points.length; i++) {
            const a = points[i - 1], b = points[i]
            if (col >= a[0] && col <= b[0])
                return Math.abs(row + 720 - a[1] - (b[1] - a[1])
                    * (col - a[0]) / (b[0] - a[0])) <= 7
        }
        return false
    }

    function inFitting(col, row, padding) {
        for (const ellipse of [[505,140,4,5], [519,142,4,6], [519,156,3,5], [528,157,4,4]]) {
            if (Math.pow((col - ellipse[0]) / (ellipse[2] + padding), 2)
                    + Math.pow((row - ellipse[1]) / (ellipse[3] + padding), 2) <= 1) return true
        }
        const strap = [[507,143], [507,148], [505,152], [501,155]]
        for (let i = 1; i < strap.length; i++) {
            const a = strap[i - 1], b = strap[i]
            const dx = b[0] - a[0], dy = b[1] - a[1]
            const t = Math.max(0, Math.min(1, ((col - a[0]) * dx + (row - a[1]) * dy) / (dx * dx + dy * dy)))
            if (Math.hypot(col - a[0] - t * dx, row - a[1] - t * dy) <= 1.5 + padding) return true
        }
        return false
    }

    function guideY(wire, col) {
        const points = guides[wire]
        for (let i = 1; i < points.length; i++) {
            if (col <= points[i][0]) {
                const a = points[i - 1], b = points[i]
                return a[1] + (b[1] - a[1]) * (col - a[0]) / (b[0] - a[0])
            }
        }
        return points[points.length - 1][1]
    }

    onPaint: {
        if (!isImageLoaded(artwork) || !isImageLoaded(cleanPlate)) return
        const ctx = getContext("2d")
        if (strokes === null) {
            // Canvas pixel reads use device pixels; sample the artwork at native resolution.
            ctx.save()
            ctx.scale(1 / Screen.devicePixelRatio, 1 / Screen.devicePixelRatio)
            ctx.drawImage(artwork, 0, 720, width, height, 0, 0, width, height)
            const source = ctx.getImageData(0, 0, width, height).data
            ctx.drawImage(cleanPlate, 0, 0)
            const clean = ctx.getImageData(0, 0, width, height).data
            ctx.restore()
            const bands = []
            const result = [[], [], []]
            let count = 0
            for (let wire = 0; wire < guides.length; wire++) {
                let previous = guideY(wire, guides[wire][0][0])
                for (let col = guides[wire][0][0]; col <= guides[wire][guides[wire].length - 1][0]; col++) {
                    const guide = guideY(wire, col)
                    let center = Math.round(guide), best = Infinity
                    for (let row = center - 5; row <= Math.round(guide) + 5; row++) {
                        const i = (row * width + col) * 4
                        const score = (source[i + 1] + source[i + 2]) / 2
                            + Math.abs(row - guide) * 5 + Math.max(0, Math.abs(row - previous) - 1) * 20
                        if (score < best) { best = score; center = row }
                    }
                    previous = center
                    // Include the pale fringe without moving the neighboring facade with the wire.
                    let top = Math.min(center, Math.round(guide)) - 4
                    const bottom = Math.max(center, Math.round(guide)) + 5
                    for (let row = top; row <= bottom; row++) {
                        if (row === bottom || behindLamp(col, row)) {
                            if (row > top) bands.push({x: col, y: top, height: row - top})
                            top = row + 1
                        }
                    }
                    // Keep architectural edges out of the moving wire silhouette.
                    const i = (center * width + col) * 4
                    const firstRow = Math.round(guide)
                    for (let row = firstRow; row <= firstRow + 1; row++) {
                        if (behindLamp(col, row)) continue
                        result[wire].push({x: col, y: row,
                            color: Qt.rgba(source[i] / 255, source[i + 1] / 255, source[i + 2] / 255, row === firstRow ? 1 : 0.55)})
                        count++
                    }
                }
            }
            // Move the complete fittings, including the strap outside the narrow wire bands.
            for (let col = 499; col <= 534; col++) {
                for (let row = 133; row <= 164; row++) {
                    if (!inFitting(col, row, 1)) continue
                    bands.push({x: col, y: row, height: 1})
                    const i = (row * width + col) * 4
                    const difference = Math.abs(source[i] - clean[i]) + Math.abs(source[i + 1] - clean[i + 1])
                        + Math.abs(source[i + 2] - clean[i + 2])
                    if (inFitting(col, row, 0) && difference > 30) {
                        result[0].push({x: col, y: row,
                            color: Qt.rgba(source[i] / 255, source[i + 1] / 255, source[i + 2] / 255, 1)})
                        count++
                    }
                }
            }
            strokes = result
            erasures = bands
            inkCount = count
        }
        ctx.clearRect(0, 0, width, height)
        for (const band of erasures)
            ctx.drawImage(cleanPlate, band.x, band.y, 1, band.height,
                          band.x, band.y, 1, band.height)
        for (let wire = 0; wire < strokes.length; wire++) {
            for (const point of strokes[wire]) {
                const row = point.y + offsetAt(wire, point.x)
                if (behindLamp(point.x, row)) continue
                ctx.fillStyle = point.color
                ctx.fillRect(point.x, row, 1, 1)
            }
        }
        ready = true
    }
}
