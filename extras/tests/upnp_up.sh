ip netns exec rtA iptables -A FORWARD -m conntrack --ctstate DNAT -j ACCEPT
ip netns exec rtA bash -c 'cd /etc/miniupnpd && bash ./nft_init.sh >/dev/null 2>&1'; (ip netns exec rtA miniupnpd -d -f /tmp/upnp.conf > /tmp/upnpd.log 2>&1 &); sleep 1.5
ip netns exec rtA nft insert rule inet filter forward iifname "a1" accept
ip netns exec rtA nft insert rule inet filter forward ct state established,related accept
ip netns exec rtA nft insert rule inet filter forward ct status dnat accept
