cd /home/claude/builds/linux; X=./ProjectDowntown.x86_64
timeout 60 $X --headless -- --server --port=25300 --bots=1 --team-size=8 --no-internet >/dev/null 2>&1 & 
/home/claude/tools/lagrelay 25350 127.0.0.1 25300 140 25 2 2>/dev/null & R=$!
sleep 2; cd /home/claude/class-shooter
C(){ timeout 60 godot --headless --path . --script /home/claude/tools/boot.gd -- --node=/home/claude/tools/run_client.gd "$@" 2>&1 | grep -E "^\[|SCRIPT|ERROR" | cut -c1-420; }
C --addr=127.0.0.1:25300 --name=Tester --class=0 --secs=45 & C --addr=127.0.0.1:25350 --name=FarFriend --class=3 --secs=44 --seed=4 & sleep 52; kill $R; pkill -f "server --port=25300"
