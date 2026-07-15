#!/usr/bin/env bash
# check.sh — flush ALL Godot parse/load errors at once, headless.
#
# Godot only reports script parse errors when it loads each script; pressing Play
# surfaces them one at a time. This does a headless project load (which parses the
# autoloads + every class_name script + the main scene graph) and prints every
# error in a single run.
#
# Usage:
#   ./check.sh
#   GODOT=/path/to/Godot ./check.sh      # if auto-detection fails
#
# Exit code: 0 = clean, 1 = errors found, 127 = Godot binary not found.

set -uo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"

# --- Locate the Godot 4.x binary -------------------------------------------
GODOT_BIN="${GODOT:-}"
if [[ -z "$GODOT_BIN" ]]; then
  candidates=(
    "$(command -v godot 2>/dev/null || true)"
    "$(command -v godot4 2>/dev/null || true)"
    "/Applications/Godot.app/Contents/MacOS/Godot"
    "/Applications/Godot_v4.7-stable.app/Contents/MacOS/Godot"
    "$HOME/Applications/Godot.app/Contents/MacOS/Godot"
  )
  # Also try any Godot*.app under the usual locations.
  while IFS= read -r app; do
    candidates+=("$app/Contents/MacOS/Godot")
  done < <(ls -d /Applications/Godot*.app "$HOME/Applications/Godot"*.app \
                 "$HOME/Downloads/Godot"*.app "$HOME/Desktop/Godot"*.app 2>/dev/null || true)

  for c in "${candidates[@]}"; do
    if [[ -n "$c" && -x "$c" ]]; then GODOT_BIN="$c"; break; fi
  done
fi

if [[ -z "$GODOT_BIN" || ! -x "$GODOT_BIN" ]]; then
  echo "Godot binary not found."
  echo "Set it explicitly, e.g.:"
  echo "  GODOT=/Applications/Godot.app/Contents/MacOS/Godot ./check.sh"
  exit 127
fi

echo "Godot:   $GODOT_BIN"
echo "Project: $PROJECT_DIR"

# First, an editor scan pass so any newly-added `class_name` scripts get
# registered in the global class cache (otherwise the game-mode load below
# reports false "Identifier X not declared" errors for brand-new classes).
echo "Editor scan pass (refresh global class cache)..."
"$GODOT_BIN" --headless --editor --quit --path "$PROJECT_DIR" >/dev/null 2>&1

echo "Loading headless (imports + parses scripts, then quits)..."
echo "--------------------------------------------------------------"

# Run headless and quit after the first frame; the main-scene load parses the
# scene/script graph.
OUT="$("$GODOT_BIN" --headless --path "$PROJECT_DIR" --quit 2>&1)"
echo "$OUT"

echo "--------------------------------------------------------------"
ERRORS="$(printf '%s\n' "$OUT" | grep -iE 'SCRIPT ERROR|Parse Error|Cannot infer|Compile Error|Failed to (load|instantiate)|Invalid call|Identifier .* not declared' || true)"

if [[ -n "$ERRORS" ]]; then
  echo "ERRORS FOUND:"
  printf '%s\n' "$ERRORS"
  exit 1
else
  echo "No parse/load errors detected. ✅"
  exit 0
fi
