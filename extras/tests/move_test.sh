# mv2.sh "<homes>" "<strict>" "<extra per home: A=... |B=...>" "<events: seconds command; ...>" <total secs>
. "$(dirname "${BASH_SOURCE[0]}")/move_net.sh"; upx "$1" "$2" "$LAG"; X="$3"; EV="$4"; TOT=$5; FIRST=1
opt(){ echo "$X" | tr '|' '\n' | grep "^$1=" | cut -d= -f2-; }
eval "$PRE"; c=0; for h in ${WHO:-$1}; do if [ $FIRST = 1 ]; then play $h --do=${DO:-host} --codeout=$D/code --secs=$TOT --class=0 $(opt $h); FIRST=0; if [ "${DO:-host}" = quick ]; then sleep 13; else for i in $(seq ${CW:-60}); do [ -s $D/code ] && break; sleep 0.3; done; fi; T0=$(date +%s.%N); else c=$((c+1)); play $h --do=${DO2:-code} --secs=$TOT --class=$((c%4)) $(opt $h); sleep ${GAP:-1}; fi; done
at(){ python3 -c "import time,sys; d=$T0+$1-time.time(); time.sleep(max(0,d))"; }
echo "$EV" | tr ';' '\n' | while read -r s cmd; do [ -z "$s" ] && continue; at $s; echo "[-- $(python3 -c 'import time; print("%.2f"%(time.time()%1000))')] ### $cmd"; eval "$cmd"; done
at $TOT; show; for h in ${SHOWNET}; do echo "-- $h"; grep -a "\[net\]" $D/$h.txt | cut -c1-150 | tail -${N:-14}; cat "$D/$h/godot/app_userdata/Class Shooter/logs/server.log" 2>/dev/null | grep -a "server\]\|ERROR" | cut -c1-150 | tail -${N:-16}; done; down
