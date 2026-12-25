#!/bin/bash
cd /home/claude/class-shooter; timeout 400 xvfb-run -a -s "-screen 0 1920x1200x24" godot --path . --rendering-method mobile --script /home/claude/tools/gallery.gd -- "$@" 2>&1 | grep -E "ERROR|error|Error|at:" | grep -v alsa | sort | uniq -c | head -12
