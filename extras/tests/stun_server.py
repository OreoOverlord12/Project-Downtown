import socket,struct,sys,select
M=0x2112A442; socks=[]
for a in sys.argv[1:]:
    six=a[0]=='['; ip,p=(a[1:].split(']:') if six else a.split(':')); s=socket.socket(socket.AF_INET6 if six else socket.AF_INET,socket.SOCK_DGRAM)
    if six: s.setsockopt(socket.IPPROTO_IPV6,socket.IPV6_V6ONLY,1)
    s.bind((ip,int(p))); socks.append(s)
while True:
    for s in select.select(socks,[],[])[0]:
        d,ad=s.recvfrom(1500); ip,port=ad[:2]
        if len(d)<20 or struct.unpack('>HHI',d[:8])[0]!=1: continue
        if s.family==socket.AF_INET6: k=struct.pack('>I',M)+d[8:20]; body=struct.pack('>HHBBH',0x0020,20,0,2,port^(M>>16))+bytes(x^y for x,y in zip(socket.inet_pton(socket.AF_INET6,ip),k))
        else: n=struct.unpack('>I',socket.inet_aton(ip))[0]; body=struct.pack('>HHBBHI',0x0020,8,0,1,port^(M>>16),n^M)
        s.sendto(struct.pack('>HHI',0x0101,len(body),M)+d[8:20]+body,ad)
