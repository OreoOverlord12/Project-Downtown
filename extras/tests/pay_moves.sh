# pay_moves.sh [numbers] : everybody gets the right pay, and only once, whatever happens to the host. Every player is somebody new
# in a home of their own. Needs what move_test.sh needs. The texts end up in /tmp/pay_moves/<number>.txt
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; mkdir -p /tmp/pay_moves; N="--new=1"
again(){ local h=$1; echo "      $h starts the game again"; mv $D/$h.txt $D/${h}1.txt; T=300 play $h --do=code --new=1 --secs=$2 --class=0; }; export -f again
run(){ [ -n "$ONLY" ] && [[ " $ONLY " != *" $1 "* ]] && return; echo "== $1: $2"; T=$(($6+60)) GAP=1 timeout $(($6+90)) bash "$HERE/move_test.sh" "$3" "" "$4" "$5" $6 > /tmp/pay_moves/$1.txt 2>&1; python3 "$HERE/pay_check.py" "$(cat /tmp/mv_dir)"; grep -a "SCRIPT ERROR" -A3 /tmp/pay_moves/$1.txt | head -8; }
ONLY="$*"
run 1 "three players, two whole matches" "A B C" "A=$N --minutes=2 --goal=0|B=$N|C=$N" "" 270
run 2 "the host leaves in the middle and comes back" "A B C" "A=$N --minutes=3 --goal=0 --stay=1|B=$N|C=$N" "45 hostleaves; 80 comeback" 205
run 3 "the host's PC crashes and starts the game again" "A B C" "A=$N --minutes=3 --goal=0|B=$N|C=$N" "50 killhost; 70 again A 130" 205
run 4 "the host leaves on the final scoreboard" "A B C" "A=$N --minutes=2 --goal=0 --leaveat=ended --after=3 --stay=1|B=$N|C=$N" "" 200
run 5 "the host's PC crashes right before the end" "A B C" "A=$N --minutes=2 --goal=0|B=$N|C=$N" "114 killhost; 135 again A 60" 200
run 6 "somebody loses the internet on the final scoreboard" "A B C" "A=$N --minutes=2 --goal=0|B=$N|C=$N" "121 drop B; 150 back B" 200
run 7 "somebody joins late, somebody leaves early" "A B C D" "A=$N --minutes=3 --goal=0|B=$N|C=$N --leave=60 --stay=1|D=$N --wait=120" "" 205
run 8 "bots first, then online with what that paid" "A B" "A=$N --do=practice --minutes=1 --goal=0 --fill=2|B=$N --do=host --minutes=2 --goal=0 --codeout=CODE" "85 order A leave; 90 order A join" 150
run 9 "Quick Match" "A B" "A=$N --do=quick|B=$N --do=quick" "" 100
run 10 "different guns: A has everything, B is new and wants more than that" "A B C" "A=--minutes=1 --goal=0 --class=3 --gun=dmr --second=bat --sight=1|B=$N --class=0 --gun=rifle_heavy --second=revolver --sight=2|C=--class=1 --gun=double --second=revolver --sight=1" "30 order A gear; 31 order B gear; 32 order C gear; 100 order A gear; 101 order B gear" 105
run 11 "a PC that is only the server" "A B C" "A=--do=serve --minutes=1 --goal=0|B=$N|C=$N" "" 165
