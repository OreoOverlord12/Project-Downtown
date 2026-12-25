# Pretend homes for the move tests. up "<homes>" "<strict homes>" ; down ; kd <pid>
L=(A B C D E F G H)
up(){ HOMES="$1"; SYM="$2"; ip netns add mnet; ip netns exec mnet ip link set lo up; ip netns exec mnet sysctl -qw net.ipv4.ip_forward=1; i=0
 for h in $HOMES; do p=m$h; r=mr$h; for q in $p $r; do ip netns add $q; ip netns exec $q ip link set lo up; done
 ip link add l0 netns $p type veth peer name l1 netns $r; ip link add w0 netns $r type veth peer name w$h netns mnet
 ip netns exec $p ip addr add 192.168.1.10/24 dev l0; ip netns exec $p ip link set l0 up; ip netns exec $r ip addr add 192.168.1.1/24 dev l1; ip netns exec $r ip link set l1 up; ip netns exec $r ip addr add 5.5.$((10+i)).2/24 dev w0; ip netns exec $r ip link set w0 up; ip netns exec mnet ip addr add 5.5.$((10+i)).1/24 dev w$h; ip netns exec mnet ip link set w$h up
 ip netns exec $p ip route add default via 192.168.1.1; ip netns exec $r ip route add default via 5.5.$((10+i)).1; ip netns exec $r sysctl -qw net.ipv4.ip_forward=1
 X=""; [[ " $SYM " = *" $h "* ]] && X="--random-fully"; R="ip netns exec $r iptables"
 $R -t nat -A POSTROUTING -o w0 -j MASQUERADE $X; $R -P FORWARD DROP; $R -A FORWARD -i l1 -j ACCEPT; $R -A FORWARD -m state --state ESTABLISHED,RELATED -j ACCEPT; $R -P INPUT DROP; $R -A INPUT -i lo -j ACCEPT; $R -A INPUT -i l1 -j ACCEPT; $R -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
 i=$((i+1)); done
 I="ip netns exec mnet"; PIDS=(); $I python3 /home/claude/tools/stun_server.py 5.5.10.1:3478 5.5.11.1:3479 >/dev/null 2>&1 & PIDS+=($!)
 (cd /home/claude/peertest; exec ip netns exec mnet npx peerjs --port 9100 --host 0.0.0.0 --key peerjs --path / >/dev/null 2>&1) & PIDS+=($!)
 printf 'listener 1883 0.0.0.0\nallow_anonymous true\n' >/tmp/mqm.conf; $I mosquitto -c /tmp/mqm.conf >/dev/null 2>&1 & PIDS+=($!)
 ST="--stun=5.5.10.1:3478,5.5.11.1:3479 --broker=ws://5.5.10.1:9100/peerjs --boards=5.5.10.1:1883"; D=$(mktemp -d /tmp/mv.XXXXXX); echo $D > /tmp/mv_dir; sleep 2.5; }
kd(){ for c in $(pgrep -P $1); do kd $c; done; kill ${2:--TERM} $1 2>/dev/null; }
# everything in one home, servers that live on included
killhome(){ for p in $(ip netns pids m$1); do kill -9 $p 2>/dev/null; done; }
play(){ local h=$1; shift; mkdir -p $D/$h; ip netns exec m${h:0:1} env HOME=$D/$h XDG_DATA_HOME=$D/$h ${GODOT:-timeout ${T:-150} godot --headless --path ${PROJ:-/home/claude/gh/class-shooter}} --script /home/claude/tools/boot.gd -- --node=/home/claude/tools/move.gd --name=P$h --code=$D/code "$@" $ST > $D/$h.txt 2>&1 & }
down(){ for h in $HOMES $MORE; do killhome $h; done; for p in ${PIDS[@]}; do kd $p; done; sleep 0.3; wait 2>/dev/null; for h in $HOMES $MORE; do ip netns del m$h; ip netns del mr$h; done 2>/dev/null; ip netns del mnet 2>/dev/null; }
show(){ cat $D/[A-HZ]*.txt | grep -a "^\[P" | sort -t' ' -k2 -s | cut -c1-${W:-230}; grep -a "SCRIPT ERROR" -A4 $D/[A-H]*.txt | head -${E:-20}; }
# the home whose player hosts now, from the latest report of anybody
hosthome(){ cat $D/[A-H]*.txt | grep -a "NOW IN GEN" | sort -t' ' -k2 -s | tail -1 | sed -E 's/.*host P([A-H]).*/\1/'; }
killhost(){ local h=$(hosthome); [ -z "$h" ] && h=A; echo "      kills $h"; killhome $h; }
cuthost(){ local h=$(hosthome); [ -z "$h" ] && h=A; echo "      cuts off $h"; echo $h > $D/cut; ip netns exec mr$h ip link set w0 down; }
mend(){ local h=$(cat $D/cut); local i=$(python3 -c "print('$HOMES'.split().index('$h')+10)"); ip netns exec mr$h ip link set w0 up; ip netns exec mr$h ip route add default via 5.5.$i.1; echo "      $h is back online"; }
# whoever is getting ready to host right now
nexthome(){ for x in $HOMES; do grep -aq "My PC takes over" $D/$x.txt && ! grep -aq "NOW IN GEN [1-9]" $D/$x.txt && echo $x && return; done; }
killnext(){ local h=$(nexthome); echo "      kills the next in line: $h"; [ -n "$h" ] && killhome $h; }
# lag <home> <ms one way> [loss %] : on that home's way out and in
lag(){ ip netns exec mr$1 tc qdisc replace dev w0 root netem delay ${2}ms loss ${3:-0}%; ip netns exec mnet tc qdisc replace dev w$1 root netem delay ${2}ms loss ${3:-0}%; }
