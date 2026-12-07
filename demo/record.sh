#!/usr/bin/env bash
# Record a demo scene in a real Ghostty window running the shader, and turn it
# into a GIF for the README (GitHub shows GIFs inline).
#
# Usage: [THEME=name] [OUT=file.gif] [MP4=file.mp4] demo/record.sh <scene> <seconds>
#   demo/record.sh shell 20   ->  assets/shell.gif
# MP4=... also writes a 60 fps video, the window on a dark backdrop, for
# sharing where video plays better than GIFs.
#
# macOS only: it uses screencapture and CoreGraphics. Needs ffmpeg, gifsicle,
# ImageMagick and Swift (Xcode command line tools), and Screen Recording
# permission for the terminal you run it from. A Ghostty window opens on its
# own config (demo.conf), plays the scene and closes. Nothing may cover it while
# it records: hide floating windows such as a quick terminal first. The mouse
# pointer is moved off the window, since the recording would show it.
set -euo pipefail

scene="${1:?usage: record.sh <scene> <seconds>}"
seconds="${2:?usage: record.sh <scene> <seconds>}"
demo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(dirname "$demo")"
script="$demo/scenes/$scene.sh"
out="${OUT:-$root/assets/$scene.gif}"
[ -x "$script" ] || { echo "no scene: $script" >&2; exit 1; }

work="$(mktemp -d)"
cleanup() {
    [ -z "${capture:-}" ] || kill "$capture" 2>/dev/null || true
    [ -z "${pid:-}" ] || kill "$pid" 2>/dev/null || true
    # Scenes list folders they made for the demo, each marked .lantern-demo.
    if [ -f "$work/cleanup" ]; then
        while read -r dir; do
            [ -f "$dir/.lantern-demo" ] && rm -rf "$dir"
        done <"$work/cleanup"
    fi
    rm -rf "$work"
}
trap cleanup EXIT
go="$work/go"
radius=16 # px, the window's corner radius: corners outside it are made transparent

# Window helper, compiled once.
bounds_bin="$demo/.build/window-bounds"
if [ ! -x "$bounds_bin" ] || [ "$demo/window-bounds.swift" -nt "$bounds_bin" ]; then
    mkdir -p "$demo/.build"
    swiftc -O -o "$bounds_bin" "$demo/window-bounds.swift"
fi

# Open Ghostty on the demo config, running the scene, which waits for $go. A
# scene adds Ghostty options with "# ghostty: key = value" lines, and THEME=...
# picks another theme. They go into a copy of the config.
{
    sed "s|^custom-shader = .*|custom-shader = ${SHADER:-$root/lantern-cursor.glsl}|" "$demo/demo.conf"
    [ -z "${EXTRA_CONFIG:-}" ] || cat "$EXTRA_CONFIG"
    sed -n 's/^# ghostty: *//p' "$script"
    [ -z "${THEME:-}" ] || echo "theme = $THEME"
} >"$work/demo.conf"
before="$(pgrep -x ghostty || true)"
open -na /Applications/Ghostty.app --args \
    --config-default-files=false \
    --config-file="$work/demo.conf" \
    --command="$script $go"

pid=""
for _ in $(seq 100); do
    for p in $(pgrep -x ghostty || true); do
        grep -qx "$p" <<<"$before" || pid="$p"
    done
    [ -n "$pid" ] && "$bounds_bin" bounds "$pid" >/dev/null 2>&1 && break
    sleep 0.1
done
"$bounds_bin" bounds "$pid" >/dev/null 2>&1 || { echo "Ghostty window not found" >&2; exit 1; }

# The window must be in front and focused: Ghostty only shows the shader's
# effects in a focused window, and anything covering it would be recorded.
"$bounds_bin" activate "$pid" || true
for i in $(seq 300); do
    "$bounds_bin" front "$pid" && break
    [ "$i" -eq 20 ] && echo "click the demo Ghostty window to focus it..." >&2
    sleep 0.1
done
"$bounds_bin" front "$pid" || { echo "the demo window never got focus" >&2; exit 1; }
for i in $(seq 1200); do
    over="$("$bounds_bin" covered "$pid")" || break
    [ "$i" -eq 1 ] && echo "waiting: the demo window is covered by $over; hide it" >&2
    [ "$i" -eq 1200 ] && { echo "the demo window stayed covered" >&2; exit 1; }
    sleep 0.1
done
"$bounds_bin" activate "$pid" || true

# Wait for the scene's opening screen, so its setup is never recorded.
for _ in $(seq 600); do
    [ -e "$go.ready" ] && break
    sleep 0.05
