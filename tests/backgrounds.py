#!/usr/bin/env python3
"""Regression test: the lantern lights text, never backgrounds.

Renders the shader off screen on made-up terminal frames, the way Ghostty runs
it, and checks that every pixel of plain background stays as it was. Text
pixels may change; so may the cursor and what the moving cursor covers. A
background that changes is a misread cell: the yellow or black boxes that
appear when the shader takes a glyph or another line for a cell's background.
It also checks that the cursor's corners are rounded at rest, and that the
real cursor is hidden while its copy glides, so it is never shown twice.

The frames cover what has broken it before: powerline prompts (colored
segments and arrows), glyphs that touch their cell's edges ('m', underlines,
box drawing), lines shorter and taller than the cursor (adjust-cell-height or
adjust-cursor-height, with the cursor not quite centered on its line), cells
narrower and wider than the glyphs (adjust-cell-width), a see-through cursor
(cursor-opacity), and long jumps, where the light glides away from where the
cursor is.

Needs Python 3 with moderngl and numpy (pip install moderngl numpy), and an
OpenGL 4.1 driver: any Mac, or Mesa (EGL) on Linux.

Usage: tests/backgrounds.py [shader.glsl]   (default: lantern-cursor.glsl)
       SAVE=dir tests/backgrounds.py        also writes each frame, before and
                                            after, as PNGs (needs Pillow)
"""
import os
import re
import sys

import moderngl
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SHADER = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "lantern-cursor.glsl")

# The test sees the drawing code alone: no platform conversions, and only the
# effects that should leave backgrounds alone (the glow, embers, trail and
# focus flash light everything around the cursor, on purpose).
SETTINGS = {
    "Y_UP": "false", "LINEAR_BLENDING": "false", "DISPLAY_P3": "false",
    "GLOW": "false", "EMBERS": "false", "TRAIL": "false", "FOCUS_FLASH": "false",
}

UNIFORMS = """
uniform vec3  iResolution;
uniform float iTime;
uniform float iTimeDelta;
uniform float iFrameRate;
uniform int   iFrame;
uniform vec4  iMouse;
uniform vec4  iCurrentCursor;
uniform vec4  iPreviousCursor;
uniform vec4  iCurrentCursorColor;
uniform vec4  iPreviousCursorColor;
uniform int   iCurrentCursorStyle;
uniform int   iPreviousCursorStyle;
uniform int   iCursorVisible;
uniform float iTimeCursorChange;
uniform float iTimeFocus;
uniform int   iFocus;
uniform vec3  iBackgroundColor;
uniform vec3  iForegroundColor;
uniform vec3  iCursorColor;
uniform vec3  iCursorText;
uniform vec3  iSelectionBackgroundColor;
uniform vec3  iSelectionForegroundColor;
uniform sampler2D iChannel0;
#define CURSORSTYLE_BLOCK        0
#define CURSORSTYLE_BLOCK_HOLLOW 1
#define CURSORSTYLE_BAR          2
#define CURSORSTYLE_UNDERLINE    3
#define CURSORSTYLE_LOCK         4
out vec4 _fragColor;
"""

# y down, as on macOS: the image's first row is the top.
MAIN = """
void main() {
    mainImage(_fragColor, vec2(gl_FragCoord.x, iResolution.y - gl_FragCoord.y));
}
"""

VERTEX = """
#version 410 core
in vec2 pos;
void main() { gl_Position = vec4(pos, 0.0, 1.0); }
"""


def load_shader(path):
    src = open(path).read()
    for name, value in SETTINGS.items():
        src, n = re.subn(rf"^(const bool {name} = )\w+;", rf"\g<1>{value};", src, flags=re.M)
        if n != 1:
            sys.exit(f"setting {name} not found in {path}")
    return "#version 410 core\n" + UNIFORMS + src + MAIN


def hexcolor(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], dtype=np.float32) / 255.0


BG = hexcolor("#0b1014")
FG = hexcolor("#d0d4d8")
CURSOR = hexcolor("#efc861")
CURSOR_TEXT = hexcolor("#0b1014")
BLUE = hexcolor("#0f7ea8")
GREEN = hexcolor("#55a50a")
GREY = hexcolor("#3a3a3a")

CELL_W, FONT_H = 13, 26  # a cell, as wide as the cursor, as tall as the font
# (main() also tries narrower and wider cells, as adjust-cell-width makes them:
# the glyphs keep their size, so in narrow cells wide ones spill over)
COLS, ROWS = 48, 9
PAD = 8


