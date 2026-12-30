#!/bin/bash
# Two people behind two pretend routers press Quick Match. $1=sym for a difficult router at Ben's. SA and SB: more for each of them, like SA="--set=quick_off:city" (only Creekside)
pkill -f "peerjs --port 9100"; pkill -f stun_server.py; /home/claude/tools/nat_up.sh $1 >/dev/null 2>&1
ip netns exec net python3 /home/claude/tools/stun_server.py 5.5.5.1:3478 6.6.6.1:3479 & SP=$!
cd /home/claude/peertest; ip netns exec net npx peerjs --port 9100 --host 0.0.0.0 --key peerjs --path / > /tmp/peer2.txt 2>&1 & PP=$!
sleep 3; ST="--stun=5.5.5.1:3478,6.6.6.1:3479 --broker=ws://5.5.5.1:9100/peerjs"; F=/home/claude/tools/flow.sh; export T=150
mkdir -p /tmp/homeA /tmp/homeB
ip netns exec pcA env HOME=/tmp/homeA $F --do=quick $SA --name=Ann --secs=${A:-30} $ST > /tmp/qa.txt 2>&1 &
sleep ${GAP:-14}
ip netns exec pcB env HOME=/tmp/homeB $F --do=quick $SB --name=Ben --secs=${B:-40} $ST > /tmp/qb.txt 2>&1
sleep 1; echo "--- Ann"; grep -vE "WARNING|^ +at|GDScript|\[[0-9]\]" /tmp/qa.txt; echo "--- Ben"; grep -vE "WARNING|^ +at|GDScript|\[[0-9]\]" /tmp/qb.txt; kill $SP $PP 2>/dev/null; pkill -f "peerjs --port 9100"; wait 2>/dev/null
