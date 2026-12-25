#!/bin/bash
# import_things.sh <list> : art/out/<list>.json -> models of the current project
cd /home/claude/gh/class-shooter
export MESA_SHADER_CACHE_DISABLE=true
timeout 900 xvfb-run -a -s "-screen 0 640x480x24" godot --path . --rendering-method mobile --script /home/claude/tools/import_things.gd -- --only=things --list=$1 2>&1 | grep -v "^$\|Godot Engine\|ALSA\|Vulkan\|WARNING"
