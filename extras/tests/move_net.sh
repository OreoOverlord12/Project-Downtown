# like mvnet.sh, but with delay, jitter and loss: LAG="A 20 2 0|B 100 5 1|..." (one way)
. "$(dirname "${BASH_SOURCE[0]}")/move_homes.sh"
setlag(){ local h; LAGS="$1"; : > $D/ctl.new; for h in $HOMES; do l=$(echo "$LAGS" | tr '|' '\n' | grep "^$h " | cut -d' ' -f2-); echo "${l:-15 1 0}" >> $D/ctl.new; done; cat $D/ctl.new > $D/ctl; }
lag(){ LAGS="$1 $2 $3 $4|$(echo "$LAGS" | tr '|' '\n' | grep -v "^$1 " | tr '\n' '|')"; setlag "$LAGS"; }
cuthost(){ local h=$(hosthome); [ -z "$h" ] && h=A; echo "      cuts off $h"; echo $h > $D/cut; lag $h 0 0 100; }
mend(){ local h=$(cat $D/cut); lag $h ${1:-15} 1 0; echo "      $h is back online"; }
upx(){ HOMES="$1"; SYM="$2"; D=$(mktemp -d /tmp/mv.XXXXXX); echo $D > /tmp/mv_dir; ip netns add mnet; ip netns exec mnet ip link set lo up; R=""; for h in $HOMES; do for q in m$h mr$h; do ip netns add $q; ip netns exec $q ip link set lo up; done; R="$R mr$h"; done
 setlag "$3"; PIDS=(); /home/claude/tools/inet $D/ctl mnet $R > $D/inet.txt 2>&1 & PIDS+=($!); for k in $(seq 50); do grep -q up $D/inet.txt && break; sleep 0.1; done
 i=0; for h in $HOMES; do p=m$h; r=mr$h; ip link add l0 netns $p type veth peer name l1 netns $r
 ip netns exec $p ip addr add 192.168.1.10/24 dev l0; ip netns exec $p ip link set l0 up; ip netns exec $r ip addr add 192.168.1.1/24 dev l1; ip netns exec $r ip link set l1 up; ip netns exec $r ip addr add 5.5.$((10+i)).2/24 dev w0; ip netns exec $r ip link set w0 up txqueuelen 2000
 ip netns exec $p ip route add default via 192.168.1.1; ip netns exec $r ip route add default dev w0; ip netns exec $r sysctl -qw net.ipv4.ip_forward=1; ip netns exec mnet ip addr add 5.5.$((10+i)).1/24 dev w0
 X=""; [[ " $SYM " = *" $h "* ]] && X="--random-fully"; Q="ip netns exec $r iptables"
 $Q -t nat -A POSTROUTING -o w0 -j MASQUERADE $X; $Q -P FORWARD DROP; $Q -A FORWARD -i l1 -j ACCEPT; $Q -A FORWARD -m state --state ESTABLISHED,RELATED -j ACCEPT; $Q -P INPUT DROP; $Q -A INPUT -i lo -j ACCEPT; $Q -A INPUT -i l1 -j ACCEPT; $Q -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
 i=$((i+1)); done; ip netns exec mnet ip link set w0 up txqueuelen 2000
 I="ip netns exec mnet"; [ $i -lt 2 ] && $I ip addr add 5.5.11.1/24 dev w0; $I python3 /home/claude/tools/stun_server.py 5.5.10.1:3478 5.5.11.1:3479 >/dev/null 2>&1 & PIDS+=($!)
 (cd /home/claude/peertest; exec ip netns exec mnet npx peerjs --port 9100 --host 0.0.0.0 --key peerjs --path / >/dev/null 2>&1) & PIDS+=($!)
 printf 'listener 1883 0.0.0.0\nallow_anonymous true\n' >/tmp/mqm.conf; $I mosquitto -c /tmp/mqm.conf >/dev/null 2>&1 & PIDS+=($!)
 for h in $HOMES; do L="$D/$h/godot/app_userdata/Class Shooter/logs"; mkdir -p "$L"; tail -n +1 -F "$L/server.log" > $D/$h.slog 2>/dev/null & PIDS+=($!); done
 ST="--stun=5.5.10.1:3478,5.5.11.1:3479 --broker=ws://5.5.10.1:9100/peerjs --boards=5.5.10.1:1883"; sleep 2.5; }
