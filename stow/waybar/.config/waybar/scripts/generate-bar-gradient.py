#!/usr/bin/env python3
"""Render the bar's UI gradient with dithering before 8-bit quantization."""

from pathlib import Path
import argparse
import colorsys
import random
import struct
import sys
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parents[5]))
from scripts import themes


def chunk(kind, data):
    return (
        struct.pack('!I', len(data)) + kind + data
        + struct.pack('!I', zlib.crc32(kind + data) & 0xffffffff)
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--theme', choices=themes.PRESETS, default=themes.DEFAULT)
    args = parser.parse_args()
    width, height = 3840, 96
    # A soft amber glow at the left fades through teal into the original dark end.
    stops = (
        (0.0, (48.5, 36.5, 24.5)),
        (0.25, (9.5, 42.6, 58.1)),
        (0.5, (15.3, 29.0, 30.7)),
        (1.0, (15.3, 16.3, 11.6)),
    )
    if args.theme != themes.DEFAULT:
        colors = themes.palette(args.theme)
        background = themes.rgb(colors['background'])
        stops = []
        for position, role, lift, saturation in [(0.0, 'accent', 25, 0.5), (0.25, 'blue', 35, 0.65),
                                                  (0.5, 'cyan', 12, 0.4)]:
            hue = colorsys.rgb_to_hsv(*themes.rgb(colors[role]))[0]
            # Preserve the accent hue instead of pulling it toward the background's gray.
            color = colorsys.hsv_to_rgb(hue, saturation, min(255, max(background) + lift))
            stops.append((position, color))
        stops.append((1.0, background))
    columns = []
    for x in range(width):
        position = x / (width - 1)
        segment = 0
        while segment < len(stops) - 2 and position > stops[segment + 1][0]:
            segment += 1
        start, start_color = stops[segment]
        end, end_color = stops[segment + 1]
        fraction = (position - start) / (end - start)
        columns.append(tuple(
            a + (b - a) * fraction
            for a, b in zip(start_color, end_color)
        ))

    rng = random.Random(17)
    pixels = bytearray()
    for _ in range(height):
        pixels.append(0)  # PNG scanline filter: none.
        for color in columns:
            # One shared threshold preserves neutral color relationships.
            threshold = rng.random()
            pixels.extend(int(channel + threshold) for channel in color)

    png = b'\x89PNG\r\n\x1a\n'
    png += chunk(b'IHDR', struct.pack('!2I5B', width, height, 8, 2, 0, 0, 0))
    png += chunk(b'IDAT', zlib.compress(pixels, 9))
    png += chunk(b'IEND', b'')
    filename = 'bar-gradient.png' if args.theme == themes.DEFAULT else 'bar-gradient-' + args.theme + '.png'
    output = Path(__file__).resolve().parents[1] / 'themes' / filename
    output.write_bytes(png)
    print(output)


if __name__ == '__main__':
    main()
