#!/usr/bin/env bash
# Build all four player downloads (beginner/intermediate x Linux/Windows) into ../dist_godot/.
#
#   godot_game/tools/export_all.sh                               # keep the current sealed flags
#   godot_game/tools/export_all.sh 'FLAG{beg...}' 'FLAG{int...}'   # re-seal with real flags first
#
# Needs Godot 4.7.2 with export templates (GODOT env var, default ~/.local/bin/godot4).
# Windows .exe files are cross-exported from Linux; Linux builds need only glibc 2.28+.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/.local/bin/godot4}"

if [[ $# -eq 2 ]]; then
    python3 tools/seal_flags.py --beginner "$1" --intermediate "$2"
elif [[ $# -ne 0 ]]; then
    echo "usage: $0 [BEGINNER_FLAG INTERMEDIATE_FLAG]" >&2
    exit 2
fi

mkdir -p ../dist_godot
"$GODOT" --headless --path . --import >/dev/null 2>&1
"$GODOT" --headless --path . -s res://tests/run_tests.gd
for preset in "Beginner Linux" "Beginner Windows" "Intermediate Linux" "Intermediate Windows"; do
    echo "== exporting $preset"
    "$GODOT" --headless --path . --export-release "$preset" 2>&1 | grep -v -E "^$|^Godot Engine" || true
done
ls -la ../dist_godot
