#!/usr/bin/env python3
"""Bake the Nord harbor QML scene into a seamless 24-second SDDM video."""
from pathlib import Path
import os
import subprocess
import sys
import tempfile


def main():
    output = Path(sys.argv[1] if len(sys.argv) > 1 else '/tmp/nord-harbor.mp4').resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    theme = Path(__file__).resolve().parents[1] / 'settings/sddm/nord-harbor'
    with tempfile.TemporaryDirectory(prefix='harbor-preview-') as directory:
        work = Path(directory)
        (work / 'tst_capture.qml').write_text('''import QtQuick
import QtTest
import "%s"
TestCase {
    width: 1672; height: 941
    visible: true; when: windowShown
    Harbor { id: scene; animated: false }
    function test_capture() {
        tryCompare(scene, "ready", true)
        compare(scene.strands.length, 6)
        for (let frame = 0; frame < 384; frame++) {
            scene.frame = frame / 2
            wait(25)
            let saved = false
            verify(scene.grabToImage(shot => {
                verify(shot.saveToFile("%s/frame-" + String(frame).padStart(3,"0") + ".bmp"))
                saved = true
            }, Qt.size(1672, 941)))
            tryVerify(() => saved)
        }
    }
}
''' % (theme.as_uri(), work.as_posix()))
        subprocess.run(['/usr/lib/qt6/bin/qmltestrunner', '-input', str(work)], check=True,
                       env=dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software', QT_SCALE_FACTOR='1'))
        assert len(list(work.glob('frame-*.bmp'))) == 384, 'Missing rendered frames'
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-framerate', '16', '-i', str(work / 'frame-%03d.bmp'),
                        '-vf', 'pad=1672:942:0:0', '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p',
                        '-movflags', '+faststart', str(output)], check=True)
        for name, crop in [('water', 'crop=900:210:770:731'), ('rigging', 'crop=800:260:400:100'),
                           ('smoke', 'crop=210:210:530:50'), ('tower', 'crop=120:350:1300:60')]:
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(output), '-vf', crop,
                            '-c:v', 'libx264', '-crf', '16', '-pix_fmt', 'yuv420p',
                            str(output.with_stem(output.stem + '-' + name))], check=True)
        print(output)


if __name__ == '__main__':
    main()
