# Changelog

## [1.1.2] - 2026-12-08

### Fixed

- Yellow or dark boxes on powerline prompts, such as Powerlevel10k's, with
  `adjust-cell-height`. On lines shorter or taller than the font, the lantern
  took parts of the prompt's colored segments for text and lit them.
- Marks left on the line above or below the cursor with `adjust-cell-height` or
  `adjust-cursor-height`, where the cursor reaches past its own line.
- The same boxes with `adjust-cell-width`, when wide letters reach into the
  next cell.
- With `cursor-opacity` below 1, the cursor showed twice while it glided and
  lost its rounded corners.
- The lantern lit the gliding cursor's edge as if it were text.

### Changed

- The shader now finds the line height on the screen, so it works with any of
  Ghostty's cell and cursor size settings without copying them into the shader.
  It costs about the same as before at default settings.

### Added

- Tests that render the shader on sample terminal screens and check that it
  lights text but never a background (`tests/backgrounds.py`, see the README).
  They run in CI on both shader files.

## [1.1.1] - 2026-12-08

- **Fix on macOS with saturated themes**: Ghostty converts your colors to
  Display P3 for the screen, while the shader compared them with the sRGB
  colors from your config. With saturated cursor or background colors (as in
  the Cyberpunk theme) the cursor lost its rounded corners and a grey or dark
  block flashed where the cursor waited on Enter. A new platform setting,
  `DISPLAY_P3`, on in the macOS file, converts between the two.
- README: how to set the platform settings if you change Ghostty's
  `alpha-blending` or `window-colorspace`, and to list Lantern Cursor first
  when combining it with other shaders.

## [1.1.0] - 2026-12-07

- **Linux support**: a separate download, `lantern-cursor-linux.glsl`. On Linux
  the shader drew upside down and, with Ghostty's default `alpha-blending`,
  left dark blocks around the cursor while it glided to a new prompt.
- New platform settings, `Y_UP` and `LINEAR_BLENDING`, the only difference
  between the two files. If you change Ghostty's `alpha-blending`, set
  `LINEAR_BLENDING` to match.
- `EMBERS_FALL`: embers fall from the cursor's bottom instead of rising.
- Pixels with nothing to draw skip the shader's work after a quick check.

## [1.0.0] - 2026-12-07

First release: lantern, slide, trail, new-line comet, embers, glow, rounded
corners and focus flash, all in the cursor's color.

[1.1.2]: https://github.com/AlexArrufat/ghostty-lantern-cursor/releases/tag/v1.1.2
[1.1.1]: https://github.com/AlexArrufat/ghostty-lantern-cursor/releases/tag/v1.1.1
[1.1.0]: https://github.com/AlexArrufat/ghostty-lantern-cursor/releases/tag/v1.1.0
[1.0.0]: https://github.com/AlexArrufat/ghostty-lantern-cursor/releases/tag/v1.0.0
