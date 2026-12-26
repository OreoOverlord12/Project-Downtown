#!/bin/bash
cd /home/claude/gh/class-shooter; export MESA_SHADER_CACHE_DISABLE=true VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json
for f in /tmp/u70/*.png; do [ -f "$f" ] && rm "$f"; done
xvfb-run -a -s "-screen 0 1280x720x24" timeout ${T:-115} godot --path . --resolution ${RES:-1280x720} ${RM} --audio-driver Dummy --script /home/claude/tools/boot.gd -- --node=/home/claude/tools/ui70.gd "$@" 2>&1 | grep -E "ERROR|at:|shot|no button|SCRIPT|Parse" | grep -v "ALSA\|init_output\|audio_driver"
