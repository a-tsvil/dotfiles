import QtQuick
import QtTest
import "../../settings/sddm/charcoal-city"

TestCase {
    name: "CityMotion"

    LeafDrift {
        id: scene
        width: 1920
        height: 1080
        visible: false
    }

    function init() {
        scene.frame = 0
    }

    function test_wallpaper_loads_with_crisp_pixels() {
        const wallpaper = findChild(scene, "wallpaper")
        tryCompare(wallpaper, "status", Image.Ready)
        compare(wallpaper.smooth, false)
        compare(wallpaper.mipmap, false)
        compare(wallpaper.fillMode, Image.PreserveAspectCrop)
    }

    function test_sideways_pixel_steps() {
        const leaf = findChild(scene, "leaf0")
        scene.frame = 32
        const x = leaf.x
        const y = leaf.y
        scene.frame = 36
        verify(leaf.x < x, "Leaves must blow from right to left")
        verify(Math.abs(leaf.x - x) > Math.abs(leaf.y - y))
        compare(leaf.x % scene.pixel, 0)
        compare(leaf.y % scene.pixel, 0)
        compare(leaf.rotation % 90, 0)
    }

    function test_leaf_drift_has_no_sudden_turns_or_large_steps() {
        const leaf = findChild(scene, "leaf0")
        scene.frame = 40
        const x = leaf.x, y = leaf.y, angle = leaf.rotation
        scene.frame = 41
        verify(Math.abs(leaf.x - x) <= 8 * scene.pixel)
        verify(Math.abs(leaf.y - y) <= 4 * scene.pixel)
        compare(leaf.rotation, angle)
    }

    function test_leaves_stay_at_the_bottom_and_keep_fine_opaque_pixels() {
        compare(scene.pixel, 2)
        for (let frame = 0; frame < 96; frame++) {
            scene.frame = frame
            for (let i = 0; i < 12; i++) {
                const leaf = findChild(scene, "leaf" + i)
                compare(leaf.opacity, 1)
                verify(leaf.y >= scene.height * 0.81)
                verify(leaf.y < scene.height)
            }
        }
    }

    function test_leaves_have_three_frames_and_varied_forms_and_hues() {
        const leaf = findChild(scene, "leaf0")
        const frames = []
        for (const frame of [0, 4, 8]) {
            scene.frame = frame
            frames.push(JSON.stringify(leaf.rows))
        }
        compare(new Set(frames).size, 3)
        const other = findChild(scene, "leaf1")
        verify(JSON.stringify(leaf.rows) !== JSON.stringify(other.rows))
        verify(leaf.leafColor.toString() !== other.leafColor.toString())
    }

    function test_leaf_groups_repeat_exactly_at_the_video_boundary() {
        function states(frame) {
            scene.frame = frame
            const result = []
            for (let i = 0; i < 12; i++) {
                const leaf = findChild(scene, "leaf" + i)
                result.push(JSON.stringify([leaf.family, leaf.x, leaf.y, leaf.rows,
                    leaf.leafColor.toString(), leaf.rotation]))
            }
            return result.sort().join(";")
        }
        const start = states(0)
        verify(states(95) !== start, "The final frame must still advance normally")
        compare(states(96), start)
        compare(states(192), start)
    }

    function test_leftward_wind_has_varied_speeds_and_up_flat_down_paths() {
        const fast = findChild(scene, "leaf2"), slow = findChild(scene, "leaf0")
        verify(fast.lifetime < slow.lifetime)
        compare(findChild(scene, "leaf0").verticalTrend, -1)
        compare(findChild(scene, "leaf1").verticalTrend, 0)
        compare(findChild(scene, "leaf2").verticalTrend, 1)
    }

    function test_leaf_travel_keeps_the_faster_clock_and_a_separate_tumble_clock() {
        const leaf = findChild(scene, "leaf0")
        scene.frame = 20
        compare(leaf.phase, (45 + leaf.spawnOffset) % leaf.lifetime)
        compare(leaf.animationFrame, Math.floor(20 / 4) % 3)
    }

    function test_four_leaves_travel_thirty_percent_faster_and_still_repeat() {
        let fastCount = 0
        for (let i = 0; i < 12; i++) {
            const leaf = findChild(scene, "leaf" + i)
            const expectedScale = leaf.family === 2 || leaf.family === 4 ? 1.3 : 1
            compare(leaf.travelScale, expectedScale)
            if (leaf.travelScale > 1) fastCount++
            scene.frame = 0
            const x = leaf.x, progress = leaf.windProgress
            scene.frame = 8
            const normalTravel = (scene.width + 2 * leaf.margin) * (leaf.windProgress - progress)
            verify(Math.abs((x - leaf.x) - normalTravel * expectedScale) <= 2 * scene.pixel,
                "Leaf " + i + ": actual=" + (x - leaf.x) + ", expected=" + normalTravel * expectedScale)
        }
        compare(fastCount, 4)
    }

    function test_leaf_paths_bend_visibly_within_the_video() {
        const leaf = findChild(scene, "leaf1")
        const heights = []
        for (let frame = 0; frame < 96; frame++) {
            scene.frame = frame
            heights.push(leaf.y)
        }
        verify(Math.max(...heights) - Math.min(...heights) > scene.height * 0.08)
        verify(Math.max(...heights.slice(1, -1)) > Math.max(heights[0], heights[95])
                || Math.min(...heights.slice(1, -1)) < Math.min(heights[0], heights[95]),
            "A leaf must visibly curve down then back up within twelve seconds")
    }

    function test_gusts_keep_leaves_moving_left_without_teleporting() {
        const leaf = findChild(scene, "leaf0")
        scene.frame = 0
        let x = leaf.x
        for (let frame = 1; frame < 96; frame++) {
            scene.frame = frame
            verify(leaf.x <= x)
            verify(x - leaf.x <= 8 * scene.pixel)
            x = leaf.x
        }
    }

    function test_tower_lights_fade_fully_off_and_reach_full_brightness() {
        const light = findChild(scene, "towerLight0")
        scene.frame = 0
        const initial = light.brightness
        compare(initial, 0)
        scene.frame = 12
        compare(light.brightness, 1)
        scene.frame = 36
        compare(light.brightness, 0)
        for (let index = 0; index < 5; index++) {
            const beacon = findChild(scene, "towerLight" + index)
            let darkFrames = 0, peak = 0
            for (let frame = 0; frame < 48; frame++) {
                scene.frame = frame
                if (beacon.brightness === 0) darkFrames++
                peak = Math.max(peak, beacon.brightness)
            }
            verify(darkFrames >= 23)
            verify(peak > 0.99)
        }
    }

    function test_blue_tower_glow_travels_bottom_top_and_back() {
        const glow = findChild(scene, "towerGlow")
        scene.frame = 0
        compare(glow.scanY, glow.height - 1)
        verify(glow.brightnessAt(249) > 3)
        verify(glow.brightnessAt(27) >= 0.45 && glow.brightnessAt(27) < 0.46)
        scene.frame = 24
        verify(glow.brightnessAt(148) > 3.8)
        scene.frame = 48
        compare(glow.scanY, 0)
        verify(glow.brightnessAt(27) > 3)
        verify(glow.brightnessAt(249) >= 0.45 && glow.brightnessAt(249) < 0.46)
        scene.frame = 72
        verify(glow.brightnessAt(148) > 3.8)
        scene.frame = 96
        compare(glow.scanY, glow.height - 1)
        let previous = glow.scanY
        for (let frame = 1; frame <= 96; frame++) {
            scene.frame = frame
            verify(Math.abs(glow.scanY - previous) < 10)
            verify(frame <= 48 ? glow.scanY <= previous : glow.scanY >= previous)
            previous = glow.scanY
        }
        compare(glow.smooth, false)
        compare(glow.scale, scene.backgroundScale)
    }

    function test_smoke_uses_twelve_poses_with_fixed_registration() {
        const smoke = findChild(scene, "smoke")
        const sprite = findChild(smoke, "smokeSprite")
        const viewport = findChild(smoke, "smokeViewport")
        tryCompare(sprite, "status", Image.Ready)
        const poses = new Set()
        let previousPose = -1
        for (let frame = 0; frame < 18; frame++) {
            scene.frame = frame
            verify(smoke.animationFrame === previousPose || smoke.animationFrame === previousPose + 1)
            previousPose = smoke.animationFrame
            poses.add(sprite.x + "," + sprite.y)
            verify(sprite.x <= 0 && sprite.x >= -2 * viewport.width)
            verify(sprite.y <= 0 && sprite.y >= -3 * viewport.height)
            compare(viewport.x, -9)
            compare(viewport.y, -7)
        }
        compare(poses.size, 12)
        scene.frame = 18
        compare(smoke.animationFrame, 0)
        compare(findChild(smoke, "smokeBillow"), null)
        compare(sprite.smooth, false)
        compare(sprite.mipmap, false)
        compare(smoke.scale, scene.backgroundScale)
    }

    function test_smoke_has_even_main_body_timing_including_cycle_boundary() {
        const smoke = findChild(scene, "smoke")
        // These pairs have identical main-body pixels in the sprite atlas.
        const bodies = [0, 0, 1, 2, 3, 3, 4, 5, 6, 6, 7, 8]
        let previous = -1, duration = 0, transitions = 0
        for (let frame = 0; frame <= 36; frame++) {
            scene.frame = frame
            const body = bodies[smoke.animationFrame]
            if (body !== previous) {
                if (previous >= 0) compare(duration, 2, "Every cloud body must advance after 250 ms")
                duration = 0
                transitions++
            }
            duration++
            previous = body
        }
        compare(transitions, 19)
        compare(smoke.animationFrame, 0)
    }

    function test_smoke_poses_keep_tip_fixed_without_squeezing_the_artwork() {
        const smoke = findChild(scene, "smoke")
        const viewport = findChild(smoke, "smokeViewport")
        const tip = 143 * viewport.width / 486
        for (let frame = 0; frame < 18; frame++) {
            scene.frame = frame
            const mapped = viewport.mapToItem(smoke, tip, 0)
            verify(Math.abs(mapped.x - (viewport.x + tip)) < 0.001)
            compare(mapped.y, viewport.y)
            compare(viewport.scale, 1)
            compare(viewport.transform.length, 0)
        }
    }

    function test_background_windows_switch_independently_at_staggered_times() {
        const initial = [true, false, true, false]
        const changes = [24, 40, 72, 88]
        for (let index = 0; index < 4; index++) {
            const light = findChild(scene, "windowLight" + index)
            scene.frame = 0
            compare(light.lit, initial[index])
            scene.frame = changes[index] - 1
            compare(light.lit, initial[index])
            scene.frame = changes[index]
            compare(light.lit, !initial[index])
            compare(light.opacity, light.lit ? 0 : 1)
            compare(light.smooth, false)
        }
        const windows = findChild(scene, "windowLights")
        compare(windows.scale, scene.backgroundScale)
        const point = findChild(scene, "windowLight0").mapToItem(scene, 0, 0)
        verify(Math.abs(point.x - ((scene.width - 1672 * windows.scale) / 2 + 338 * windows.scale)) < 0.001)
        verify(Math.abs(point.y - ((scene.height - 941 * windows.scale) / 2 + 304 * windows.scale)) < 0.001)
    }

    function test_background_windows_hold_each_state_without_flickering() {
        const lights = [0, 1, 2, 3].map(i => findChild(scene, "windowLight" + i))
        const previous = lights.map(light => light.lit)
        const lastChange = [-1, -1, -1, -1]
        const counts = [0, 0, 0, 0]
        for (let frame = 1; frame <= 1200; frame++) {
            scene.frame = frame
            for (let index = 0; index < lights.length; index++) {
                const lit = lights[index].lit
                if (lit !== previous[index]) {
                    if (lastChange[index] >= 0)
                        verify(frame - lastChange[index] >= 14 * 8, "Window states must last at least 14 seconds")
                    lastChange[index] = frame
                    counts[index]++
                }
                previous[index] = lit
            }
        }
        for (const count of counts) verify(count >= 3)
    }

    function test_camera_visor_dims_slowly_and_keeps_a_long_steady_interval() {
        const visor = findChild(scene, "cameraVisor")
        for (const phase of [0, 31, 32, 72, 100, 127, 128]) {
            scene.frame = phase / 1.2
            compare(visor.brightness, 1)
        }
        scene.frame = 52 / 1.2
        verify(Math.abs(visor.brightness - 0.35) < 0.0001)
        let previous = 1, steadyFrames = 0
        for (let frame = 0; frame <= 128 / 1.2; frame++) {
            scene.frame = frame
            verify(visor.brightness >= 0.3499 && visor.brightness <= 1)
            verify(Math.abs(visor.brightness - previous) < 0.062)
            if (visor.brightness === 1) steadyFrames++
            previous = visor.brightness
        }
        verify(steadyFrames >= 73)
        compare(visor.smooth, false)
        compare(visor.scale, scene.backgroundScale)
        const point = visor.mapToItem(scene, 0, 0)
        verify(Math.abs(point.x - ((scene.width - 1672 * visor.scale) / 2 + 1238 * visor.scale)) < 0.001)
        verify(Math.abs(point.y - ((scene.height - 941 * visor.scale) / 2 + 158 * visor.scale)) < 0.001)
    }

    function test_cables_keep_their_attachments_fixed_with_small_pixel_steps() {
        const cables = findChild(scene, "cableSway")
        const columns = [0, 160, 322, 645, 670, 915, 1160, 1218, 1444, 1671]
        const previous = [columns.map(() => 0), columns.map(() => 0), columns.map(() => 0)]
        for (let frame = 0; frame <= 288; frame++) {
            scene.frame = frame
            for (let wire = 0; wire < 3; wire++) {
                compare(cables.offsetAt(wire, 0), 0)
                compare(cables.offsetAt(wire, 1671), 0)
                compare(cables.offsetAt(wire, 1160), 0)
                compare(cables.offsetAt(wire, 1218), 0)
                for (let index = 0; index < columns.length; index++) {
                    const offset = cables.offsetAt(wire, columns[index])
                    if (wire === 1) compare(offset, cables.offsetAt(0, columns[index]))
                    compare(offset % 1, 0)
                    verify(Math.abs(offset) <= 5)
                    verify(Math.abs(offset - previous[wire][index]) <= 1)
                    previous[wire][index] = offset
                }
            }
        }
        scene.frame = 12
        compare(cables.offsetAt(0, 580), 5)
        compare(cables.offsetAt(0, 645), 5)
        compare(cables.offsetAt(0, 670), 5)
        compare(cables.offsetAt(1, 645), 5)
        compare(cables.offsetAt(1, 670), 5)
        compare(cables.offsetAt(2, 1444), 5)
        scene.frame = 36
        compare(cables.offsetAt(0, 580), -5)
        scene.frame = 24
        compare(cables.offsetAt(0, 322), 0)
        compare(cables.offsetAt(1, 322), 0)
        compare(cables.smooth, false)
        compare(cables.scale, scene.backgroundScale)
    }

    function test_cables_do_not_jump_when_the_twelve_second_video_repeats() {
        const cables = findChild(scene, "cableSway")
        scene.frame = 95
        const last = [0, 1, 2].map(wire => Array.from({length: 1672}, (_, col) => cables.offsetAt(wire, col)))
        scene.frame = 0
        for (let wire = 0; wire < 3; wire++) {
            for (let col = 0; col < 1672; col++)
                verify(Math.abs(cables.offsetAt(wire, col) - last[wire][col]) <= 1,
                    "Video repeat must be a normal one-pixel step, not a reset mid-sway")
        }
    }

    function test_cable_sway_tapers_gently_toward_each_fixing() {
        const cables = findChild(scene, "cableSway")
        scene.frame = 12
        for (const span of [[0, 1160], [1218, 1671]]) {
            const wire = span[0] === 1218 ? 2 : 0
            const length = span[1] - span[0]
            let previous = 0
            for (let step = 0; step <= 10; step++) {
                const distance = Math.round(length * step / 20)
                const left = cables.offsetAt(wire, span[0] + distance)
                const right = cables.offsetAt(wire, span[1] - distance)
                compare(left, right)
                verify(left >= previous)
                if (step <= 2) compare(left, 0)
                previous = left
            }
            compare(previous, 5)
        }
    }

    function test_walkway_lights_breathe_slowly_with_staggered_glow() {
        const lamps = [0, 1].map(i => findChild(scene, "walkwayLight" + i))
        const previous = lamps.map(lamp => lamp.baseBrightness)
        for (let frame = 0; frame <= 128; frame++) {
            scene.frame = frame
            for (let i = 0; i < lamps.length; i++) {
                verify(lamps[i].baseBrightness >= 0.4499 && lamps[i].baseBrightness <= 1.0501)
                verify(Math.abs(lamps[i].baseBrightness - previous[i]) < 0.030)
                previous[i] = lamps[i].baseBrightness
            }
        }
        scene.frame = 0
        verify(Math.abs(lamps[0].brightness - 1.05) < 0.0001)
        verify(Math.abs(lamps[0].brightness - lamps[1].brightness) > 0.4)
        scene.frame = 32
        verify(Math.abs(lamps[0].brightness - 0.45) < 0.0001)
        scene.frame = 64
        verify(Math.abs(lamps[0].brightness - 1.05) < 0.0001)
        compare(lamps[0].smooth, false)
        compare(findChild(scene, "walkwayLights").scale, scene.backgroundScale)
    }

    function test_second_walkway_lamp_blinks_three_times_with_uneven_gaps() {
        const first = findChild(scene, "walkwayLight0")
        const second = findChild(scene, "walkwayLight1")
        const blinks = []
        for (let frame = 0; frame < 128; frame++) {
            scene.frame = frame
            compare(first.blink, false)
            compare(first.brightness, first.baseBrightness)
            if (second.blink) {
                blinks.push(frame)
                verify(Math.abs(second.brightness / second.baseBrightness - 0.22) < 0.0001)
            } else {
                compare(second.brightness, second.baseBrightness)
            }
        }
        compare(JSON.stringify(blinks), JSON.stringify([28, 32, 37, 92, 96, 101]))
    }

    function test_streetlamp_single_tick_two_seconds_double_tick_four_seconds() {
        const lamp = findChild(scene, "streetLamp")
        const ticks = []
        for (let frame = 0; frame < 104; frame++) {
            scene.frame = frame
            if (lamp.brightness < 0.3) ticks.push(frame)
            else verify(lamp.brightness > 0.8)
            verify(lamp.brightness > 0.2, "The lamp must retain a faint warm glow")
        }
        compare(JSON.stringify(ticks), JSON.stringify([0, 17, 19, 52, 69, 71]))
        compare(lamp.smooth, false)
        compare(lamp.scale, scene.backgroundScale)
    }

    function test_other_towers_have_pulsing_red_beacons() {
        for (const index of [3, 4]) {
            const light = findChild(scene, "towerLight" + index)
            verify(light !== null)
            compare(light.color.toString(), "#7d1c26")
            scene.frame = 0
            const initial = light.brightness
            scene.frame = 12
            verify(Math.abs(light.brightness - initial) > 0.1)
        }
    }
}
