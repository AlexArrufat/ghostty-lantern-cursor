#!/usr/bin/env bash
# Compile every shader in this folder, the way Ghostty would see
# it: once as OpenGL GLSL 4.30 and once to SPIR-V, which Ghostty converts to
# Metal on macOS. Each shader is wrapped in the uniforms Ghostty declares and a
# main() that calls mainImage(). Needs glslangValidator: brew install glslang on
# macOS, apt install glslang-tools on Debian and Ubuntu.
#
# Usage: check-shaders.sh [shader.glsl ...]   (default: every *.glsl here)
set -euo pipefail

if ! command -v glslangValidator >/dev/null 2>&1; then
    echo "glslangValidator not found: brew install glslang, or apt install glslang-tools" >&2
    exit 1
fi

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ "$#" -eq 0 ]; then
    set -- "$here"/*.glsl
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Uniforms Ghostty passes to custom shaders (Ghostty 1.4).
uniforms='vec3  iResolution;
float iTime;
float iTimeDelta;
float iFrameRate;
int   iFrame;
float iChannelTime[4];
vec3  iChannelResolution[4];
vec4  iMouse;
vec4  iDate;
float iSampleRate;
vec4  iCurrentCursor;
vec4  iPreviousCursor;
vec4  iCurrentCursorColor;
vec4  iPreviousCursorColor;
int   iCurrentCursorStyle;
int   iPreviousCursorStyle;
int   iCursorVisible;
float iTimeCursorChange;
float iTimeFocus;
int   iFocus;
vec3  iPalette[256];
vec3  iBackgroundColor;
vec3  iForegroundColor;
vec3  iCursorColor;
vec3  iCursorText;
vec3  iSelectionBackgroundColor;
vec3  iSelectionForegroundColor;'

# OpenGL accepts loose uniforms; SPIR-V needs them in a block.
{
    echo '#version 430 core'
    sed 's/^/uniform /' <<<"$uniforms"
} >"$tmp/prefix_gl.glsl"
{
    echo '#version 430 core'
    echo 'layout(binding = 1, std140) uniform Globals {'
    sed 's/^/    /' <<<"$uniforms"
    echo '};'
} >"$tmp/prefix_vk.glsl"
for prefix in "$tmp"/prefix_*.glsl; do
    {
        echo '#define CURSORSTYLE_BLOCK        0'
        echo '#define CURSORSTYLE_BLOCK_HOLLOW 1'
        echo '#define CURSORSTYLE_BAR          2'
        echo '#define CURSORSTYLE_UNDERLINE    3'
        echo '#define CURSORSTYLE_LOCK         4'
        echo 'layout(binding = 0) uniform sampler2D iChannel0;'
        echo 'layout(location = 0) out vec4 _fragColor;'
    } >>"$prefix"
done

status=0
for shader in "$@"; do
    name="$(basename "$shader")"
    for mode in gl vk; do
        test="$tmp/${name%.glsl}_$mode.frag"
        {
            cat "$tmp/prefix_$mode.glsl"
            echo '#line 1'
            cat "$shader"
            printf '\nvoid main() { mainImage(_fragColor, gl_FragCoord.xy); }\n'
        } >"$test"
        if [ "$mode" = gl ]; then
            args=()
            label="OpenGL"
        else
            args=(-V -o "$tmp/out.spv")
            label="SPIR-V"
        fi
        if output="$(glslangValidator "${args[@]+"${args[@]}"}" "$test" 2>&1)"; then
            echo "ok    $name ($label)"
        else
            echo "FAIL  $name ($label)"
            grep -E "ERROR|WARNING" <<<"$output" | sed "s|$test|$name|" >&2
            status=1
        fi
    done
done
exit "$status"
