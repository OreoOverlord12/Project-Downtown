#!/bin/bash
# net_test.sh <name> <router: normal|sym> <six|no> <services: all|boards|peerjs|none> <A does> <B does> [gap]
N=$1; /home/claude/tools/nat_up.sh $2 $3 >/dev/null 2>&1; [ "$8" = house ] && { :; }
I="ip netns exec net"; ST="--stun=5.5.5.1:3478,6.6.6.1:3479"; SV="5.5.5.1:3478 6.6.6.1:3479"
[ "$3" = six ] && { ST="$ST,[2001:db8:f1::1]:3478"; SV="$SV [2001:db8:f1::1]:3478"; }
$I python3 /home/claude/tools/stun_server.py $SV & P1=$!
P2=; P3=
[[ $4 = all || $4 = peerjs ]] && { cd /home/claude/peertest; $I npx peerjs --port 9100 --host 0.0.0.0 --key peerjs --path / >/tmp/peer2.txt 2>&1 & P2=$!; }
[[ $4 = all || $4 = boards ]] && { printf 'listener 1883 0.0.0.0\nallow_anonymous true\n' >/tmp/mqn.conf; $I mosquitto -c /tmp/mqn.conf >/dev/null 2>&1 & P3=$!; }
sleep 3; ST="$ST --broker=ws://5.5.5.1:9100/peerjs --boards=5.5.5.1:1883,6.6.6.1:1883"; F=/home/claude/tools/flow.sh; export T=90; rm -f /tmp/gc; mkdir -p /tmp/homeA /tmp/homeB
G=${7:-9}; B2=pcB; [ "$8" = house ] && B2=pcA
ip netns exec pcA env HOME=/tmp/homeA XDG_DATA_HOME=/tmp/homeA $F --do=$5 --name=Ann --secs=$((G+20)) --codeout=/tmp/gc $ST >/tmp/na.txt 2>&1 & Q=$!
sleep $G; ip netns exec $B2 env HOME=/tmp/homeB XDG_DATA_HOME=/tmp/homeB $F --do=$6 --name=Ben --secs=5 --code=/tmp/gc $ST ${9} >/tmp/nb.txt 2>&1
echo "=== $N: $(grep -aq "Ben joined" /tmp/na.txt && echo "BEN GOT INTO ANN'S MATCH" || (grep -aq "Ann joined from [^1]" /tmp/nb.txt && echo "ANN GOT INTO BEN'S MATCH" || echo "separate")) $(grep -ao "\[quick\] .*\|after [0-9.]* s\|message: .*" /tmp/nb.txt | head -3 | tr '\n' ';')"
[ -n "$V" ] && { grep "net\]\|server\]\|quick\]\|SCRIPT\|ERROR" /tmp/na.txt | cut -c1-170; echo --; grep "net\]\|server\]\|quick\]\|SCRIPT\|ERROR" /tmp/nb.txt | cut -c1-170; }
grep -h "SCRIPT ERROR" -A2 /tmp/na.txt /tmp/nb.txt | head -6
for p in $P1 $P2 $P3 $Q; do for c in $(pgrep -P $p); do for d in $(pgrep -P $c); do kill $d 2>/dev/null; done; kill $c 2>/dev/null; done; kill $p 2>/dev/null; done; wait 2>/dev/null
