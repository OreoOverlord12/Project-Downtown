#!/bin/bash
# gui.sh <script> [args] : run a windowed test on a virtual screen with software Vulkan
S=$1; shift
cp /tmp/settings_fast.cfg "/root/.local/share/godot/app_userdata/Class Shooter/settings.cfg" 2>/dev/null
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json XDG_RUNTIME_DIR=/tmp/xdg; mkdir -p /tmp/xdg; chmod 700 /tmp/xdg
cd ${PROJ:-/home/claude/class-shooter}
xvfb-run -a -s "-screen 0 ${RES:-1280x720}x24" timeout ${T:-120} ${BIN:-godot --path .} ${GARGS:---resolution ${RES:-1280x720}} --audio-driver Dummy --script /home/claude/tools/boot.gd -- --node=$S "$@" 2>&1 | grep -vE "^$|Godot Engine|^Vulkan|WARNING: lavapipe"
