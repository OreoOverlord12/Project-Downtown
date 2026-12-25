# A Windows PC (home B) starts a Quick Match and hosts it; others join by Quick Match: mvw.sh "<others>" "<events>" <secs>
. "$(dirname "${BASH_SOURCE[0]}")/move_net.sh"; HO="$1"; upx "B $HO" "$SYMS" "$LAG"; TOT=$3
${WINHOW:-winquick} B; for i in $(seq 100); do grep -q "Server ready" "$WLOG/server.log" 2>/dev/null && break; sleep 0.3; done; sleep 4; T0=$(date +%s.%N); c=0
for h in $HO; do play $h --do=quick --secs=$TOT --class=$((c%4)); c=$((c+1)); sleep 1.5; done
at(){ python3 -c "import time,sys; d=$T0+$1-time.time(); time.sleep(max(0,d))"; }
echo "$2" | tr ';' '\n' | while read -r s cmd; do [ -z "$s" ] && continue; at $s; echo "[-- $(python3 -c 'import time; print("%.2f"%(time.time()%1000))')] ### $cmd"; eval "$cmd"; done
at $TOT; show; echo "-- the server on Windows:"; tr -d '\r' < "$WLOG/server.log" | grep "server\]\|ERROR: [^C]" | tail -${N:-14} | cut -c1-150; echo "-- the game on Windows:"; tr -d '\r' < $D/winB.txt | grep "\[net\]\|ERROR: [^C]\|SCRIPT" | tail -${N:-14} | cut -c1-150; down
