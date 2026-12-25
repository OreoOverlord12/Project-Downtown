"""runs the scanner and groups what it finds by object: scan.py [rays] [min count]"""
import numpy as np, subprocess, sys, re, os
from collections import defaultdict
if '-n' not in sys.argv: subprocess.run('SCAN=1 python3 city.py final | tail -1',shell=True,check=True)
f=open('/tmp/city.in','rb').read(); hi=np.frombuffer(f,np.int32,16); nv,nt=int(hi[0]),int(hi[1]); o=64+128
P=np.frombuffer(f,np.float32,nv*3,o).reshape(-1,3); o+=nv*(12+12+12+8+4); T=np.frombuffer(f,np.uint32,nt*3,o).reshape(-1,3)
c=np.round(P[T].mean(1)*2000).astype(np.int64); n=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-20
d=defaultdict(list); [d[k].append(i) for i,k in enumerate(map(tuple,c))]; two=np.zeros(nt,np.uint8)
for v in d.values():
    if len(v)>1:
        for a in v:
            if any(n[a]@n[b]<-.99 for b in v if b!=a): two[a]=1
two.tofile('/tmp/city.two'); w=np.load('/tmp/city_who.npz')
out=subprocess.run(['./scan','/tmp/city.in',sys.argv[1] if len(sys.argv)>1 else '600','4000'],capture_output=True,text=True).stdout.splitlines(); mode=''; G={}
for l in out:
    if l.startswith('---'): mode=l; continue
    m=re.match(r'\s*(\d+) at\s+(\S+)\s+(\S+)\s+(\S+)\s+faces\s+(\S+)\s+(\S+)\s+(\S+)\s+from\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+) m #(\d+)',l)
    if not m: print(l); continue
    v=T[int(m[12])][0]; k=[i for i,(b,c_) in enumerate(w['base']) if b<=v<b+c_][0]; ob=int(w['ob'][v]); key=(mode,w['names'][k],ob); g=G.setdefault(key,[0,None,0]); g[0]+=int(m[1]); g[2]+=1
    if g[1] is None: q=np.flatnonzero(w['ob'][w['base'][k][0]:w['base'][k][0]+w['base'][k][1]]==ob)+w['base'][k][0]; b=P[q]; g[1]='%s | box %s .. %s | layer %d | at %s %s %s faces %s %s %s from %s %s %s'%(w['names'][k],np.round(b.min(0),2).tolist(),np.round(b.max(0),2).tolist(),w['lay'][v],*[m[i] for i in range(2,11)])
mn=int(sys.argv[2]) if len(sys.argv)>2 and sys.argv[2][0]!='-' else 20
for k,g in sorted(G.items(),key=lambda q:(q[0][0],-q[1][0])):
    if g[0]>=mn: print(k[0][:12],g[0],g[2],g[1])
