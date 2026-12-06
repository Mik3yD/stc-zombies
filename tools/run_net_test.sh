#!/bin/sh
# Runs tests/net_test.gd as a host and a joiner at once on this machine and prints both results.
# Usage: tools/run_net_test.sh [path-to-godot]          Wi-Fi co-op (direct, 127.0.0.1)
#        tools/run_net_test.sh relay [path-to-godot]    online co-op through a local relay server
#                                                       (tools/relay/relay_server.py, needs python)
MODE=""
if [ "$1" = "relay" ]; then MODE="relay"; shift; fi
G="${1:-godot}"
cd "$(dirname "$0")/.." || exit 1
EXTRA=""
RELAY=""
if [ "$MODE" = "relay" ]; then
	python tools/relay/relay_server.py --port 8092 > net_test_relay.log 2>&1 &
	RELAY=$!
	sleep 1
	EXTRA="relay --relay=ws://127.0.0.1:8092"
fi
"$G" --headless --path . --max-fps 60 -s res://tests/net_test.gd -- host $EXTRA > net_test_host.log 2>&1 &
HOST=$!
sleep 2
"$G" --headless --path . --max-fps 60 -s res://tests/net_test.gd -- join $EXTRA > net_test_join.log 2>&1 &
JOIN=$!
wait $HOST $JOIN
grep -h "^\[host\]\|^\[join\]\|SCRIPT ERROR" net_test_host.log net_test_join.log
if [ -n "$RELAY" ]; then kill $RELAY; grep -h "room" net_test_relay.log; rm -f net_test_relay.log; fi
[ -n "$KEEP_LOGS" ] || rm -f net_test_host.log net_test_join.log
