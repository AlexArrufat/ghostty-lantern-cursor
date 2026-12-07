# Helpers for demo scenes: they act out a terminal session by printing text and
# moving the cursor with escape sequences, at human speed.

esc=$'\e'
reset="${esc}[0m"
blue="${esc}[34m"
magenta="${esc}[35m"
green="${esc}[32m"
yellow="${esc}[33m"
cyan="${esc}[36m"
red="${esc}[31m"
dim="${esc}[90m"
comment="${esc}[3;38;2;150;160;172m" # light gray italics: readable, and ink for the lantern to light

# Clear the screen and put the cursor top left.
clear_screen() { printf '%s[2J%s[H' "$esc" "$esc"; }

# Tell record.sh the opening screen is ready, and wait for it to start
# recording. Draw the opening screen before this, so the first frame shows it.
wait_for_go() {
    go_file="$1"
    touch "$go_file.ready"
    while [ ! -e "$go_file" ]; do sleep 0.02; done
    sleep 0.4
}

# Tell record.sh the scene is over, and keep the window as it is until
# record.sh closes it.
finish() {
    touch "$go_file.done"
    sleep 600
}

pause() { sleep "$1"; }

# Type text one character at a time, with a natural, uneven rhythm.
type_text() {
    local text="$1" i
    for ((i = 0; i < ${#text}; i++)); do
        printf '%s' "${text:i:1}"
        sleep "$(printf '0.%02d' $((7 + RANDOM % 7)))" # 70 to 130 ms
    done
}

# Move the cursor to a row and column (both from 1).
goto() { printf '%s[%d;%dH' "$esc" "$1" "$2"; }

# Cursor shapes.
block() { printf '%s[2 q' "$esc"; }
bar() { printf '%s[6 q' "$esc"; }
