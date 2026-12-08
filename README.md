<h1 align="center"><img src="assets/logo.svg" alt="Lantern Cursor" width="640"></h1>

**Lantern Cursor** is a cursor shader for [Ghostty](https://ghostty.org) that
lights the text around your cursor like a lantern, with a smooth cursor
animation: the cursor glides, jumps leave a trail, and embers rise as you type.

![Typing in a shell: the text around the cursor lights up, embers rise, and
Enter glides down to the next prompt](assets/shell.gif)

Everything is drawn in your cursor's color, so it fits any theme. It works the
same in any shell, prompt or TUI, and in editors such as Neovim, Vim, Emacs or
Helix: nothing to configure outside the shader.

## Effects

![In an editor: the lantern lights the code as the cursor moves word by word,
jumps glide with a trail and shed embers, and insert mode turns the block into
a rounded bar](assets/editor.gif)

- **Lantern**: while you type, the text near the cursor takes the cursor's
  color and stands out from its background, brightest at the cursor and fading
  with distance. The light is a flat oval, wide along the line you are reading
  and short across lines.
- **Slide**: the cursor glides to its new position. While typing it moves at an
  even speed; on jumps it glides like on ice and skids a little past its target.
  The gliding cursor shows the text it passes over, inverted like the real one,
  and morphs when a program changes its shape or color.
- **Trail**: jumps leave a smear whose tail catches up with the cursor, thinning
  as it goes.
- **New line**: on Enter it waits for the prompt to settle, then glides to it
  with a softer, longer comet.
- **Embers**: while you type, small embers float up from the cursor and fade, a
  steady flow rather than a burst per keystroke. Jumps shed a stream of them
  along the trail. With `EMBERS_FALL` they fall instead, like sparks from a
  welder:

  ![The same shell demo with EMBERS_FALL = true: embers fall from the bottom
  of the cursor as you type](assets/embers-fall.gif)
- **Glow**: a soft halo breathes around the cursor while you type.
- **Rounded corners**: block, bar, underline and hollow cursors get rounded
  corners, also while they move.
- **Focus flash**: when a window, split or quick terminal gains focus, a halo
  swells around the cursor so you see at once where it is.

## Install

Needs Ghostty 1.4 or later, with `custom-shader-animation` on (the default).
There is one file per platform: Ghostty's shaders see the screen differently on
macOS and Linux.

### macOS

1. Download the shader into `~/.config/ghostty/shaders/`:

   ```sh
   mkdir -p ~/.config/ghostty/shaders
   curl -fsSL -o ~/.config/ghostty/shaders/lantern-cursor.glsl \
     https://raw.githubusercontent.com/AlexArrufat/ghostty-lantern-cursor/main/lantern-cursor.glsl
   ```

2. Add it to your Ghostty config:

   ```
   custom-shader = shaders/lantern-cursor.glsl
   ```

3. Reload the config with `cmd+shift+,`.

### Linux

1. Download the Linux shader into `~/.config/ghostty/shaders/`:

   ```sh
   mkdir -p ~/.config/ghostty/shaders
   curl -fsSL -o ~/.config/ghostty/shaders/lantern-cursor-linux.glsl \
     https://raw.githubusercontent.com/AlexArrufat/ghostty-lantern-cursor/main/lantern-cursor-linux.glsl
   ```

2. Add it to your Ghostty config:

   ```
   custom-shader = shaders/lantern-cursor-linux.glsl
   ```

3. Reload the config with `ctrl+shift+,`.

The two files differ only in their platform settings, `Y_UP`,
`LINEAR_BLENDING` and `DISPLAY_P3`, set for each platform's defaults. If you
change one of these Ghostty settings, change the shader's to match:

- `alpha-blending`: `LINEAR_BLENDING = true` for `linear` or
  `linear-corrected`, `false` for `native`.
- `window-colorspace` (macOS): `DISPLAY_P3 = true` for `srgb`, the default,
  `false` for `display-p3`.

To combine Lantern Cursor with other shaders, list it first: Ghostty runs
`custom-shader` lines in order, and Lantern Cursor needs to see the screen's
colors as Ghostty drew them.

What changed in each version is in [CHANGELOG.md](CHANGELOG.md).

## Settings

All settings are at the top of the shader file, each with a comment.
Edit them and reload Ghostty's config. Sizes are in characters and lines, so
they hold at any font size.

**Switches**: set any to `false` to turn that effect off.

| Setting         | Effect                                                         |
|-----------------|----------------------------------------------------------------|
| `SLIDE`         | the cursor glides to its new position                          |
| `TRAIL`         | a trail follows jumps                                          |
| `GLOW`          | a halo breathes around the cursor while you type               |
| `LANTERN`       | nearby text takes the cursor's color while you type            |
| `EMBERS`        | embers float up from the cursor while you type                 |
| `FOCUS_FLASH`   | a halo flashes when the window or split gains focus            |
| `NEWLINE_SMART` | on Enter, wait for the prompt, then glide to it with a comet   |
| `SKIP_REDRAW`   | no animation into or out of the top-left corner (`clear`)      |

**Groups**:

| Group        | Settings                                                                 |
|--------------|--------------------------------------------------------------------------|
| Shape        | `CURSOR_ROUNDING`                                                        |
| Slide        | `SLIDE_TYPING_DURATION`, `SLIDE_JUMP_DURATION`, `SLIDE_SKID`             |
| Trail        | `TRAIL_DURATION`, `TRAIL_OPACITY`, `TRAIL_TAIL_WIDTH`, `TRAIL_TAIL_OPACITY` |
| New line     | `NEWLINE_COLUMNS`, `NEWLINE_HOLD`, `NEWLINE_TRAIL_DURATION`, `NEWLINE_TRAIL_LINES`, `NEWLINE_TRAIL_OPACITY` |
| Redraw       | `REDRAW_HOLD`                                                            |
| Light        | `LIGHT_HOLD`, `LIGHT_RELEASE`: how long glow, lantern and embers stay on after you stop typing, and how fast they fade |
| Glow         | `GLOW_INTENSITY`, `GLOW_RADIUS`, `GLOW_BREATHE_RATE`, `GLOW_BREATHE_MIN` |
| Lantern      | `LANTERN_INTENSITY`, `LANTERN_RANGE_X`, `LANTERN_RANGE_Y`, `LANTERN_FALLOFF`, `LANTERN_CONTRAST` |
| Embers       | `EMBER_RATE`, `EMBER_LIFETIME`, `EMBER_INTENSITY`, `EMBER_SIZE`, `EMBER_BIG_CHANCE`, `EMBER_BIG_SIZE`, `EMBER_SPARKLE_CHANCE`, `EMBER_RISE`, `EMBERS_FALL`, `EMBER_DRIFT`, `EMBER_JUMP_COUNT`, `EMBER_INERTIA` |
| Focus flash  | `FOCUS_DURATION`, `FOCUS_ATTACK`, `FOCUS_INTENSITY`, `FOCUS_RADIUS`      |

## Development

`check-shaders.sh` compiles the shader the way Ghostty does, as OpenGL GLSL and
as SPIR-V (which Ghostty turns into Metal on macOS). It needs
`glslangValidator` (`brew install glslang`, or `apt install glslang-tools`).

`lantern-cursor-linux.glsl` is generated: edit `lantern-cursor.glsl`, then run
`make-linux.sh` to update it.

`tests/backgrounds.py` renders the shader off screen on made-up terminal frames
(powerline prompts; shorter, taller, narrower and wider cells; a see-through
cursor) and checks that it lights text but never changes a background. It needs
Python 3 with `pip install moderngl numpy`, and runs on any Mac or on Linux with
Mesa. Run it on both files:

```sh
python3 tests/backgrounds.py lantern-cursor.glsl
python3 tests/backgrounds.py lantern-cursor-linux.glsl
```

CI runs all of these on every push.

## Credits

- Integer hash: lowbias32 by Chris Wellons.
- Box distance function after Inigo Quilez's 2D distance functions.
- The trail is inspired by [Neovide](https://neovide.dev)'s animated cursor.
- Thanks to Ghostty for exposing the cursor to custom shaders.
- Logo lettering set in Cinzel Decorative and Cinzel by Natanael Gama, under the
  [SIL Open Font License](https://openfontlicense.org).

## License

[MIT](LICENSE)
