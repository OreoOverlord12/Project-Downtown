"""Compares the light of the finished city with the light without breakable things (bare.py), and works out which spots of
floors, walls and other things get brighter or darker when one of them is gone. Writes out/bare_*.bin for import_bare.gd."""
import math
from who import *
import cv2
from scipy.spatial import cKDTree
B='/home/claude/art/out/bare'; J=json.load(open(B+'.json')); D=json.load(open('/home/claude/art/out/props.json'))['things']
old=cv2.imread('/tmp/light_old.png',cv2.IMREAD_UNCHANGED)[...,[2,1,0,3]].astype(np.int16); R=old.shape[0]; W=4096
new=np.fromfile(B+'.lightmap',np.uint8).reshape(4096,4096,4)[:R].astype(np.int16)
import build; build.pack(s.charts,1.0,4096); sc=1.0
while build.pack(s.charts,sc,4096)>4096: sc*=.97
# the middle and the corners of every thing, to find whose shadow it was
pts=[];who_=[]
for i,t in enumerate(D):
    for b in t['boxes']:
        c,n_=math.cos(b[6]),math.sin(b[6])
        for x in np.linspace(-1,1,max(2,int(b[3]*4)+1)):
            for y in np.linspace(-1,1,max(2,int(b[4]*4)+1)):
                for z in np.linspace(-1,1,max(2,int(b[5]*4)+1)): lx,lz=x*b[3],z*b[5]; pts.append((b[0]+c*lx+n_*lz,b[1]+y*b[4],b[2]-n_*lx+c*lz)); who_.append(i)
kd=cKDTree(np.array(pts)); who_=np.array(who_); CELL=4; REACH=1.6
diff=np.abs(old-new).max(2); hot=cv2.GaussianBlur(diff.astype(np.float32),(3,3),0)>9; owner=np.full((R//CELL,W//CELL),-1,np.int32); far=np.full((R//CELL,W//CELL),9.0)
for ch in s.charts:
    x,y,w,h=ch['x'],ch['y'],ch['tw'],ch['th']
    if y>=R: continue
    ys,xs=np.nonzero(hot[y:y+h,x:x+w])
    if not len(ys): continue
    u=(xs+.5-1)/ch['dd']; v=(ys+.5-1)/ch['dd']; P=ch['o']+u[:,None]*ch['u']+v[:,None]*ch['v']; d,k=kd.query(P,distance_upper_bound=REACH); ok=np.isfinite(d)
    cy=(ys[ok]+y)//CELL; cx=(xs[ok]+x)//CELL; dd=d[ok]; oo=who_[k[ok]]; o=np.argsort(-dd); owner[cy[o],cx[o]]=oo[o]; far[cy[o],cx[o]]=dd[o]
print('texels that change %.2f%%'%(hot.mean()*100),'cells with an owner',(owner>=0).sum(),'things with cells',len(set(owner[owner>=0].tolist())))
# corners of other things
cl=np.fromfile(B+'.geo',np.uint8); E={(e['chunk'],e['kind']):e for e in J['chunks']}; oldl=json.load(open('/tmp/city_light.json')); lraw=np.fromfile('/tmp/city_light.bin',np.uint8); LO={(q[0],KN[q[1]]):lraw[q[2]:q[2]+q[3]].reshape(-1,4) for q in oldl}
mine_=collections.defaultdict(list); [mine_[(r[0],r[1])].append((r[2],r[2]+r[3])) for t in D for r in t['runs']]; vs=[]
for key,rows in OUT.items():
    if key[1] not in ('prop','sign','leaf') or key[0].startswith('far') or key not in E: continue
    e=E[key]; q=e['light']; N_=cl[q[0]:q[0]+q[1]].reshape(-1,4); P=geo_=np.frombuffer(cl[e['pos'][0]:e['pos'][0]+e['pos'][1]].tobytes(),np.float32).reshape(-1,3); O=LO[key]; skip=np.zeros(len(O)+9999,bool)
    for a,b in mine_[key]: skip[a:b]=True
    base=0
    for own,at,cnt,part,t,glow in rows:
        if t is None: continue
        a=np.arange(at,at+cnt); n_=N_[base:base+cnt].astype(int); p=P[base:base+cnt]; base+=cnt; o_=O[a].astype(int); m=(np.abs(n_-o_).max(1)>14)&~skip[a]
        if m.any():
            d,k=kd.query(p[m],distance_upper_bound=.7); g=np.isfinite(d)
            for v_,kk,nn in zip(a[m][g],k[g],n_[m][g]): vs.append((who_[kk],key,int(v_),nn))
print('corners of other things that change',len(vs))
vs.sort(key=lambda q:(q[0],q[1],q[2])); names=sorted(set('%s/%s'%q[1] for q in vs))
json.dump(dict(rows=R,surfaces=names),open(B+'_info.json','w'))
np.array([(q[0],names.index('%s/%s'%q[1]),q[2],int(q[3][0])|int(q[3][1])<<8|int(q[3][2])<<16|min(int(q[3][3]),127)<<24) for q in vs],np.int32).tofile(B+'_corners.bin')
cells=[(int(owner[y,x]),int(y)*(W//CELL)+int(x)) for y,x in zip(*np.nonzero(owner>=0))]; cells.sort(); np.array(cells,np.int32).tofile(B+'_cells.bin')
small=cv2.resize(new.astype(np.uint8),(W//2,R//2),interpolation=cv2.INTER_AREA); small.tofile(B+'_small.bin'); print('done',small.shape)
