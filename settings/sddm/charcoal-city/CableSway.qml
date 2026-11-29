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
    readonly property int wind: Math.round(20 * Math.sin(frame * Math.PI / 28))
    readonly property url artwork: Qt.resolvedUrl("background.png")
    readonly property url cleanPlate: Qt.resolvedUrl("cables-background-full.png")
    readonly property var guides: [
        [
            [0, 18], [50, 42], [100, 63], [150, 81], [200, 96], [250, 108],
            [300, 118], [400, 133], [500, 141], [600, 144], [645, 144], [670, 143],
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
                    let top = center - 4
                    for (let row = top; row <= center + 5; row++) {
                        if (row === center + 5 || behindLamp(col, row)) {
                            if (row > top) bands.push({x: col, y: top, height: row - top})
                            top = row + 1
                        }
                    }
                    const above = ((center - 4) * width + col) * 4
                    const below = ((center + 4) * width + col) * 4
                    const background = (source[above + 1] + source[above + 2]
                        + source[below + 1] + source[below + 2]) / 4
                    for (let row = center - 2; row <= center + 2; row++) {
                        const i = (row * width + col) * 4
                        const shade = (source[i + 1] + source[i + 2]) / 2
                        if (!behindLamp(col, row) && (row === center || (shade < 120 && shade < background - 5))) {
                            result[wire].push({x: col, y: row,
                                color: Qt.rgba(source[i] / 255, source[i + 1] / 255, source[i + 2] / 255, 1)})
                            count++
                        }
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
