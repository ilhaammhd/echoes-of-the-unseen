#!/usr/bin/env zsh
set -e

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="/tmp/godot_bin/Godot.app/Contents/MacOS/Godot"
if [[ ! -x "$GODOT_BIN" ]]; then
  GODOT_BIN="$HOME/Applications/Godot.app/Contents/MacOS/Godot"
fi

mkdir -p /tmp/godot_host_home/Library/Application\ Support
mkdir -p /tmp/godot_client_home/Library/Application\ Support

HOME=/tmp/godot_host_home "$GODOT_BIN" --headless --path "$PROJECT_DIR" res://tests/mp_host_e2e.tscn > /tmp/enet_host.log 2>&1 &
HOST_PID=$!

HOME=/tmp/godot_client_home "$GODOT_BIN" --headless --path "$PROJECT_DIR" res://tests/mp_client_e2e.tscn > /tmp/enet_client.log 2>&1 &
CLIENT_PID=$!

set +e
wait $CLIENT_PID
CLIENT_CODE=$?
wait $HOST_PID
HOST_CODE=$?
set -e

echo "---------------- HOST PROCESS OUTPUT ----------------"
grep -E "HOST PASS|HOST FAIL|===|SUMMARY" /tmp/enet_host.log || cat /tmp/enet_host.log
echo "--------------- CLIENT PROCESS OUTPUT ---------------"
grep -E "CLIENT PASS|CLIENT FAIL|===|SUMMARY" /tmp/enet_client.log || cat /tmp/enet_client.log

if [[ $HOST_CODE -ne 0 || $CLIENT_CODE -ne 0 ]]; then
  echo "E2E FAILED (host=$HOST_CODE, client=$CLIENT_CODE)"
  exit 1
fi
echo "ALL TWO-PROCESS ENET MULTIPLAYER E2E TESTS PASSED."
