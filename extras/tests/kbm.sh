#!/bin/bash
# runs inside xvfb: starts the game, then plays with real X11 input
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json XDG_RUNTIME_DIR=/tmp/xdg
: > /tmp/input.log; cd /home/claude/class-shooter
timeout 150 godot --path . --resolution 640x360 --audio-driver Dummy --script /home/claude/tools/boot.gd -- --node=/home/claude/tools/input_watch.gd >> /tmp/input.log 2>&1 &
sleep 14; W=$(xdotool search --name "Project Downtown" | tail -1); xdotool windowfocus $W 2>/dev/null
k(){ echo ">> $*" >> /tmp/input.log; }
k "click Practice"; xdotool mousemove 100 215 click 1; sleep 18
k "key 1 (Jim)"; xdotool key 1; sleep 1.5; k "Enter = deploy"; xdotool key Return; sleep 2
k "hold W 1.5s"; xdotool keydown w; sleep 1.5; xdotool keyup w; sleep .8
k "mouse right"; for i in $(seq 12); do xdotool mousemove_relative -- 40 0; sleep .08; done; sleep .8
k "mouse up"; for i in $(seq 6); do xdotool mousemove_relative -- 0 -30; sleep .08; done; sleep .8
k "hold left mouse"; xdotool mousedown 1; sleep 1.2; xdotool mouseup 1; sleep .8
k "R"; xdotool key r; sleep 2.8
k "space"; xdotool key space; sleep .8
k "hold Shift and S+W"; xdotool keydown shift keydown w; sleep .8; k "(running)"; sleep .4; xdotool keyup w keyup shift; sleep .8
k "Ctrl"; xdotool key ctrl; sleep 1; k "Ctrl again"; xdotool key ctrl; sleep 1
k "wheel down (pistol)"; xdotool click 5; sleep 1; k "wheel up (rifle)"; xdotool click 4; sleep 1; k "2"; xdotool key 2; sleep 1; k "1"; xdotool key 1; sleep 1
k "hold right mouse"; xdotool mousedown 3; sleep 1.2; xdotool mouseup 3; sleep .8
k "E (RC car)"; xdotool key e; sleep 1; k "W in the car"; xdotool keydown w; sleep .7; xdotool keyup w; k "left mouse = boom"; xdotool click 1; sleep 1.5
k "C then 4 (James)"; xdotool key c; sleep 1.5; xdotool key 4; sleep 1.5; k "Enter"; xdotool key Return; sleep 3
k "Esc"; xdotool key Escape; sleep 1.5
k "Esc again"; xdotool key Escape; sleep 1.5
k done; sleep 1
kill %1; wait
