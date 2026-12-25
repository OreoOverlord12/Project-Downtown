#!/bin/bash
cd /home/claude/class-shooter; timeout -k 2 ${LIMIT:-300} xvfb-run -a -s "-screen 0 1920x1200x24" godot ${FIXED:+--fixed-fps $FIXED} --path . --rendering-method mobile --script /home/claude/tools/${TOOL:-poses}.gd -- "$@" 2>&1 | grep -v "^$\|Godot Engine\|ALSA\|Vulkan\|alsa\|audio\|status < 0" | head -${LINES_MAX:-30}
