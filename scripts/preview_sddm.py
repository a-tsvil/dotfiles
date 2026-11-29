#!/usr/bin/env python3
"""Render the actual QML scene as a 12-second video and effect close-ups."""
from pathlib import Path
import os
import subprocess
import sys
import tempfile


def main():
    output = Path(sys.argv[1] if len(sys.argv) > 1 else '/tmp/charcoal-city.mp4').resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    theme = Path(__file__).resolve().parents[1] / 'settings/sddm/charcoal-city'
    with tempfile.TemporaryDirectory(prefix='city-preview-') as directory:
        work = Path(directory)
        harness = work / 'tst_capture.qml'
        harness.write_text('''import QtQuick
import QtQuick.Window
import QtTest
import "%s"

TestCase {
    width: 1672
    height: 941
    visible: true
    when: windowShown
    LeafDrift { id: scene; anchors.fill: parent; animated: false }
    function test_capture() {
        const glow = findChild(scene, "towerGlow")
        tryVerify(() => glow.maskedPixels > 0)
        verify(glow.maskedPixels < 2000, "Mask must cover only the tower lights: " + glow.maskedPixels)
        const smoke = findChild(scene, "smoke")
        tryCompare(smoke, "ready", true)
        tryCompare(findChild(scene, "windowLight1"), "ready", true)
        tryVerify(() => findChild(scene, "cameraVisor").maskedPixels > 0)
        for (let index = 0; index < 2; index++)
            tryVerify(() => findChild(scene, "walkwayLight" + index).maskedPixels > 0)
        const cables = findChild(scene, "cableSway")
        tryCompare(cables, "ready", true)
        verify(cables.inkCount >= 2500)
        verify(cables.erasures.length >= 2500)
        compare(cables.erasures.filter(band => band.x === 580 && band.height === 9).length, 2,
                "Both original wire fringes must be covered by the clean background")
        for (let frame = 0; frame < 96; frame++) {
            scene.frame = frame
            wait(20)
            if (frame === 32) {
                const lamp = findChild(scene, "walkwayLight0")
                const spill = lamp.sampledPixels.find(p => p.weight > 0.99
                    && p.r > p.g + 20 && p.offB > p.b + 30 && p.b < 140)
                verify(spill !== undefined, "The dim state needs a cool ambient background")
                tryVerify(() => lamp.getContext("2d").getImageData(
                    Math.floor((spill.x + 0.5) * Screen.devicePixelRatio),
                    Math.floor((spill.y + 0.5) * Screen.devicePixelRatio), 1, 1).data[2] > spill.b + 10,
                    5000, "Dimming must reveal ambient blue instead of multiplying it toward black")
            }
            let saved = false
            verify(scene.grabToImage(shot => {
                verify(shot.saveToFile("%s/frame-" + String(frame).padStart(3, "0") + ".png"))
                saved = true
            }, Qt.size(scene.width, scene.height)))
            tryVerify(() => saved)
        }
    }
}
''' % (theme.as_uri(), work.as_posix()))
        environment = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software')
        subprocess.run(['/usr/lib/qt6/bin/qmltestrunner', '-input', str(harness)],
                       env=environment, check=True)
        assert len(list(work.glob('frame-*.png'))) == 96, 'Missing rendered frames'
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-framerate', '8',
                        '-i', str(work / 'frame-%03d.png'),
                        '-vf', 'scale=1672:941:flags=neighbor,pad=ceil(iw/2)*2:ceil(ih/2)*2',
                        '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p',
                        '-movflags', '+faststart', str(output)], check=True)
        closeup = output.with_stem(output.stem + '-tower')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(output),
                        '-vf', 'crop=160:360:490:90,scale=480:1080:flags=neighbor',
                        '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p',
                        '-movflags', '+faststart', str(closeup)], check=True)
        print(output)
        print(closeup)
        lamp = output.with_stem(output.stem + '-lamp')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(output),
                        '-vf', 'crop=200:140:890:690,scale=800:560:flags=neighbor',
                        '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p',
                        '-movflags', '+faststart', str(lamp)], check=True)
        print(lamp)
        smoke = output.with_stem(output.stem + '-smoke')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(output),
                        '-vf', 'crop=220:240:880:140,scale=660:720:flags=neighbor',
                        '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p',
                        '-movflags', '+faststart', str(smoke)], check=True)
        print(smoke)
        windows = output.with_stem(output.stem + '-windows')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(output),
                        '-vf', 'crop=360:370:180:240,scale=720:740:flags=neighbor',
                        '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p',
                        '-movflags', '+faststart', str(windows)], check=True)
        print(windows)
        camera = output.with_stem(output.stem + '-camera')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(output),
                        '-vf', 'crop=140:140:1370:120,scale=700:700:flags=neighbor',
                        '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p',
                        '-movflags', '+faststart', str(camera)], check=True)
        print(camera)
        cables = output.with_stem(output.stem + '-cables')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(output),
                        '-vf', 'crop=1672:222:0:720,scale=1672:222:flags=neighbor',
                        '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p',
                        '-movflags', '+faststart', str(cables)], check=True)
        print(cables)
        walkway = output.with_stem(output.stem + '-walkway')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(output),
                        '-vf', 'crop=320:200:340:570,scale=960:600:flags=neighbor',
                        '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p',
                        '-movflags', '+faststart', str(walkway)], check=True)
        print(walkway)


if __name__ == '__main__':
    main()
