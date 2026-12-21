#!/usr/bin/env zsh
set -e

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
GODOT_BIN="$HOME/Applications/Godot.app/Contents/MacOS/Godot"
if [[ ! -x "$GODOT_BIN" ]]; then
  GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"
fi

if [[ "$1" == "--two-players" ]]; then
  echo "Launching two local instances of ECHOES OF THE UNSEEN for single-PC Wi-Fi/LAN testing..."
  "$GODOT_BIN" --path "$PROJECT_DIR" --position 40,80 &
  "$GODOT_BIN" --path "$PROJECT_DIR" --position 680,120 &
  wait
else
  echo "Launching ECHOES OF THE UNSEEN (Godot 4.3)..."
  "$GODOT_BIN" --path "$PROJECT_DIR"
fi