done
[ -e "$go.ready" ] || { echo "the scene never got ready" >&2; exit 1; }
sleep 1.2 # let the shader compile and the focus flash fade
"$bounds_bin" pointer-away "$pid" || true # the recording would show the mouse pointer
bounds="$("$bounds_bin" bounds "$pid")"
IFS=, read -r x y w h <<<"$bounds"
region="$x,$y,$w,$h"
echo "recording $scene: window $bounds, region $region, ${seconds}s"

now() { perl -MTime::HiRes=time -e 'printf "%.3f", time'; }
start="$(now)"
screencapture -x -v -V "$seconds" -R"$region" "$work/raw.mov" &
capture=$!
sleep 0.3
touch "$go"
misses=0
while [ ! -e "$go.done" ]; do
    kill -0 "$capture" 2>/dev/null || { echo "scene longer than ${seconds}s" >&2; exit 1; }
    if "$bounds_bin" focused "$pid"; then misses=0; else misses=$((misses + 1)); fi
    [ "$misses" -lt 15 ] || { echo "the demo window lost focus $(perl -e "printf '%.1f', $(now) - $start")s in: $("$bounds_bin" who 0)" >&2; exit 1; }
    sleep 0.05
done
length="$(perl -e "printf '%.2f', $(now) - $start - 0.3")"
wait "$capture"
capture=""
[ -z "${KEEP_RAW:-}" ] || { cp "$work/raw.mov" "$KEEP_RAW"; echo "$length" >"$KEEP_RAW.length"; }
kill "$pid" 2>/dev/null || true

# Keep from the scene's start to its end, smooth (50 fps, the fastest rate
# browsers play GIFs at). The window's rounded corners show what was behind it,
# so they are painted magenta, which gifsicle then makes transparent while it
# shrinks the GIF to only what changes between frames. (Transparency straight
# from ffmpeg stops that and makes the GIF several times bigger.) The palette
# gets 255 colors from the video plus exact magenta, so the corners match it.
size="$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=s=x:p=0 "$work/raw.mov")"
scale=$(( ${size%x*} / w )) # pixels per point
r=$((radius * scale))
magick -size "$size" xc:black +antialias -fill white \
    -draw "roundrectangle 0,0 $(( ${size%x*} - 1 )),$(( ${size#*x} - 1 )) $r,$r" "$work/mask.png"
corners="[1:v]format=gray[m];[0:v]fps=50,format=rgba[v];[v][m]alphamerge[w];color=c=0xff00ff:s=${size}:r=50,format=rgb24[k];[k][w]overlay=shortest=1:format=rgb,format=rgb24"
ffmpeg -hide_banner -loglevel error -y -ss 0.3 -t "$length" -i "$work/raw.mov" -i "$work/mask.png" \
    -filter_complex "$corners,palettegen=max_colors=255:stats_mode=full" "$work/palette.png"
magick "$work/palette.png" -fill '#ff00ff' -draw 'point 15,15' "PNG24:$work/palette.png"
ffmpeg -hide_banner -loglevel error -y -ss 0.3 -t "$length" -i "$work/raw.mov" -i "$work/mask.png" -i "$work/palette.png" \
    -filter_complex "$corners[f];[f][2:v]paletteuse=dither=bayer:bayer_scale=4:diff_mode=none" \
    -gifflags -transdiff -loop 0 "$work/full.gif"
gifsicle -O3 --transparent '#FF00FF' "$work/full.gif" -o "$out"
echo "wrote $out ($(du -h "$out" | cut -f1))"

# The video: full frame rate, the window's corners cut round on a backdrop.
if [ -n "${MP4:-}" ]; then
    margin=64
    vw=$(( (${size%x*} + 2 * margin + 1) / 2 * 2 )) # even sizes, for H.264
    vh=$(( (${size#*x} + 2 * margin + 1) / 2 * 2 ))
    ffmpeg -hide_banner -loglevel error -y -ss 0.3 -t "$length" -i "$work/raw.mov" -i "$work/mask.png" \
        -filter_complex "[1:v]format=gray[m];[0:v]fps=60,format=rgba[v];[v][m]alphamerge[w];color=c=0x161b22:s=${vw}x${vh}:r=60[bg];[bg][w]overlay=$margin:$margin:shortest=1,format=yuv420p" \
        -c:v libx264 -preset slow -crf 16 -movflags +faststart -an "$MP4"
    echo "wrote $MP4 ($(du -h "$MP4" | cut -f1))"
fi
