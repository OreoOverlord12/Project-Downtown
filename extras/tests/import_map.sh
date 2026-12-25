#!/bin/bash
cd /home/claude/class-shooter; timeout 300 godot --headless --path . --import >/tmp/imp.txt 2>&1
timeout 900 xvfb-run -a -s "-screen 0 640x480x24" godot --path . --rendering-method mobile --script /home/claude/tools/import_map.gd -- "$@" 2>&1 | grep -v "^$\|Godot Engine\|ALSA\|Vulkan\|at: \|WARNING"
