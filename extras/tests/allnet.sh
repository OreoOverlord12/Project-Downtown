cd /home/claude/tools
./net_test.sh "1 all services" normal no all quick quick
./net_test.sh "2 PeerJS down" normal no boards quick quick
./net_test.sh "3 boards down" normal no peerjs quick quick
./net_test.sh "4 both press at once (all)" normal no all quick quick 0
./net_test.sh "5 both press at once (boards only)" normal no boards quick quick 0
./net_test.sh "6 game code, friends only" normal no all host code 16
./net_test.sh "7 game code, PeerJS down" normal no boards host code 16
./net_test.sh "8 difficult router" sym no all quick quick
./net_test.sh "10 same house" normal no all quick quick 9 house
./net_test.sh "11 same house, nothing online answers" normal no none quick quick 22 house
./net_test.sh "12 same house, code" normal no all host code 16 house
./net_test.sh "13 different homes, nothing answers" normal no none quick quick 14
echo ALL DONE
