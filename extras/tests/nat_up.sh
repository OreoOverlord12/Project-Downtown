#!/bin/bash
# Two homes behind routers, joined by a pretend internet. $1 = "sym" makes home B's router hand out random ports.
for n in pcA rtA net rtB pcB; do ip netns del $n 2>/dev/null; done
for n in pcA rtA net rtB pcB; do ip netns add $n; ip netns exec $n ip link set lo up; done
L(){ ip link add $1 type veth peer name $3; ip link set $1 netns $2; ip link set $3 netns $4; ip netns exec $2 ip addr add $5 dev $1; ip netns exec $4 ip addr add $6 dev $3; ip netns exec $2 ip link set $1 up; ip netns exec $4 ip link set $3 up; }
L a0 pcA a1 rtA 192.168.1.10/24 192.168.1.1/24
L a2 rtA a3 net 5.5.5.7/24 5.5.5.1/24
L b0 pcB b1 rtB 192.168.0.20/24 192.168.0.1/24
L b2 rtB b3 net 6.6.6.4/24 6.6.6.1/24
ip netns exec pcA ip route add default via 192.168.1.1; ip netns exec pcB ip route add default via 192.168.0.1
ip netns exec rtA ip route add default via 5.5.5.1; ip netns exec rtB ip route add default via 6.6.6.1
for r in rtA rtB net; do ip netns exec $r sysctl -qw net.ipv4.ip_forward=1; done
nat(){ ip netns exec $1 iptables -t nat -A POSTROUTING -o $2 -j MASQUERADE $4; ip netns exec $1 iptables -P FORWARD DROP; ip netns exec $1 iptables -A FORWARD -i $3 -j ACCEPT; ip netns exec $1 iptables -A FORWARD -m state --state ESTABLISHED,RELATED -j ACCEPT; ip netns exec $1 iptables -P INPUT DROP; ip netns exec $1 iptables -A INPUT -i lo -j ACCEPT; ip netns exec $1 iptables -A INPUT -i $3 -j ACCEPT;  ip netns exec $1 iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT; }
nat rtA a2 a1 ""; nat rtB b2 b1 "$([ "$1" = sym ] && echo --random-fully)"

# $2 = six: both homes also have the newer kind of address, behind normal router firewalls
if [ "$2" = six ]; then
 A(){ ip netns exec $1 ip -6 addr add $2 dev $3 nodad; }
 A pcA 2001:db8:a::10/64 a0; A rtA 2001:db8:a::1/64 a1; A rtA 2001:db8:f1::2/64 a2; A net 2001:db8:f1::1/64 a3; A pcB 2001:db8:b::20/64 b0; A rtB 2001:db8:b::1/64 b1; A rtB 2001:db8:f2::2/64 b2; A net 2001:db8:f2::1/64 b3
 ip netns exec pcA ip -6 route add default via 2001:db8:a::1; ip netns exec pcB ip -6 route add default via 2001:db8:b::1; ip netns exec rtA ip -6 route add default via 2001:db8:f1::1; ip netns exec rtB ip -6 route add default via 2001:db8:f2::1
 ip netns exec net ip -6 route add 2001:db8:a::/64 via 2001:db8:f1::2; ip netns exec net ip -6 route add 2001:db8:b::/64 via 2001:db8:f2::2
 for r in rtA rtB net; do ip netns exec $r sysctl -qw net.ipv6.conf.all.forwarding=1; done
 for q in "rtA a1" "rtB b1"; do set -- $q; ip netns exec $1 ip6tables -P FORWARD DROP; ip netns exec $1 ip6tables -A FORWARD -i $2 -j ACCEPT; ip netns exec $1 ip6tables -A FORWARD -m state --state ESTABLISHED,RELATED -j ACCEPT; done
fi # SIX
