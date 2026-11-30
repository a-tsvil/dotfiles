# Assets and themes

- Additional desktop palettes are adapted from [Catppuccin Mocha](https://github.com/catppuccin/palette), [Dracula](https://github.com/dracula/dracula-theme), [Gruvbox](https://github.com/morhetz/gruvbox), [Nord](https://www.nordtheme.com/docs/colors-and-palettes/), and [Tokyo Night](https://github.com/folke/tokyonight.nvim). Derived surface/selection colors and brighter muted text adapt these palettes to the shared desktop layouts; these are not official application ports.

- Amber District wallpaper: AI-edited from a photograph by [Mohammadreza Charkhgard on Unsplash](https://unsplash.com/photos/building-window-glowing-with-warm-orange-light-at-night-C7V1NvzL2Sw). The distributed file is the final gray concrete / orange windows cityscape, refined with OpenAI's built-in image generation tool. [Unsplash license](https://unsplash.com/license).
- Charcoal Orange palettes, UI styles, and dithered gradient were assembled for this desktop. `stow/waybar/.config/waybar/scripts/generate-bar-gradient.py` rebuilds the gradient deterministically.
- Neovim uses [Kanagawa Dragon](https://github.com/rebelot/kanagawa.nvim), managed separately in [my-nvim-config](https://github.com/a-tsvil/my-nvim-config).

- `settings/sddm/charcoal-city` uses the Sakura login layout from [Keyitdev's SDDM Astronaut theme](https://github.com/Keyitdev/sddm-astronaut-theme), licensed GPL-3.0-or-later. Its background is an unchanged copy of the pixel-art desktop wallpaper; QML adds the animations. See `settings/sddm/ARTWORK.md`.
- `amber-district-hl2-pixel.png` is the shared desktop, lock and login wallpaper. It renders the refined cityscape in fine pixel art, preserving the original composition. Edited with the built-in image tool; its prompt is recorded alongside it.
- `amber-district-hl2-pixel-original-crop-3440x1440-sharp.png` is the final ultrawide export of the original pixel-art wallpaper. It uses libvips Lanczos3 enlargement, a centered 3440 × 1440 crop, and mild luminance sharpening, with no generation or outpainting. Reproduction commands are recorded in `amber-district-hl2-pixel-original-crop-3440x1440.md`; intermediate exports and unused outpainting experiments are omitted.

Earlier concrete-material and lighting experiments, including those using a user-supplied material photograph, are preserved with their prompt records in Git history. The supplied reference photographs are not redistributed.
