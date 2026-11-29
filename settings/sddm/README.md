# Charcoal City login screen

This is a separate preset using the installed `sddm-astronaut-theme` and its Sakura login layout. The original theme stays intact. An 8 FPS clock drives opaque autumn leaves to the left at varied speeds, with upward, level and downward drift, gentle gusts and small irregular eddies near the bottom edge. Entry heights and swirl settings randomize on each re-entry. Each leaf has three tumble frames, four silhouettes, eight hues and fine pixel detail. Tower lights and the other rooftops’ red beacons fade fully dark between pulses in a six-second cycle, with staggered timing. The background is the unchanged pixel-art desktop wallpaper, rendered without smoothing. Beacon glow in the static image is covered by nearby sky samples within the QML scene. Artwork prompts are in [ARTWORK.md](ARTWORK.md).

Requires the Qt 6 SDDM greeter and Astronaut at `/usr/share/sddm/themes/sddm-astronaut-theme`. This system-wide preset is separate from the home-directory deployer and palette switcher.

Animation work is staged for video review. Stage 1 adds a stronger cyan glow that travels through the tower’s three light strips: 6 seconds from bottom to top, then 6 seconds back down. Pale cyan highlights and stepped halos make the moving light visible at full-scene size. Stage 2 adds a warm incandescent glow to the curved foreground streetlamp: one quick dimming tick, 2 seconds lit, a double tick, then 4 seconds lit before repeating. Each tick lasts 125 milliseconds. Stage 3 uses 12 pixel-art smoke sprite poses with a thin translucent outer fringe: the approved nine poses plus three detailed in-between poses. The main cloud body advances every 250 milliseconds in a 2.25-second loop. Each near-identical body/wisp pair splits that hold into two 125-millisecond poses, avoiding pauses at the added frames. White matte specks and enclosed pinholes have been repaired while retaining the cloud silhouettes. A small clean-sky patch covers the painted plume; the original roof and vent remain in place. All effects use the existing 8 FPS clock and unsmoothed pixels. Stage 4 switches four distant window groups on and off independently, with 40–71-second cycles and at least 14 seconds in either state. Unlit artwork patches match neighboring dark glass, frames and sills and remove the local amber spill. Their outer masonry edges are feathered into the original facade. Stage 5 gives the camera visor a five-second cyan dim-and-return pulse every 16 seconds, with a 35% minimum brightness and an 11-second steady interval. The pixel mask follows the luminous face while preserving the housing. Stage 6 gently sways the two foreground cables across their visible lengths, including the continuation to the right of the pipe-mounted fixing. Their ends stay fixed while their centers move by up to five native pixels, together on a shared 7-second wind cycle. A squared-sine taper reduces movement gradually toward the span ends. The wall pipes in the middle are background details: the cables sway continuously past them. The original wire pixels move in whole-pixel steps over narrow restored background strips.

Stage 7 adds slow brightness oscillation to the two amber walkway lamps. Each uses an eight-second cycle between 45% and 105% brightness, with a three-second offset between them. The second lamp also blinks three times near the middle of each loop: 125-millisecond dips at 3.5, 4 and 4.625 seconds, with uneven gaps. Their original pixel detail and warm reflected light animate together. Dim states blend toward cool unlit glass and railings, retaining ambient color instead of darkening the amber pixels toward black. Cool architecture outside the light spill stays unchanged.

Render a 12-second preview of the current QML scene, plus tower, streetlamp, smoke, background-window, camera, cable and walkway-light close-ups (requires Qt 6 QtTest and FFmpeg):

```sh
python scripts/preview_sddm.py /tmp/charcoal-city.mp4
```

The preview captures the animated artwork without the Astronaut login form and does not install or activate the theme.

The home-directory deployer also sets the pixel-art desktop wallpaper and a matching static Hyprlock background, with blur disabled. Hyprlock keeps its existing PAM authentication setup. The full scene animates in SDDM; Hyprlock uses the shared still image. Hyprlock supports still image backgrounds, [without image animation](https://wiki.hypr.land/hypr-ecosystem/user/hyprlock/#general-remarks), so the QML animation is limited to the login screen.

Copy the preset from the repository root:

```sh
sudo cp -r settings/sddm/charcoal-city /usr/share/sddm/themes/
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/charcoal-city
```

After checking the preview, back up `/etc/sddm.conf` and change only its `[Theme]` section's `Current` entry to `charcoal-city`. Existing DPI, input and authentication settings should remain as they are. Activation takes effect at the next login screen; restarting SDDM closes the current desktop session.

To revert, change `Current` back to `sddm-astronaut-theme`. Its selected Sakura preset is untouched.

Run the motion checks without opening desktop windows:

```sh
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tests/qml
```
