#!/bin/sh
# Runs tests/net_test.gd as a host and a joiner at once on this machine and prints both results.
# Usage: tools/run_net_test.sh [path-to-godot]
G="${1:-godot}"
cd "$(dirname "$0")/.." || exit 1
"$G" --headless --path . --max-fps 60 -s res://tests/net_test.gd -- host > net_test_host.log 2>&1 &
HOST=$!
sleep 2
"$G" --headless --path . --max-fps 60 -s res://tests/net_test.gd -- join > net_test_join.log 2>&1 &
JOIN=$!
wait $HOST $JOIN
grep -h "^\[host\]\|^\[join\]\|SCRIPT ERROR" net_test_host.log net_test_join.log
rm -f net_test_host.log net_test_join.log
