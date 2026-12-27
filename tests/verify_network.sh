#!/usr/bin/env bash
# Host and guest as two processes: first directly, then through the relay server.
set -u
GODOT="${GODOT_BIN:-godot}"
cd "$(dirname "$0")/.."
failed=0
pair() {
	"$GODOT" --headless --path . -s res://tests/verify_network.gd -- host "$@" & local host=$!
	"$GODOT" --headless --path . -s res://tests/verify_network.gd -- guest "$@" & local guest=$!
	wait $host || failed=1
	wait $guest || failed=1
}
pair
code="$(mktemp -u)"
python3 server/vermittlung.py & relay=$!
sleep 1
pair "$code"
kill $relay
rm -f "$code"
exit $failed
