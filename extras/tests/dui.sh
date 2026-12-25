#!/bin/bash
# dui.sh <script> [args]: like gui.sh, with a window but a driver that draws nothing: fast, for tests that don't need pictures
S=$1; shift; cd ${PROJ:-/home/claude/class-shooter}
xvfb-run -a -s "-screen 0 ${RES:-1280x720}x24" timeout ${T:-200} godot --path . --display-driver x11 --rendering-driver dummy --audio-driver Dummy --resolution ${RES:-1280x720} --script /home/claude/tools/boot.gd -- --node=$S "$@" 2>&1 | grep -vE "^$|Godot Engine"
