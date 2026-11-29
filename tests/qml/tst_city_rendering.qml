import QtQuick
import QtQuick.Window
import QtTest
import "../../settings/sddm/charcoal-city"

TestCase {
    name: "CityRendering"
    width: 1672
    height: 941
    visible: true
    when: windowShown

    LeafDrift { id: scene; anchors.fill: parent; animated: false }

    function initTestCase() {
        tryVerify(() => findChild(scene, "cameraVisor").sampledPixels !== null)
        tryVerify(() => findChild(scene, "towerGlow").sampledPixels !== null)
        tryVerify(() => findChild(scene, "walkwayLight0").sampledPixels !== null)
        tryCompare(findChild(scene, "cableSway"), "ready", true)
    }

    function test_masks_read_native_artwork_pixels_at_any_display_scale() {
        const camera = findChild(scene, "cameraVisor").sampledPixels
        const cameraIndex = (15 * 32 + 14) * 4
        compare(camera[cameraIndex], 187)
        compare(camera[cameraIndex + 1], 248)
        compare(camera[cameraIndex + 2], 248)

        const tower = findChild(scene, "towerGlow").sampledPixels
        const towerIndex = (10 * 64 + 17) * 4
        compare(tower[towerIndex], 0)
        compare(tower[towerIndex + 1], 58)
        compare(tower[towerIndex + 2], 69)

        const lamp = findChild(scene, "walkwayLight0").sampledPixels.find(p => p.x === 41 && p.y === 26)
        verify(lamp !== undefined)
        compare(lamp.r, 252)
        compare(lamp.g, 248)
        compare(lamp.b, 249)

        const cable = findChild(scene, "cableSway").strokes[0].find(p => p.x === 600 && p.y === 144)
        verify(cable !== undefined)
        compare(cable.color, Qt.rgba(0, 2 / 255, 2 / 255, 1))
    }

    function test_camera_overlay_matches_the_painted_lens_at_full_brightness() {
        const camera = findChild(scene, "cameraVisor")
        tryVerify(() => {
            const pixels = camera.getContext("2d").getImageData(
                Math.floor(14.5 * Screen.devicePixelRatio), Math.floor(15.5 * Screen.devicePixelRatio), 1, 1).data
            return pixels[0] === 187 && pixels[1] === 248 && pixels[2] === 248
        })
    }
}
