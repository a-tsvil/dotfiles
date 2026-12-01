import QtQuick
import QtQuick.Window
import QtTest
import "../../settings/sddm/nord-harbor"

TestCase {
    name: "HarborAnimation"
    width: 1672
    height: 941
    visible: true
    when: windowShown
    Harbor { id: scene; animated: false }

    function initTestCase() { tryCompare(scene, "ready", true) }
    function pixels(x, y, w, h) {
        const dpr = Screen.devicePixelRatio
        return Array.from(scene.getContext("2d").getImageData(x*dpr, y*dpr, w*dpr, h*dpr).data).join(",")
    }
    function paint(frame) {
        scene.frame = frame
        wait(150)
    }
    function test_water_moves_while_dock_and_hull_stay_fixed() {
        paint(0)
        const dock = pixels(250,780,50,50), hull = pixels(1200,620,50,50)
        const water = pixels(1000,810,120,40)
        paint(17)
        compare(pixels(250,780,50,50), dock)
        compare(pixels(1200,620,50,50), hull)
        verify(pixels(1000,810,120,40) !== water, "Reflections must ripple")
    }
    function test_scene_repeats_exactly_after_24_seconds() {
        paint(0)
        const water = pixels(1000,810,120,40), smoke = pixels(560,70,130,150)
        const rigging = pixels(650,255,140,75), windows = pixels(690,195,50,60)
        const tower = pixels(1320,110,80,220)
        paint(192)
        compare(pixels(1000,810,120,40), water)
        compare(pixels(560,70,130,150), smoke)
        compare(pixels(650,255,140,75), rigging)
        compare(pixels(690,195,50,60), windows)
        compare(pixels(1320,110,80,220), tower)
        compare(scene.strands.length, 6)
    }
    function test_water_slices_translate_without_bending_their_contents() {
        const slice = scene.waterSlices.find(slice => slice.y > 830)
        paint(0)
        const before = pixels(1100,slice.y,80,slice.height)
        paint(4)
        let translated = false
        for (let offset = -24; offset <= 24; offset++) {
            if (pixels(1100+offset,slice.y,80,slice.height) === before) {
                translated = offset !== 0
                break
            }
        }
        verify(translated, "The entire water slice must move as one unchanged pixel block")
    }
    function test_thinner_slices_cover_the_water_without_gaps() {
        let next = 701
        for (const slice of scene.waterSlices) {
            compare(slice.y, next)
            verify(slice.height > 0)
            next += slice.height
        }
        compare(next, 941)
        const mean = 240 / scene.waterSlices.length
        verify(mean > 3.9 && mean < 4.2, "Slice height should be about 10% below the previous 4.53px mean")
    }
    function test_water_moves_at_most_one_pixel_per_video_frame() {
        scene.frame = 0
        let previous = scene.waterSlices.map((slice, index) => scene.waterShift(index))
        for (let frame = 1; frame <= 384; frame++) {
            scene.frame = frame / 2
            const current = scene.waterSlices.map((slice, index) => scene.waterShift(index))
            for (let index = 0; index < current.length; index++) {
                compare(current[index], Math.round(current[index]))
                verify(Math.abs(current[index] - previous[index]) <= 1,
                       "Water must not jump several pixels between video frames, including the loop boundary")
            }
            previous = current
        }
    }
    function test_slices_have_varied_motion_patterns() {
        const signatures = new Set()
        for (let index = 0; index < scene.waterSlices.length; index++) {
            const motion = []
            for (let frame = 0; frame < 192; frame += 4) {
                scene.frame = frame
                motion.push(scene.waterShift(index))
            }
            signatures.add(motion.join(","))
        }
        verify(signatures.size > scene.waterSlices.length * 0.9,
               "Slices should have individual rhythms rather than a repeating shared pattern")
    }
    function test_tower_glow_travels_without_moving_the_facade() {
        paint(0)
        verify(scene.towerPixels.length > 40 && scene.towerPixels.length < 500)
        const upper = pixels(1340,124,10,30), facade = pixels(1320,170,15,20)
        verify(scene.towerEnergy(300) > scene.towerEnergy(130))
        paint(48)
        verify(scene.towerEnergy(130) > scene.towerEnergy(300))
        verify(pixels(1340,124,10,30) !== upper)
        compare(pixels(1320,170,15,20), facade)
    }
    function test_beacon_and_windows_change() {
        paint(0)
        const beacon = pixels(1115,200,7,10), room = pixels(698,204,17,11)
        paint(50)
        verify(pixels(698,204,17,11) !== room)
        paint(16)
        verify(pixels(1115,200,7,10) !== beacon)
    }
}
