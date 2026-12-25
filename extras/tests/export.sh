#!/bin/bash
# Full export with baked shaders; needs a (virtual) screen
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json XDG_RUNTIME_DIR=/tmp/xdg
cd /home/claude/class-shooter; godot --headless --path . --import > /tmp/import.log 2>&1; grep -E "ERROR|Parse Error" /tmp/import.log
mkdir -p ../builds/windows ../builds/linux
for p in Linux Windows; do xvfb-run -a timeout 280 godot --path . --audio-driver Dummy --export-release $p > /tmp/export_$p.log 2>&1; echo "$p exit $?"; grep -E "ERROR|WARNING" /tmp/export_$p.log | sort | uniq -c | head -5; done
ls -la ../builds/linux ../builds/windows | grep -iE "class|downtown"
