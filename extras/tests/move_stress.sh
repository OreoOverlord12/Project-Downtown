# stress.sh <seed> "<homes>" "<strict>" <secs of trouble> : random trouble for a whole match, then everybody has to end up in the same one
. "$(dirname "${BASH_SOURCE[0]}")/move_net.sh"; RANDOM=$1; ALL="$2"; upx "$2" "$3" "$LAG"; TOT=$4; T=$((TOT+120)); END=$((TOT+100)); declare -A ST8
ts(){ python3 -c 'import time; print("%.2f"%(time.time()%1000))'; }
note(){ echo "[-- $(ts)] $*"; }
exec 2>/dev/null; F1=1; for h in $ALL; do if [ $F1 = 1 ]; then play $h --do=host --minutes=${MIN:-60} --goal=0 --codeout=$D/code --secs=$END --class=0; F1=0; for i in $(seq 60); do [ -s $D/code ] && break; sleep 0.3; done; else play $h --do=code --secs=$END --class=$((RANDOM%4)); sleep 1; fi; ST8[$h]=in; done
sleep 6; T0=$(date +%s); note "everybody started; load $(cut -d' ' -f1 /proc/loadavg)"
declare -A BACK; WHAT=(hleave hleave hcrash hcrash hcut gleave gcrash gcut nothing)
alive(){ local n=0; for h in $ALL; do [ "${ST8[$h]}" = in ] && n=$((n+1)); done; echo $n; }
guest(){ local hh=$1; local l=(); for h in $ALL; do [ "${ST8[$h]}" = in ] && [ $h != "$hh" ] && l+=($h); done; [ ${#l[@]} -gt 0 ] && echo ${l[$((RANDOM%${#l[@]}))]}; }
NEXT=$((T0+3))
while :; do now=$(date +%s); [ $((now-T0)) -ge $TOT ] && break
 for h in $ALL; do if [ -n "${BACK[$h]}" ] && [ $now -ge ${BACK[$h]} ]; then BACK[$h]=""; case ${ST8[$h]} in out) note "$h joins again"; echo join > $D/P$h.cmd;; dead) note "$h starts the game again"; mv $D/$h.txt $D/$h$now.txt; T=$((END-(now-T0)+20)) play $h --do=code --secs=$((END-(now-T0))) --class=$((RANDOM%4));; cut) note "$h has internet again"; back $h >/dev/null;; esac; ST8[$h]=in; fi; done
 if [ $now -ge $NEXT ]; then NEXT=$((now+7+RANDOM%9)); hh=$(hosthome); hh=${hh:-A}; w=${WHAT[$((RANDOM%${#WHAT[@]}))]}
  if [ $(alive) -ge 4 ]; then x=$hh; [ ${w:0:1} = g ] && x=$(guest $hh); if [ -n "$x" ] && [ "${ST8[$x]}" = in ]; then case $w in
   *leave) note "$x leaves ($w)"; echo leave > $D/P$x.cmd; ST8[$x]=out;; *crash) note "$x's PC crashes ($w)"; killhome $x; ST8[$x]=dead;; *cut) note "$x loses internet ($w)"; drop $x >/dev/null; ST8[$x]=cut;; esac; [ "$w" != nothing ] && BACK[$x]=$((now+6+RANDOM%22)); fi; fi; fi
 sleep 0.5; done
for h in $ALL; do case "${ST8[$h]}" in out) echo join > $D/P$h.cmd;; dead) mv $D/$h.txt $D/${h}x.txt; T=100 play $h --do=code --secs=80 --class=0;; cut) back $h >/dev/null;; esac; done
note "no more trouble; load $(cut -d' ' -f1 /proc/loadavg)"; sleep ${CALM:-55}; for h in $ALL; do echo state > $D/P$h.cmd; done; sleep 2; echo "== in the end:"; grep -ah "STATE" $D/[A-H].txt | cut -c1-260; W=${W:-190}; show > /tmp/stress_$1.txt; grep -a "SCRIPT ERROR\|^ERROR" -A3 $D/[A-H]*.txt | grep -v "^--" | sort | uniq -c | sort -rn | head -12; grep -ah "SCRIPT ERROR" -A3 $D/*/godot/app_userdata/*/logs/*.log | head; down
