#!/usr/bin/env bash
# A shell session in your real shell, with your prompt and plugins: it starts
# in your home folder and moves into a throwaway git repo at ~/lantern, so the
# prompt shows a short, tidy path.
# record.sh deletes it afterwards.
# ghostty: window-height = 14
# ghostty: title = zsh
set -euo pipefail
go="$1"
repo="$HOME/lantern"
if [ -e "$repo" ]; then
    echo "$repo already exists: move it away to record this scene" >&2
    sleep 600
fi
mkdir "$repo"
touch "$repo/.lantern-demo"                  # marks it as ours to delete
echo "$repo" >>"$(dirname "$go")/cleanup"   # record.sh deletes what is listed

# For this demo only: no commit signing or hooks that could stop the commit.
export GIT_CONFIG_COUNT=2
export GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=false
export GIT_CONFIG_KEY_1=core.hooksPath GIT_CONFIG_VALUE_1=/dev/null

mkdir -p "$repo/assets" "$repo/demo"
cd "$repo"
git init -q -b main
touch assets/.keep demo/.keep LICENSE README.md check-shaders.sh lantern-cursor.glsl
git add -A
git commit -q -m "init"
echo "// light" >>lantern-cursor.glsl
git add -A

exec python3 "$(dirname "$0")/shell.py" "$go" "$repo"
