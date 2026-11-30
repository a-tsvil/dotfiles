# Original wallpaper: final ultrawide export

Source: `amber-district-hl2-pixel.png` (1672 × 941).
Final output: `amber-district-hl2-pixel-original-crop-3440x1440-sharp.png` (3440 × 1440).

This export includes the tower-edge wall-panel repair, localized camera relocation to the projecting rib, subdued antenna lights, and localized left-parapet/rooftop-enclosure cleanup from the current source image. It was rebuilt with the same crop and sharpening recipe after these edits.

The original pixel-art wallpaper is enlarged with Lanczos3, center-cropped to the monitor resolution, and mildly sharpened in luminance. It retains the visible area of the original's centered cover rendering on a 3440 × 1440 display, within integer-pixel rounding. No generation, outpainting, or stretching to a different aspect ratio is involved. Resizing does not add new illustrated detail.

Enlarging the original to 3440 pixels wide gives a 3440 × 1936 image. Removing 248 rows from both top and bottom gives the native 3440 × 1440 viewport. The sharpening pass uses a small radius, zero gain in flat regions, and capped brightening/darkening.

Only the original source and final export are retained. Earlier outpainting experiments, enlarged masters, and the unsharpened crop are intermediate pieces and are omitted.

## Reproduce

Run from this directory with libvips installed. Intermediate files are created in a temporary directory and removed on exit.

```sh
(
    workdir=$(mktemp -d) || exit 1
    trap 'rm -rf -- "$workdir"' EXIT
    vips resize amber-district-hl2-pixel.png "$workdir/enlarged.png" 2.0574162679425836 --kernel lanczos3 &&
    vips crop "$workdir/enlarged.png" "$workdir/crop.png" 0 248 3440 1440 &&
    vips sharpen "$workdir/crop.png" amber-district-hl2-pixel-original-crop-3440x1440-sharp.png --sigma 0.7 --x1 1 --y2 3 --y3 3 --m1 0 --m2 1.2
)
```

Original PNG SHA-256:

```text
35d88e19faafbcf5a01a60513e52b2e1378fd89b942bec4fe5a78892b6bd0ab8
```

Select the final export in a monitor-specific `wallpaper` block in `~/.config/hypr/hyprpaper.local.conf`; see `examples/hyprpaper.local.conf` at the repository root. The shared desktop fallback, lock screen, and login artwork continue to use the original image.
