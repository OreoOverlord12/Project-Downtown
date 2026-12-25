#!/bin/bash
cd ${PROJ:-/home/claude/class-shooter}; timeout ${T:-90} ${BIN:-godot --headless --path .} --script /home/claude/tools/boot.gd -- --node=/home/claude/tools/flow.gd "$@" 2>&1 | grep --line-buffered -vE "^$|Godot Engine|leaked|_free_rids|cleanup \(|still in use|clear \(core"