# Glyphs, as boxes (x0, y0, x1, y1) within the font's cell, which is centered on
# its line. Several reach the cell's edges, as some fonts' do.
GLYPHS = {
    "m": [(0, 10, 13, 12), (0, 10, 2, 20), (6, 10, 8, 20), (11, 10, 13, 20)],
    "l": [(5, 4, 8, 20)],
    "o": [(2, 10, 11, 12), (2, 18, 11, 20), (2, 10, 4, 20), (9, 10, 11, 20)],
    "g": [(2, 10, 11, 12), (2, 17, 11, 19), (2, 10, 4, 19), (9, 10, 11, 24), (2, 22, 11, 24)],
    "t": [(5, 6, 8, 20), (2, 10, 11, 12)],
    "-": [(3, 14, 10, 16)],
    '"': [(3, 4, 5, 9), (8, 4, 10, 9)],
    "~": [(2, 13, 6, 15), (6, 15, 10, 17), (10, 13, 12, 15)],
    "/": [(9, 4, 11, 10), (6, 10, 9, 16), (3, 16, 6, 22)],
    "_": [(0, 22, 13, 24)],  # an underline, edge to edge
    "─": [(0, 12, 13, 14)],  # box drawing, edge to edge
    "❯": [(3, 8, 6, 11), (6, 11, 9, 15), (3, 15, 6, 18)],
    " ": [],
}
GLYPHS[":"] = [(5, 11, 8, 13), (5, 17, 8, 19)]
for ch in "abcdefhijknpqrsuvwxyz0123456789":
    GLYPHS.setdefault(ch, GLYPHS["o"])


class Frame:
    """A terminal screen: cells on lines `line` pixels apart, the font's cell
    (and so the cursor) FONT_H tall and placed on its line as Ghostty does."""

    def __init__(self, line):
        self.line = line
        # Ghostty splits the difference, the odd pixel going above the font.
        self.font_offset = int(np.floor((line - FONT_H) / 2 + 0.5))
        self.w = 2 * PAD + COLS * CELL_W
        self.h = 2 * PAD + ROWS * line
        self.img = np.tile(BG, (self.h, self.w, 1))
        self.ink = np.zeros((self.h, self.w), dtype=bool)

    def line_top(self, row):
        return PAD + row * self.line

    def cell_x(self, col):
        return PAD + col * CELL_W

    def fill(self, row, col0, col1, color):
        top = self.line_top(row)
        self.img[top:top + self.line, self.cell_x(col0):self.cell_x(col1)] = color

    def arrow(self, row, col, color, onto):
        """A powerline arrow: `color` pointing right, over `onto`."""
        top, x0 = self.line_top(row), self.cell_x(col)
        self.img[top:top + self.line, x0:x0 + CELL_W] = onto
        for y in range(self.line):
            reach = CELL_W * (1 - abs(y + 0.5 - self.line / 2) / (self.line / 2))
            self.img[top + y, x0:x0 + int(round(reach))] = color
            self.ink[top + y, x0:x0 + int(round(reach))] = True

    def text(self, row, col, s, color=FG):
        top = self.line_top(row)
        font_top = top + self.font_offset
        for i, ch in enumerate(s):
            x0 = self.cell_x(col + i)
            for (a, b, c, d) in GLYPHS[ch]:
                # Kept on their own line, so every pixel has one background.
                y0, y1 = max(font_top + b, top), min(font_top + d, top + self.line)
                self.img[y0:y1, x0 + a:x0 + c] = color
                self.ink[y0:y1, x0 + a:x0 + c] = True

    def cursor_rect(self, row, col):
        """The cursor's box, (x, y, w, h), y down: the font's cell."""
        return (self.cell_x(col), self.line_top(row) + self.font_offset, CELL_W, FONT_H)

    def draw_cursor(self, row, col, alpha=1.0):
        """A block cursor, as opaque as cursor-opacity makes it, showing the
        text under it in the cursor text color."""
        self.under = self.img.copy()
        x, y, w, h = self.cursor_rect(row, col)
        box = (slice(y, y + h), slice(x, x + w))
        glyph = self.ink[box].copy()
        # Only the cursor's own character turns cursor text, not the lines above
        # and below where the cursor reaches into them. Their ink it covers can't
        # be seen, so the shader can't restore it.
        top = self.line_top(row)
        rows = np.arange(y, y + h)
        outside = (rows < top) | (rows >= top + self.line)
        self.hidden_ink = np.zeros_like(self.ink)
        self.hidden_ink[box] = glyph & outside[:, None]
        glyph[outside] = False
        self.img[box] = self.img[box] * (1 - alpha) + CURSOR * alpha
        self.img[box][glyph] = CURSOR_TEXT
        self.cursor = np.zeros_like(self.ink)
        self.cursor[box] = True
        self.glyph = np.zeros_like(self.ink)
        self.glyph[box] = glyph


