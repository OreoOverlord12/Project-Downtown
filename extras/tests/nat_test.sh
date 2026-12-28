#!/bin/bash
rm -f /tmp/code; pkill -f stun_server.py
ip netns exec net python3 /home/claude/tools/stun_server.py 5.5.5.1:3478 6.6.6.1:3479 & SP=$!
ST=--stun=5.5.5.1:3478,6.6.6.1:3479; F=/home/claude/tools/flow.sh
ip netns exec pcA env HOME=/tmp/homeA $F --do=host --name=Tester --secs=${1:-28} --code=/tmp/code $ST > /tmp/natA.log 2>&1 &
sleep 4
ip netns exec pcB env HOME=/tmp/homeB $F --do=join --name=Friend --secs=5 --addr=5.5.5.7:24777 --code=/tmp/code $ST > /tmp/natB.log 2>&1
sleep 1; echo "== host side"; grep -vE "WARNING|^ +at|GDScript|\[[0-9]\]" /tmp/natA.log | tail -14; echo "== friend side"; cat /tmp/natB.log | tail -8; kill $SP; wait 2>/dev/null
