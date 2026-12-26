#!/bin/bash
# bal70.sh <name> <secs> [set]   one long bot match on a snapshot of the project
mkdir -p /tmp/bal70; cd ${P:-/home/claude/gh/class-shooter}; timeout ${T:-3000} godot --headless --path . --script res://extras/tests/t_balance.gd -- --secs=$2 --out=/tmp/bal70/$1 --port=$((24000+RANDOM%700)) --set="$3" 2>&1 | grep -E "^sim|^set|SCRIPT|at: " | grep -v "reload (res" 
