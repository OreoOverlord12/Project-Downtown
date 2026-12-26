#!/bin/bash
# end_match.sh [seconds]   two players throw Molotovs in the last moment of every match. Both have to get into the next
# match each time; before 0.7.1 both froze at "New match in 4".
cd "$(dirname "$0")/../.."; T=${1:-100}; export PORT=$((24600 + RANDOM % 90)); O=$(mktemp -d); B="godot --headless --path . --script res://extras/tests/boot.gd --"
timeout -s KILL $T $B --node=res://extras/tests/end_host.gd > $O/host 2>&1 &
sleep 4; for w in One Two; do WHO=$w timeout -s KILL $((T - 4)) $B --node=res://extras/tests/end_client.gd > $O/$w 2>&1 & done
wait; echo "matches over: $(grep -c "HOST match" $O/host)"
for w in One Two; do echo "$w: new matches $(grep -c "NEW MATCH" $O/$w), saw the other's Molotov at the end: $(grep -c "New match in 5 .*air: 1" $O/$w)"; done