drop(){ echo "      $1 has no internet"; lag $1 0 0 100; }
back(){ lag $1 ${2:-20} 2 0; echo "      $1 has internet again"; }
wall(){ for q in FORWARD; do ip netns exec mr$1 iptables -I $q -d 5.5.$2.2 -j DROP; ip netns exec mr$1 iptables -I $q -s 5.5.$2.2 -j DROP; done; echo "      wall between $1 and 5.5.$2.2"; }
nowall(){ ip netns exec mr$1 iptables -D FORWARD 1; ip netns exec mr$1 iptables -D FORWARD 1; echo "      wall gone"; }
WLOG="/tmp/wine/drive_c/users/root/AppData/Roaming/Godot/app_userdata/Class Shooter/logs"
winplay(){ local h=$1; shift; rm -f "$WLOG"/*; ip netns exec m$h /tmp/winclient.sh --join=$(cat $D/code) $ST > $D/win$h.txt 2>&1 & echo "      Windows player starts at $h"; }
# only the game (the server it started lives on), as after a crash of the game itself
killgame(){ local h=${1:-$(hosthome)}; [ -z "$h" ] && h=A; for p in $(ip netns pids m$h); do if ! tr '\0' ' ' < /proc/$p/cmdline | grep -q -- "--server"; then kill -9 $p 2>/dev/null; fi; done; echo "      the game of $h crashes, servers there: $(for p in $(ip netns pids m$h); do tr '\0' ' ' < /proc/$p/cmdline | grep -c -- "--server"; done | paste -sd+ | bc)"; }
servers(){ for h in $HOMES; do n=0; for p in $(ip netns pids m$h 2>/dev/null); do tr '\0' ' ' < /proc/$p/cmdline | grep -q -- "--server" && n=$((n+1)); done; echo -n "      $h: $n server(s)"; done; echo; }
winquick(){ local h=$1; shift; rm -f "$WLOG"/*; ip netns exec m$h /tmp/winclient.sh --quick $ST > $D/win$h.txt 2>&1 & echo "      Windows player starts a Quick Match at $h"; }
winps(){ for p in $(ip netns pids m$1); do echo "$p: $(tr '\0' ' ' < /proc/$p/cmdline | cut -c1-200)"; done; }
wingame(){ for p in $(ip netns pids m$1); do c=$(tr '\0' ' ' < /proc/$p/cmdline); if echo "$c" | grep -q "^Class Shooter.exe\|^timeout"; then kill -9 $p; fi; done; sleep 0.3; echo "      the Windows game at $1 crashed; still there: $(winps $1 | grep -c -- 'Class Shooter.exe --headless --log-file') server"; }
# with a real window (slow here, no graphics card)
wingui(){ local h=$1; rm -f "$WLOG"/*; (cd /home/claude/builds/windows; exec ip netns exec m$h timeout 200 /home/claude/tools/w.sh "Class Shooter.exe" --audio-driver Dummy --resolution 320x180 -- --quick $ST) > $D/win$h.txt 2>&1 & echo "      Windows game with a window starts a Quick Match at $h"; }
winclose(){ echo "      closing the window at $1"; (cd /tmp; ip netns exec m$1 timeout 20 /home/claude/tools/w.sh taskkill /im "Class Shooter.exe" 2>&1 | tr -d '\r' | grep -v "^$"); }
shotx(){ import -window root $1 2>/dev/null || xwd -root -silent | convert xwd:- $1; }
order(){ echo $2 > $D/P$1.cmd; }
# a firewall on the PC itself, like the one in Windows: nothing comes in that wasn't asked for
wallpc(){ for h in $*; do I="ip netns exec m$h iptables"; $I -P INPUT DROP; $I -A INPUT -i lo -j ACCEPT; $I -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT; done; echo "      firewall on the PCs of $*"; }
pages(){ for h in $HOMES; do n=$(ls $D/$h/godot/app_userdata/*/logbook 2>/dev/null | wc -l); echo -n "      $h: $n page(s)"; done; echo; }
# a player with a real picture (slow here)
look(){ local h=$1; shift; GODOT="xvfb-run -a -s \"-screen 0 ${RES:-1280x720}x24\" timeout ${T:-200} godot --path ${PROJ:-/home/claude/class-shooter} --audio-driver Dummy --resolution ${RES:-1280x720}"; mkdir -p $D/$h; ip netns exec m${h:0:1} env VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json XDG_RUNTIME_DIR=/tmp/xdg HOME=$D/$h XDG_DATA_HOME=$D/$h xvfb-run -a -s "-screen 0 ${RES:-1280x720}x24" timeout ${T:-200} godot --path ${PROJ:-/home/claude/class-shooter} --audio-driver Dummy --resolution ${RES:-1280x720} --script /home/claude/tools/boot.gd -- --node=/home/claude/tools/move.gd --name=P$h --code=$D/code --pics=1 "$@" $ST > $D/$h.txt 2>&1 & GODOT=""; unset GODOT; }
hostleaves(){ local h=$(hosthome); h=${h:-A}; echo "      $h leaves"; echo leave > $D/P$h.cmd; echo $h > $D/lastleft; }
comeback(){ local h=$(cat $D/lastleft); echo "      $h joins"; echo join > $D/P$h.cmd; }
# a second PC in the same home: pc2 <home> <its letter>
pc2(){ local r=mr$1 p=m$2; ip netns add $p; ip netns exec $p ip link set lo up; ip netns exec $r ip link add br0 type bridge || { echo "no bridge here"; return; }; ip netns exec $r ip addr flush dev l1; ip netns exec $r ip link set l1 master br0; ip link add l0 netns $p type veth peer name l2 netns $r; ip netns exec $r ip link set l2 master br0; ip netns exec $r ip link set l2 up; ip netns exec $r ip addr add 192.168.1.1/24 dev br0; ip netns exec $r ip link set br0 up; ip netns exec $p ip addr add 192.168.1.11/24 dev l0; ip netns exec $p ip link set l0 up; ip netns exec $p ip route add default via 192.168.1.1; ip netns exec $r iptables -A INPUT -i br0 -j ACCEPT; ip netns exec $r iptables -A FORWARD -i br0 -j ACCEPT; ip netns exec m$1 ping -c1 -W1 192.168.1.11 | grep -c "1 received" | sed 's/^/      the two PCs see each other: /'; MORE="$2"; }
