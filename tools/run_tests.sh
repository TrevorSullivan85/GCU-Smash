#!/usr/bin/env bash
# Run headless tests. Usage: tools/run_tests.sh   (set GODOT=/path/to/godot to override)
set -uo pipefail
cd "$(dirname "$0")/.."

if [ -z "${GODOT:-}" ]; then
  for c in godot godot4 \
    "/c/Program Files (x86)/Steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe" \
    "$HOME/.local/share/Steam/steamapps/common/Godot Engine/godot.x11.opt.tools.64" \
    "$HOME/.local/share/Steam/steamapps/common/Godot Engine/godot.linuxbsd.editor.x86_64"; do
    if command -v "$c" >/dev/null 2>&1 || [ -x "$c" ]; then GODOT="$c"; break; fi
  done
fi
[ -n "${GODOT:-}" ] || { echo "Godot not found; set GODOT=/path/to/godot" >&2; exit 2; }

# Import first so class_name scripts are registered in a fresh checkout.
"$GODOT" --headless --path . --import >/dev/null 2>&1

log=$("$GODOT" --headless --path . -s res://tests/run_tests.gd 2>&1)
code=$?
echo "$log"
if echo "$log" | grep -qE "SCRIPT ERROR|Parse Error|Failed to load script"; then
  echo "Script errors detected -- failing run." >&2
  exit 1
fi
exit $code
