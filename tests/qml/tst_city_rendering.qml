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

    Canvas {
        id: skySampler
        width: 10
        height: 10
        opacity: 0
        readonly property url artwork: Qt.resolvedUrl("../../settings/sddm/charcoal-city/background.png")
        Component.onCompleted: loadImage(artwork)
    }

    function initTestCase() {
        tryVerify(() => findChild(scene, "cameraVisor").sampledPixels !== null)
        tryVerify(() => findChild(scene, "towerGlow").sampledPixels !== null)
        tryVerify(() => findChild(scene, "walkwayLight0").sampledPixels !== null)
        tryCompare(findChild(scene, "cableSway"), "ready", true)
    }

    function test_masks_read_native_artwork_pixels_at_any_display_scale() {
        const camera = findChild(scene, "cameraVisor").sampledPixels
        const cameraIndex = (13 * 32 + 17) * 4
        compare(camera[cameraIndex], 194)
        compare(camera[cameraIndex + 1], 248)
        compare(camera[cameraIndex + 2], 246)

        const tower = findChild(scene, "towerGlow").sampledPixels
        const towerIndex = (10 * 64 + 17) * 4
        compare(tower[towerIndex], 0)
        compare(tower[towerIndex + 1], 64)
        compare(tower[towerIndex + 2], 78)

        const lamp = findChild(scene, "walkwayLight0").sampledPixels.find(p => p.x === 41 && p.y === 26)
        verify(lamp !== undefined)
        compare(lamp.r, 254)
        compare(lamp.g, 250)
        compare(lamp.b, 249)

        const cable = findChild(scene, "cableSway").strokes[0].find(p => p.x === 600 && p.y === 144)
        verify(cable !== undefined)
        compare(cable.color, Qt.rgba(2 / 255, 2 / 255, 3 / 255, 1))
    }

    function test_camera_overlay_matches_the_painted_lens_at_full_brightness() {
        const camera = findChild(scene, "cameraVisor")
        tryVerify(() => {
            const pixels = camera.getContext("2d").getImageData(
                Math.floor(17.5 * Screen.devicePixelRatio), Math.floor(13.5 * Screen.devicePixelRatio), 1, 1).data
            return pixels[0] === 194 && pixels[1] === 248 && pixels[2] === 246
        })
    }

    function test_streetlamp_spill_is_warm_translucent_and_fades_downward() {
        const glow = findChild(scene, "streetLampGlow")
        tryVerify(() => glow.available)
        function pixel(x, y) {
            return glow.getContext("2d").getImageData(
                Math.floor((x + 0.5) * Screen.devicePixelRatio),
                Math.floor((y + 0.5) * Screen.devicePixelRatio), 1, 1).data
        }
        tryVerify(() => pixel(120, 20)[3] > 0)
        const center = pixel(120, 20)
        verify(center[0] > center[1] && center[1] > center[2])
        verify(center[3] > 60 && center[3] < 80, "The stronger spill must remain translucent")
        verify(pixel(90, 35)[3] > 30, "The spill must reach the window glass")
        verify(pixel(120, 69)[3] > 25, "The spill must remain visible at the cable")
        verify(glow.parent.z > findChild(scene, "cableSway").z,
               "Cable repainting must not cover the light")
        compare(pixel(0, 20)[3], 0)
        verify(pixel(120, 150)[3] < center[3])
        compare(glow.parent.objectName, "streetLamp")
        scene.frame = 1
        verify(glow.parent.opacity > 0.8)
        scene.frame = 17
        verify(glow.parent.opacity < 0.3, "The spill must share the lamp's flicker")
        scene.frame = 0
    }

    function test_beacon_sky_patch_does_not_copy_a_second_red_light() {
        tryVerify(() => skySampler.isImageLoaded(skySampler.artwork))
        const beacon = findChild(scene, "towerLight1")
        const ctx = skySampler.getContext("2d")
        ctx.save()
        ctx.scale(1 / Screen.devicePixelRatio, 1 / Screen.devicePixelRatio)
        ctx.drawImage(skySampler.artwork, beacon.modelData.skyX, beacon.modelData.skyY, 10, 10, 0, 0, 10, 10)
        const pixels = ctx.getImageData(0, 0, 10, 10).data
        ctx.restore()
        for (let i = 0; i < pixels.length; i += 4)
            verify(pixels[i] < pixels[i + 1] && pixels[i] < pixels[i + 2], "Sky sample contains red glow")
    }

    function test_cable_fittings_include_the_strap_between_the_wires() {
        const cables = findChild(scene, "cableSway")
        verify(cables.erasures.some(band => band.x === 506 && band.y <= 149 && band.y + band.height > 149),
            "The original hanging strap must be erased along with the wire")
        verify(cables.strokes[0].some(pixel => pixel.x === 506 && pixel.y === 149),
            "The hanging strap must move with the upper cable instead of leaving a fragment")
    }

    function test_cables_do_not_pick_up_dark_window_frame_blocks() {
        const cables = findChild(scene, "cableSway")
        for (let wire = 0; wire < 2; wire++) {
            for (let col = 540; col <= 610; col++) {
                const pixels = cables.strokes[wire].filter(pixel => pixel.x === col)
                compare(pixels.length, 2, "Wire must stay thin where it crosses a building frame")
            }
        }
    }
}
