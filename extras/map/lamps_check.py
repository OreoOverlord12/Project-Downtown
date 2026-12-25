"""How bright is each room? prints the mean light on floors and walls per interior, and suggests lamp factors"""
import sys,json
import numpy as np
import city,build
from build import pack
q=sys.argv[1] if len(sys.argv)>1 else 'final'
s=city.main(q); W,H={'draft':(2048,2048),'final':(4096,4096)}[q]; scale=1.0
while pack(s.charts,scale,W)>H: scale*=.97
lm=np.fromfile('out/city.lightmap',np.uint8).reshape(H,W,4)
out={}
for cn,ch in s.chunks.items():
    if not cn.endswith('_in') or 'wall' not in ch: continue
    l=np.concatenate(ch['wall'].l2); ids=np.unique(l[:,0].astype(int)); vals={'floor low':[], 'wall low':[], 'floor up':[], 'wall up':[]}
    for i in ids:
        c=s.charts[i]; a=lm[c['y']+1:c['y']+c['th']-1,c['x']+1:c['x']+c['tw']-1,:3].astype(np.float32)/255; a=(a*a*4).mean(2).reshape(-1)
        n=np.asarray(c['n']); o=np.asarray(c['o']); y=o[1]+np.asarray(c['v'])[1]*c['h']/2; k=('floor' if n[1]>.5 else 'wall' if abs(n[1])<.5 else None)
        if k: vals[k+(' up' if y>3.4 else ' low')].append(a)
    out[cn]={k:round(float(np.concatenate(v).mean()),3) for k,v in vals.items() if v}; print(cn,out[cn])
