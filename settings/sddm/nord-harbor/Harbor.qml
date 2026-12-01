import QtQuick
import QtQuick.Window

Canvas {
    id: scene
    objectName: "harbor"
    width: 1672
    height: 941
    smooth: false
    antialiasing: false
    property real frame: 0
    property bool animated: true
    property bool ready: false
    readonly property url artwork: Qt.resolvedUrl("background.png")
    readonly property url cleanPlate: Qt.resolvedUrl("clean-plate.png")
    readonly property url smokeAtlas: Qt.resolvedUrl("../charcoal-city/smoke-frames-refined.png")
    readonly property real phase: (frame % 192) * Math.PI / 96
    property var strands: []
    property var towerPixels: []
    readonly property real towerScanY: 110 + 220 * (1 + Math.cos(phase * 2)) / 2
    readonly property var towerStrips: [[1344,124,153], [1364,221,249], [1362,284,313]]
    readonly property var waterSlices: {
        const slices = []
        let seed = 17
        function random() {
            seed = (1664525 * seed + 1013904223) >>> 0
            return seed / 4294967296
        }
        for (let y = 701; y < 941;) {
            const next = Math.min(941, y + 0.9 * (3 + Math.floor((y - 701) / 48)))
            slices.push({y: Math.round(y), height: Math.round(next) - Math.round(y),
                         cycles: 3 + Math.floor(random() * 3), rippleCycles: 6 + Math.floor(random() * 3),
                         phase: random() * Math.PI * 2, amplitude: 0.6 + random() * 0.3})
            y = next
        }
        return slices
    }
    // Each guide follows an existing strand; endpoints stay attached to their fittings.
    readonly property var guides: [
        {points: [[399,42],[450,98],[500,146],[550,187],[600,226],[650,260],[700,287],[750,309],[800,327],[900,349],[1000,360],[1060,350],[1108,329]], rope: false},
        {points: [[398,85],[450,128],[500,166],[550,203],[600,237],[650,267],[700,292],[750,313],[800,330],[900,352],[1000,364],[1060,354],[1108,333]], rope: false},
        {points: [[607,738],[660,748],[720,750],[780,743],[840,730],[900,710],[960,687],[1020,658],[1080,628],[1143,594]], rope: true},
        {points: [[607,744],[660,754],[720,758],[780,754],[840,742],[900,723],[960,699],[1020,670],[1080,637],[1143,600]], rope: true},
        {points: [[786,705],[820,697],[850,684],[880,665],[910,645],[937,625]], rope: true},
        {points: [[780,711],[820,704],[850,691],[880,673],[910,652],[937,631]], rope: true}
    ]
    readonly property var windows: [
        [698,204,17,11,0], [698,229,17,11,47], [720,343,11,20,91],
        [296,125,10,9,119], [343,103,10,10,152], [1555,437,9,10,65]
    ]

    Timer { interval: 1000/16; running: scene.animated && scene.visible; repeat: true; onTriggered: scene.frame += 0.5 }
    Component.onCompleted: { loadImage(artwork); loadImage(cleanPlate); loadImage(smokeAtlas) }
    onImageLoaded: requestPaint()
    onFrameChanged: requestPaint()

    function polygon(ctx, points) {
        ctx.beginPath()
        ctx.moveTo(points[0][0], points[0][1])
        for (let i = 1; i < points.length; i++) ctx.lineTo(points[i][0], points[i][1])
        ctx.closePath()
    }

    function guideY(points, x) {
        for (let i = 1; i < points.length; i++) {
            if (x <= points[i][0]) {
                const a = points[i - 1], b = points[i]
                return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
            }
        }
        return points[points.length - 1][1]
    }

    function waterShift(index) {
        const slice = waterSlices[index]
        // Fixed random parameters and integer cycle counts keep varied motion seamless.
        const swell = Math.sin(phase * slice.cycles + slice.phase)
        const ripple = Math.sin(phase * slice.rippleCycles + slice.phase * 1.7)
        return Math.round((0.8 * swell + 0.2 * ripple) * slice.amplitude
                          * (4 + 4 * Math.floor((slice.y - 701) / 100)))
    }

    function towerEnergy(y) {
        return Math.exp(-Math.pow((y - towerScanY) / 28, 2) / 2)
    }

    onPaint: {
        if (!isImageLoaded(artwork) || !isImageLoaded(cleanPlate) || !isImageLoaded(smokeAtlas)) return
        const ctx = getContext("2d")
        ctx.reset()
        ctx.drawImage(artwork, 0, 0, 1672, 941)
        if (strands.length === 0) {
            const result = []
            for (const guide of guides) {
                const points = guide.points, columns = []
                for (let x = points[0][0]; x <= points[points.length - 1][0]; x++)
                    columns.push({x: x, y: Math.round(guideY(points, x))})
                result.push(columns)
            }
            strands = result
        }

        if (towerPixels.length === 0) {
            // Canvas reads use device pixels; sample the source at native resolution.
            ctx.save()
            ctx.scale(1 / Screen.devicePixelRatio, 1 / Screen.devicePixelRatio)
            ctx.drawImage(cleanPlate, 0, 0, 1672, 941)
            const lights = []
            for (const strip of towerStrips) {
                const pixels = ctx.getImageData(strip[0] - 4, strip[1], 9, strip[2] - strip[1] + 1).data
                for (let i = 0; i < pixels.length; i += 4) {
                    if (pixels[i+1] > 125 && pixels[i+2] > 125 && pixels[i] < pixels[i+1] * 0.85)
                        lights.push({x: strip[0] - 4 + (i/4) % 9, y: strip[1] + Math.floor(i/36),
                                     r: pixels[i], g: pixels[i+1], b: pixels[i+2]})
                }
            }
            towerPixels = lights
            ctx.restore()
        }
        // The clean plate removes baked smoke and strands before their animated replacements.
        ctx.drawImage(cleanPlate, 0, 0, 1672, 941)
        // Interpolate whole strips in single-pixel steps; reflections never bend within a slice.
        ctx.save()
        polygon(ctx, [[1672,704],[1484,704],[1440,758],[1145,774],[835,770],
                      [820,798],[780,836],[730,881],[690,919],[670,941],[1672,941]])
        ctx.clip()
        for (let index = 0; index < waterSlices.length; index++) {
            const slice = waterSlices[index], shift = waterShift(index)
            ctx.drawImage(cleanPlate, (16 + shift) * 1671/1672, slice.y, 1640 * 1671/1672, slice.height,
                          16, slice.y, 1640, slice.height)
        }
        ctx.restore()

        // The same bottom-to-top-to-bottom light sweep as Charcoal City, in Nord cyan.
        for (const strip of towerStrips) {
            for (let y = strip[1]; y <= strip[2]; y += 2) {
                const energy = towerEnergy(y)
                const spread = 2 * Math.round(4 * Math.min(1, (y-strip[1]+2)/8, (strip[2]-y+2)/8))
                ctx.fillStyle = Qt.rgba(0.53, 0.75, 0.82, 0.14 * energy)
                ctx.fillRect(strip[0]-spread, y, spread*2, 2)
                ctx.fillStyle = Qt.rgba(0.53, 0.85, 0.94, 0.2 * energy)
                ctx.fillRect(strip[0]-spread/2, y, spread, 2)
            }
        }
        for (const light of towerPixels) {
            const energy = towerEnergy(light.y), brightness = 0.4 + 1.8 * energy
            ctx.fillStyle = Qt.rgba(Math.min(1, light.r/255 * brightness + 0.15 * energy),
                                    Math.min(1, light.g/255 * brightness), Math.min(1, light.b/255 * brightness), 1)
            ctx.fillRect(light.x, light.y, 1, 1)
        }

        const sequence = [0,1,2,3,4,5,6,7,8,9,10,11,10,9,8,7,6,5,4,3,2,1,0,0]
        const pose = sequence[Math.floor(frame / 2) % sequence.length]
        ctx.globalAlpha = 0.42
        ctx.drawImage(smokeAtlas, (pose % 3) * 486, Math.floor(pose / 3) * 540, 486, 540,
                      542, 40, 150, 179)
        ctx.globalAlpha = 1

        for (let s = 0; s < strands.length; s++) {
            const columns = strands[s], rope = guides[s].rope
            for (const col of columns) {
                const progress = (col.x - columns[0].x) / (columns[columns.length - 1].x - columns[0].x)
                const offset = Math.round(Math.sin(Math.PI * progress) * (rope ? 1.3 : 2.2)
                                         * Math.sin(phase * (rope ? 2 : 3) + s * 0.65))
                const y = col.y + offset
                ctx.fillStyle = rope ? "#343e45" : "#18242d"
                ctx.fillRect(col.x, y - (rope ? 1 : 0), 1, rope ? 4 : 1)
                if (rope) {
                    ctx.fillStyle = col.x % 3 === 0 ? "#aaa592" : "#858578"
                    ctx.fillRect(col.x, y, 1, 2)
                }

            }
        }

        // Individual rooms go dark on staggered, loop-aligned schedules.
        for (const win of windows) {
            const t = (frame + win[4]) % 192
            if (t >= 38 && t < 84) {
                ctx.fillStyle = "#263440"
                ctx.globalAlpha = 0.86
                ctx.fillRect(win[0], win[1], win[2], win[3])
                ctx.globalAlpha = 1
            }
        }
        // Mask only the beacon core; its soft painted halo remains part of the artwork.
        if (frame % 48 >= 3 && frame % 48 < 6 || frame % 48 >= 9) {
            ctx.fillStyle = "#53636f"
            ctx.fillRect(1116,202,3,5)
        }
        ready = true
    }
}
