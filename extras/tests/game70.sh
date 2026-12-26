#!/bin/bash
cd /home/claude/gh/class-shooter; export MESA_SHADER_CACHE_DISABLE=true VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json; mkdir -p /tmp/g70; find /tmp/g70 -name '*.png' -delete
xvfb-run -a -s "-screen 0 960x540x24" timeout ${T:-280} godot --path . --resolution 960x540 ${RM} --fixed-fps 60 --audio-driver Dummy --script /home/claude/tools/boot.gd -- --node=/home/claude/tools/game70.gd "$@" 2>&1 | grep -E "shot|SCRIPT|ERROR|at:|door" | grep -v "ALSA\|audio\|init_out"
python3 /home/claude/tools/sheet.py ${O:-/tmp/g70.png} ${C:-3} ${W:-840} /tmp/g70/*.png
