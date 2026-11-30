# Charcoal City login screen

The streetlamp casts a translucent warm spill below its glass. The light widens across the windows and fades down the facade, sharing the lamp's existing flicker. It is composited over the moving cables so they also receive the warm light.

[Watch the final baked background](charcoal-city/background.mp4) — 12 seconds, 1672×942, H.264, about 1.2 MB. The clip shows the animated scene; SDDM draws the login form separately.

The login screen uses the installed `sddm-astronaut-theme` Sakura layout with a single looping video background. All scene layers are baked into `charcoal-city/background.mp4`: smoke, tower glow, camera visor, streetlamp, walkway lights, windows, cables and autumn leaves. SDDM plays the approved 12-second, 8 FPS H.264 clip; it does not execute the scene's Canvas overlays. The whole image scales and crops together on HiDPI and differently sized displays. Cable sway uses a six-second cycle so it completes twice per video loop without resetting mid-motion. Leaves travel at 2.25× the original speed, following visible curved gusts near the bottom of the screen; their pixel shapes and colors are preserved. Four of the twelve leaves travel another 30% faster horizontally. Staggered matching leaf groups and loop-aligned tumble frames make the twelve-second leaf animation seamless.

Requires Qt 6 SDDM, Astronaut at `/usr/share/sddm/themes/sddm-astronaut-theme`, and the Qt Multimedia FFmpeg backend (`qt6-multimedia-ffmpeg` on Arch). Video playback uses Astronaut's existing player and infinite-loop setting. Login fields, session selection and authentication stay upstream.

Hyprlock uses the matching `background.png` still image, with blur disabled and the existing PAM setup. Its image backgrounds [do not support animation](https://wiki.hypr.land/hypr-ecosystem/user/hyprlock/#general-remarks).

The QML scene and native assets remain in the repository for authoring and rebaking. Their full source timelines are longer than the shipped clip; playback repeats the same baked frames. The camera's source clock runs 20% faster than the original: a 13⅓-second cycle with a 4⅙-second dim-and-return pulse. The second walkway lamp has three unevenly spaced 125-millisecond blinks near the middle of its eight-second cycle. Artwork and editing prompts are in [ARTWORK.md](ARTWORK.md).

Render a new video and close-ups using QtTest and FFmpeg, then replace the runtime clip after reviewing it:

```sh
QT_SCALE_FACTOR=1 python scripts/preview_sddm.py /tmp/charcoal-city.mp4
cp /tmp/charcoal-city.mp4 settings/sddm/charcoal-city/background.mp4
```

The renderer captures the complete scene without the login form. It uses item captures and normalizes their resolution, avoiding cropped HiDPI screenshots.

Back up the existing installed theme, then copy the preset from the repository root:

```sh
sudo cp -a settings/sddm/charcoal-city/. /usr/share/sddm/themes/charcoal-city/
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/charcoal-city
```

The preset uses an absolute video path under that installation directory. For a fresh installation, back up `/etc/sddm.conf` and set only `[Theme]` → `Current=charcoal-city`. Preserve existing DPI, input and authentication settings. The update appears at the next login screen; restarting SDDM closes the current desktop session.

To revert, change `Current` back to `sddm-astronaut-theme`. Its Sakura preset is untouched.

Run source-animation, HiDPI sampling and video decode/loop checks:

```sh
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tests/qml
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_SCALE_FACTOR=2 /usr/lib/qt6/bin/qmltestrunner -input tests/qml
```
