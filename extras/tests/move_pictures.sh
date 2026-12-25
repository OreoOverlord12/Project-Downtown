# pictures: B has a real picture. mvp.sh "<homes>" "<events>" <secs> ; the host A is started normally
. "$(dirname "${BASH_SOURCE[0]}")/move_net.sh"; upx "$1" "" "$LAG"; play A --do=host --codeout=$D/code --secs=$3 --class=0 $AX; for i in $(seq 60); do [ -s $D/code ] && break; sleep 0.3; done
L="$D/B/godot/app_userdata/Class Shooter"; mkdir -p "$L"; cp /tmp/settings_fast.cfg "$L/settings.cfg"; look B --do=code --secs=$3 --class=${BC:-1} --walk=0 $BX; for h in $WHO; do play $h --do=code --secs=$3 --class=2; done
for i in $(seq 200); do grep -aq "IN after" $D/B.txt && break; sleep 0.3; done; T0=$(date +%s.%N)
at(){ python3 -c "import time,sys; d=$T0+$1-time.time(); time.sleep(max(0,d))"; }
echo "$2" | tr ';' '\n' | while read -r s cmd; do [ -z "$s" ] && continue; at $s; echo "[-- $(python3 -c 'import time; print("%.2f"%(time.time()%1000))')] ### $cmd"; eval "$cmd"; done
at ${E:-$3}; show; down
