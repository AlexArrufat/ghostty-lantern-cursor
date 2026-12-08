#!/usr/bin/env bash
# Writes lantern-cursor-linux.glsl, the Linux download, from lantern-cursor.glsl:
# the same shader set for Linux's defaults: y grows upward in Ghostty's shaders
# there (Y_UP), alpha-blending is linear-corrected (LINEAR_BLENDING), and colors
# are not converted to Display P3 (DISPLAY_P3, macOS only).
# Edit lantern-cursor.glsl only, then run this.
#
# Usage: make-linux.sh           write lantern-cursor-linux.glsl
#        make-linux.sh --check   fail if it is not up to date (CI)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
src=lantern-cursor.glsl
out=lantern-cursor-linux.glsl

# Each change must apply exactly once, so a reworded line fails loudly here.
replace() {
    local count
    count="$(grep -cF -- "$1" <<<"$text" || true)"
    [ "$count" = 1 ] || { echo "make-linux.sh: expected one line with: $1 (found $count)" >&2; exit 1; }
    local with="$2"
    text="${text/"$1"/$with}" # unquoted: quotes here would be kept as text
}
text="$(cat "$src")"
replace "// Lantern Cursor: a cursor shader for Ghostty (1.4 or later)." \
        "// Lantern Cursor: a cursor shader for Ghostty (1.4 or later), for Linux.
// Generated from lantern-cursor.glsl by make-linux.sh: to change the shader, edit that."
replace "//   custom-shader = shaders/lantern-cursor.glsl" \
        "//   custom-shader = shaders/lantern-cursor-linux.glsl"
replace "const bool Y_UP = false;" "const bool Y_UP = true; "
replace "const bool LINEAR_BLENDING = false;" "const bool LINEAR_BLENDING = true; "
replace "const bool DISPLAY_P3 = true;  " "const bool DISPLAY_P3 = false; "

if [ "${1:-}" = --check ]; then
    diff -u "$out" <(printf '%s\n' "$text") >/dev/null \
        || { echo "$out is out of date: run ./make-linux.sh" >&2; exit 1; }
    echo "ok    $out is up to date"
else
    printf '%s\n' "$text" >"$out"
    echo "wrote $out"
fi
