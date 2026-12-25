#!/bin/bash
# shot.sh <map name> <out prefix> "<cams>" [extra args]
cd /home/claude/class-shooter; M=$1; O=$2; C=$3; shift 3
timeout 400 xvfb-run -a -s "-screen 0 1920x1200x24" godot --path . --rendering-method mobile --script /home/claude/tools/shot.gd -- --map=res://maps/$M.tscn --out=$O "--cams=$C" "$@" 2>&1 | grep -E "ERROR|error|Error" | sort | uniq -c | head -12