def prompt_frame(line, cursor_col, command='git commit -m "light the way"', underline=False):
    """A powerline prompt (two colored segments with arrows) over a command line."""
    f = Frame(line)
    f.text(0, 2, "~")
    f.text(1, 2, "cd lantern")
    f.fill(2, 0, 11, BLUE)
    f.text(2, 1, "~/lantern")
    f.arrow(2, 11, BLUE, GREEN)
    f.fill(2, 12, 18, GREEN)
    f.text(2, 13, "main")
    f.arrow(2, 18, GREEN, BG)
    if underline:
        f.text(2, 1, "_________")
    f.fill(2, 40, 47, GREY)
    f.text(2, 41, "12:00")
    f.text(3, 0, "❯ ")
    f.text(3, 2, command)
    f.text(5, 2, "─────────")
    f.text(6, 2, "mmmm mm m")
    return f


def render(ctx, prog, frame, cur, prev, since_change):
    h, w = frame.h, frame.w
    tex = ctx.texture((w, h), 4, dtype="f4")
    rgba = np.concatenate([frame.img, np.ones((h, w, 1), np.float32)], axis=2)
    tex.write(np.ascontiguousarray(rgba, dtype=np.float32).tobytes())
    tex.filter = (moderngl.NEAREST, moderngl.NEAREST)
    tex.use(0)
    fbo = ctx.simple_framebuffer((w, h), components=4, dtype="f4")
    fbo.use()
    # Ghostty gives the corner with the larger y: the bottom-left, y down.
    def corner(r):
        return (float(r[0]), float(r[1] + r[3]), float(r[2]), float(r[3]))
    values = {
        "iResolution": (float(w), float(h), 1.0),
        "iTime": 100.0,
        "iCurrentCursor": corner(cur),
        "iPreviousCursor": corner(prev),
        "iCurrentCursorColor": (*CURSOR, 1.0),
        "iPreviousCursorColor": (*CURSOR, 1.0),
        "iCurrentCursorStyle": 0,
        "iPreviousCursorStyle": 0,
        "iCursorVisible": 1,
        "iTimeCursorChange": 100.0 - since_change,
        "iTimeFocus": 0.0,
        "iFocus": 1,
        "iBackgroundColor": tuple(BG),
        "iForegroundColor": tuple(FG),
        "iCursorColor": tuple(CURSOR),
        "iCursorText": tuple(CURSOR_TEXT),
        "iChannel0": 0,
    }
    for name, value in values.items():
        if name in prog:
            prog[name].value = value
    vbo = ctx.buffer(np.array([-1, -1, 3, -1, -1, 3], dtype="f4").tobytes())
    vao = ctx.vertex_array(prog, [(vbo, "2f", "pos")])
    vao.render(moderngl.TRIANGLES)
    out = np.frombuffer(fbo.read(components=4, dtype="f4"), dtype=np.float32)
    out = out.reshape(h, w, 4)[::-1, :, :3]
    for obj in (vao, vbo, fbo, tex):
        obj.release()
    return out


def cursorish(frame, out):
    """Pixels the output shows a cursor at: moved from what was there toward the
    cursor's color (at any opacity), or in the cursor text color."""
    d = out - frame.img
    axis = CURSOR - frame.img
    len2 = np.maximum((axis * axis).sum(axis=2), 1e-6)
    a = (d * axis).sum(axis=2) / len2
    off = np.abs(d - a[..., None] * axis).max(axis=2)
    moved = np.abs(d).max(axis=2) > 1.5 / 255
    return (moved & (a > 0.2) & (off < 0.08)) | (moved & (np.abs(out - CURSOR_TEXT).max(axis=2) < 0.05))


def check(name, frame, out, moving, failures):
    """Plain background must come out as it went in. Left out: text, the
    cursor's cell and the moving cursor, each with a margin for its rounded,
    antialiased edge."""
    changed = np.abs(out - frame.img).max(axis=2) > 1.5 / 255
    skip = frame.ink.copy()  # text may be lit
    near = frame.cursor | (cursorish(frame, out) if moving else False)
    ys, xs = np.nonzero(near)
    for y, x in zip(ys, xs):
        skip[max(y - 3, 0):y + 4, max(x - 3, 0):x + 4] = True
    bad = changed & ~skip
    if bad.any():
        ys, xs = np.nonzero(bad)
        failures.append(f"{name}: {bad.sum()} background pixels changed, "
                        f"x {xs.min()}..{xs.max()}, y {ys.min()}..{ys.max()}")
        return False
    lit = (np.abs(out - frame.img).max(axis=2) > 0.1) & frame.ink
    if not lit.any():
        failures.append(f"{name}: no text lit")
        return False
    return True


