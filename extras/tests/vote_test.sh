#!/bin/bash
# A host and guests on this PC vote on maps. vote_test.sh [guests] [seconds]; V0, V1, V2... = what each of them votes for, like V0=city,creekside. X = more for all, XH = for the host
cd "$(dirname "$0")/../.."; N=${1:-2}; S=${2:-110}; O=${OUT:-/tmp/vote}; mkdir -p $O; rm -f $O/*.txt
run(){ HOME=/tmp/hvote_$1 timeout $((S+40)) godot --headless --path . --audio-driver Dummy --script res://extras/tests/boot.gd -- --node=res://extras/tests/vote.gd --name=$1 "${@:2}" $X > $O/$1.txt 2>&1; }
for i in $(seq 0 $N); do mkdir -p /tmp/hvote_P$i; done
run P0 --do=host --vote=${V0:-creekside,city} --secs=$S $XH & sleep ${GAP:-12}
for i in $(seq 1 $N); do v=V$i; run P$i --do=join --vote=${!v:-creekside,city} --secs=$((S-14)) & sleep 1; done; wait
for i in $(seq 0 $N); do echo "--- P$i"; grep -E "^\[P|SCRIPT ERROR|ERROR|at: .*scripts" $O/P$i.txt | grep -v "resources still\|RID\|core/" | cut -c1-230; done
