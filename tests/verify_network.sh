#!/usr/bin/env bash
# Starts host and guest as two processes and reports both results.
set -u
GODOT="${GODOT_BIN:-godot}"
cd "$(dirname "$0")/.."
"$GODOT" --headless --path . -s res://tests/verify_network.gd -- host & host=$!
"$GODOT" --headless --path . -s res://tests/verify_network.gd -- guest & guest=$!
wait $host; a=$?
wait $guest; b=$?
exit $((a + b))