def check_rounded(name, frame, out, failures):
    """At rest the real cursor's corners are rounded off: its top-left pixel
    (antialiased) is nearer what is under the cursor than the cursor."""
    ys, xs = np.nonzero(frame.cursor)
    y, x = ys.min(), xs.min()
    if frame.ink[y, x]:
        return True  # text under the corner, which the light may color
    if np.abs(out[y, x] - frame.under[y, x]).max() > 0.5 * np.abs(frame.img[y, x] - frame.under[y, x]).max():
        failures.append(f"{name}: cursor corner not rounded")
        return False
    return True


def check_hidden(name, frame, out, failures):
    """While the copy glides there, the real cursor is hidden: its cell shows
    what is under it, its text in the foreground color."""
    plain = frame.cursor & ~frame.glyph & ~frame.hidden_ink
    wrong = plain & (np.abs(out - frame.under).max(axis=2) > 0.1)
    if wrong.sum() > 0.05 * plain.sum():
        failures.append(f"{name}: real cursor still shown ({wrong.sum()} pixels)")
        return False
    return True


def main():
    global CELL_W
    try:
        ctx = moderngl.create_standalone_context(require=410)
    except Exception:
        ctx = moderngl.create_standalone_context(require=410, backend="egl")
    prog = ctx.program(vertex_shader=VERTEX, fragment_shader=load_shader(SHADER))
    save = os.environ.get("SAVE")
    failures = []
    cases = 0
    # Lines as tall as the font, and shorter or taller (adjust-cell-height 0,
    # -16%, -23%, +20%, +27%; adjust-cursor-height makes the same mismatch);
    # cells as wide as the font, narrower and wider (adjust-cell-width 0, -15%,
    # +23%); a cursor drawn opaque and half see-through (cursor-opacity).
    for CELL_W, line in [(w, l) for w in (13, 11, 16) for l in (26, 22, 20, 31, 33)]:
        for underline in (False, True):
            for alpha in (1.0, 0.5):
                setup = f"cell {CELL_W}x{line}{', underlined' if underline else ''}, opacity {alpha}"
                for col in (2, 6, 9, 14, 17, 22, 31):
                    # Typing: one cell on, at rest, the light full on.
                    f = prompt_frame(line, col, underline=underline)
                    f.draw_cursor(3, col, alpha)
                    out = render(ctx, prog, f, f.cursor_rect(3, col), f.cursor_rect(3, col - 1), 0.12)
                    cases += 1
                    name = f"typing, {setup}, column {col}"
                    ok = check(name, f, out, False, failures) and check_rounded(name, f, out, failures)
                    if save and not ok:
                        write_pngs(save, f"typing-{CELL_W}-{line}-{int(underline)}-{alpha}-{col}", f, out)
                # A jump along the line, caught mid-glide: the light is far from
                # the cursor.
                for start, end in ((2, 31), (31, 2)):
                    f = prompt_frame(line, end, underline=underline)
                    f.draw_cursor(3, end, alpha)
                    for t in (0.03, 0.06, 0.1):
                        out = render(ctx, prog, f, f.cursor_rect(3, end), f.cursor_rect(3, start), t)
                        cases += 1
                        name = f"jump {start}->{end} at {t}s, {setup}"
                        ok = check(name, f, out, True, failures)
                        if t < 0.05:
                            ok = check_hidden(name, f, out, failures) and ok
                        if save and not ok:
                            write_pngs(save, f"jump-{CELL_W}-{line}-{int(underline)}-{alpha}-{start}-{end}-{t}", f, out)
    for msg in failures:
        print("FAIL ", msg)
    print(f"{cases - len(failures)} of {cases} frames passed ({os.path.basename(SHADER)})")
    sys.exit(1 if failures else 0)


def write_pngs(folder, name, frame, out):
    from PIL import Image
    os.makedirs(folder, exist_ok=True)
    for suffix, img in (("in", frame.img), ("out", out)):
        data = (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)
        Image.fromarray(data).save(os.path.join(folder, f"{name}-{suffix}.png"))


if __name__ == "__main__":
    main()
