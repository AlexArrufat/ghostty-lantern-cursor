#!/usr/bin/env bash
# An editor: the lantern lights the code as the cursor moves through it, jumps
# glide with a trail, and insert mode morphs the block into a bar.
# ghostty: window-height = 13
# ghostty: title = lantern.go
source "$(dirname "$0")/lib.sh"

clear_screen

n() { printf '%s%3d%s  ' "$dim" "$1" "$reset"; }
kw() { printf '%s%s%s' "$magenta" "$1" "$reset"; }
fn() { printf '%s%s%s' "$blue" "$1" "$reset"; }
str() { printf '%s%s%s' "$green" "$1" "$reset"; }
num() { printf '%s%s%s' "$yellow" "$1" "$reset"; }
cm() { printf '%s%s%s' "$comment" "$1" "$reset"; }

goto 1 1
n 1; cm "// A lantern lights the code around it."; printf '\r\n'
n 2; kw "func"; printf ' '; fn "lantern"; printf '(dist '; kw "float64"; printf ') '; kw "float64"; printf ' {\r\n'
n 3; printf '    reach := '; num "8.0"; printf '\r\n'
n 4; printf '    '; kw "if"; printf ' dist >= reach {\r\n'
n 5; printf '        '; kw "return"; printf ' '; num "0"; printf '\r\n'
n 6; printf '    }\r\n'
n 7; printf '    '; kw "return"; printf ' math.'; fn "Pow"; printf '('; num "1"; printf ' - dist/reach, '; num "3"; printf ')\r\n'
n 8; printf '}\r\n'
n 9; printf '\r\n'
n 10; kw "func"; printf ' '; fn "main"; printf '() {\r\n'
n 11; printf '    fmt.'; fn "Println"; printf '('; str '"light:"'; printf ', '; fn "lantern"; printf '('; num "2"; printf '))\r\n'
n 12; printf '}\r\n'
printf '%s-- NORMAL --%s' "$dim" "$reset"

block
goto 1 6
wait_for_go "$1"
pause 0.5

# Word by word along the comment, like w in Vim.
for col in 9 11 19 26 30 35 42; do
    goto 1 "$col"; pause 0.28
done
pause 0.3

# Down the function, like j.
for row in 2 3 4 5; do
    goto "$row" 14; pause 0.3
done
pause 0.3

# Jumps: to main, then back up to the return.
goto 11 32; pause 0.9
goto 7 22; pause 0.9

# Insert mode at the end of the comment: the cursor becomes a bar.
goto 13 1; printf '%s-- INSERT --%s' "$dim" "$reset"
goto 1 45; bar
pause 0.4
printf '%s' "$comment"
type_text " Then it fades."
printf '%s' "$reset"
pause 0.6
goto 13 1; printf '%s-- NORMAL --%s' "$dim" "$reset"
goto 1 59; block
pause 1.6
finish
