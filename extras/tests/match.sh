#!/bin/bash
# match.sh <secs> <bots 0/1> <size> <relay: delay jitter loss | none> -- class list
# Player 1 connects directly (the host); the rest go through the relay.
cd /home/claude/class-shooter
SECS=$1; BOTS=$2; SIZE=$3; D=$4; J=$5; L=$6; shift 6
P=${PORT:-24810}; R=$((P+50)); rm -f /tmp/m_*.log
G="godot --headless --path ."
timeout $((SECS+40)) $G --script /home/claude/tools/run_server.gd -- --port=$P --bots=$BOTS --size=$SIZE --secs=$((SECS+7)) --score=0 ${SRV:-} > /tmp/m_server.log 2>&1 &
timeout $((SECS+40)) /home/claude/tools/lagrelay $R 127.0.0.1 $P $D $J $L 1 ${FREEZE:-0 0} 2>/tmp/m_relay.log & RP=$!
sleep 2.5; i=0
for c in "$@"; do i=$((i+1)); port=$R; [ $i = 1 ] && port=$P
 timeout $((SECS+40)) $G --script /home/claude/tools/boot.gd -- --node=/home/claude/tools/run_client.gd --addr=127.0.0.1:$port --name=P$i --class=$c --secs=$SECS --seed=$((i+${SEED:-0})) --mode=${MODE:-fight} > /tmp/m_p$i.log 2>&1 &
done
sleep $((SECS+9)); kill $RP 2>/dev/null
echo "--- server"; grep -v "^$" /tmp/m_server.log | grep -v "Godot Engine" | cut -c1-260 | tail -${TAIL:-14}
for f in /tmp/m_p*.log; do grep -v "^$" $f | grep -v "Godot Engine" | cut -c1-700 | tail -${TAIL:-8}; done
echo "--- relay"; tail -2 /tmp/m_relay.log
