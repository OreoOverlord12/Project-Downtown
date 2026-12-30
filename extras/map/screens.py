"""Finds good places for tall hedges and walls: wherever they cut the most views that are too long. Works out one after the other and
prints them for creekside.json ("screens"). Only a helper for the layout; the map script just reads the list.
  python3 screens.py [how many]          hedges, for "screens" in creekside.json, all of them
  python3 screens.py [how many] keep     more of them, next to those that are there
  python3 screens.py [how many] roads    large vehicles on the roads, for BLOCKS in creekside.py. Keeps the hedges"""
import sys,json; N=int(sys.argv[1]) if len(sys.argv)>1 else 40; ARGS=sys.argv[1:]; ON_ROADS='roads' in ARGS; sys.argv=['x','plan']
import creekside as c, sight, numpy as np, ctypes, math, shapely
from shapely.geometry import box,Point,LineString,Polygon
from shapely.ops import unary_union
from shapely import affinity
KEEP='keep' in ARGS or ON_ROADS
if not KEEP: c.J['screens']=[]   # start over
c.main('draft'); s=c.s; S=10; W2,D2=c.W2,c.D2; m=sight.blockers(s,W2,D2,S=S); L0=70.0
SRC='#include <math.h>\nvoid rays(const unsigned char*m,int w,int h,const float*p,int n,int dirs,float*out){for(int i=0;i<n;i++){float x0=p[i*2],y0=p[i*2+1];for(int k=0;k<dirs;k++){float a=6.2831853f*k/dirs,dx=cosf(a),dy=sinf(a),x=x0,y=y0,t=0;if(!m[(int)y0*w+(int)x0])while(1){x+=dx;y+=dy;t+=1;int ix=(int)x,iy=(int)y;if(ix<0||iy<0||ix>=w||iy>=h||m[iy*w+ix])break;}out[i*dirs+k]=t;}}}'
import subprocess; open('/tmp/rays.c','w').write(SRC); subprocess.run(['gcc','-O3','-march=native','-shared','-fPIC','/tmp/rays.c','-o','/tmp/rays.so','-lm'],check=True); lib=ctypes.CDLL('/tmp/rays.so')
xs=np.arange(-W2+1.5,W2,3.0); zs=np.arange(-D2+1.5,D2,3.0); P=np.array([(x,z) for z in zs for x in xs],np.float32); dirs=180; o=np.zeros((len(P),dirs),np.float32); q=((P+np.array([W2,D2],np.float32))*S).astype(np.float32).copy()
inside=[h['area'] for h in c.HOMES]; tree=shapely.STRtree([c.place(h,c.area(h['plan'])) for h in c.HOMES]); out=np.array([len(tree.query(Point(*p),predicate='within'))==0 for p in P]); q=q[out].copy(); P=P[out]; o=o[out].copy()
lib.rays(m.ctypes.data_as(ctypes.c_void_p),m.shape[1],m.shape[0],q.ctypes.data_as(ctypes.c_void_p),len(q),dirs,o.ctypes.data_as(ctypes.c_void_p)); R=o/S; i,k=np.nonzero(R>L0); a=k*2*np.pi/dirs; O=P[i].astype(float); D=np.stack([np.cos(a),np.sin(a)],1); LEN=R[i,k].astype(float); print('long views',len(LEN),'over 100 m',int((LEN>100).sum()))
# where a hedge may stand
road=c.ROADS; hard=[c.WALKS.buffer(.5),c.land.creek.buffer(.7),unary_union([h['area'].buffer(1.9) for h in c.HOMES])]; hard+=[k['area'].buffer(.9) for k in c.land.kinds if k['way']]
for b in s.solids:
    if b[8] in(1,4) and b[1]-b[4]<1.5 and b[1]+b[4]>.3 and max(b[3],b[5])<20: hard.append(affinity.translate(affinity.rotate(box(-b[3],-b[5],b[3],b[5]),-math.degrees(b[6]),origin=(0,0)),b[0],b[2]).buffer(1.25))
for h in s.hulls:
    p=h[2]
    if p[:,1].max()>.6 and p[:,1].min()<.5: hard.append(shapely.MultiPoint(p[:,[0,2]]).convex_hull.buffer(1.3))
for x,z,r in c.J['trees']: hard.append(Point(x,z).buffer(.9))
free=box(-W2+.1,-D2+.1,W2-.1,D2-.1).difference(unary_union(hard)); homes=c.HOMES; got=[]
pf=shapely.prepared.prep(free); C=[]
for x in np.arange(-W2+1,W2,1.5):
    for z in np.arange(-D2+1,D2,1.5):
        if not pf.contains(Point(x,z)): continue
        h=min(homes,key=lambda h:(h['x']-x)**2+(h['z']-z)**2); base=0 if min(W2-abs(x),D2-abs(z))<9 else h['yaw']
        for yaw in (base,base+90):
            for L in (7.0,5.0):
                if pf.contains(affinity.translate(affinity.rotate(box(-L/2,-.48,L/2,.48),-yaw,origin=(0,0)),x,z)): C.append((x,z,yaw,L)); break
INFO=[]
if ON_ROADS:
    C=[]; old=[c.at_road(b[1],b[2],b[3])[:2] for b in c.BLOCKS]; drive=unary_union([k['area'] for k in c.land.kinds if k['way'] and k['surf']=='concrete']).buffer(1.5)
    for r,span in (('upper',(-108,108)),('lower',(-108,108)),('middle',(-54,54)),('left',(-22,28)),('right',(-26,22)),('west',(-80,-72)),('east',(72,80))):
        for v in np.arange(*span,2.5):
            for side in (-2.5,-1.2,0,1.2,2.5):
                x,z,yaw=c.at_road(r,v,side)
                if any(math.dist((x,z),q)<10 for q in old) or drive.contains(Point(x,z)): continue
                for turn in (-32,-16,0,16,32):
                    if abs(side)>2 and abs(turn)>16: continue
                    C.append((x,z,yaw+turn+90,8.5)); INFO.append((r,round(float(v),1),side,turn))
print('possible places',len(C)); C=np.array(C)
def cut(x,z,yaw,L):
    """how far along each view this hedge is, or infinity"""
    t=math.radians(yaw); u=np.array([math.cos(t),-math.sin(t)]); A=np.array([x,z])-O; det=D[:,0]*-u[1]+D[:,1]*u[0]; det=np.where(np.abs(det)<1e-9,1e-9,det); d=(A[:,0]*-u[1]+A[:,1]*u[0])/det; e=(D[:,0]*A[:,1]-D[:,1]*A[:,0])/det; return np.where((d>1.5)&(np.abs(e)<L/2)&(d<LEN),d,np.inf)
cost=lambda l: np.maximum(l-L0,0)**1.6
score=None
for n in range(N):
    base=cost(LEN); sc=np.zeros(len(C))
    if score is None: idx=range(len(C))
    else: idx=np.argsort(-score)[:260]   # the best ones from before; the others can only have become worse
    for j in idx: t=cut(*C[j]); hit=np.isfinite(t); sc[j]=(base[hit]-cost(t[hit])).sum()
    if score is None: score=sc
    else:
        for j in idx: score[j]=sc[j]
    j=int(np.argmax(score)); x,z,yaw,L=C[j]; t=cut(x,z,yaw,L); LEN=np.minimum(LEN,t); got.append(INFO[j] if ON_ROADS else [round(float(x),2),round(float(z),2),round(float((yaw+180)%360-180),1),float(L)]); me=affinity.translate(affinity.rotate(box(-L/2,-.48,L/2,.48),-yaw,origin=(0,0)),x,z).buffer(1.6)
    if ON_ROADS: me=Point(x,z).buffer(9)
    keep=np.array([not me.intersects(LineString([(a-math.cos(math.radians(w))*l/2,b+math.sin(math.radians(w))*l/2),(a+math.cos(math.radians(w))*l/2,b-math.sin(math.radians(w))*l/2)])) for a,b,w,l in C]); C=C[keep]; score=score[keep]; INFO=[q for q,w in zip(INFO,keep) if w]
    if n%5==4: print(n+1,'over 100 m:',int((LEN>100).sum()),'over 120 m:',int((LEN>120).sum()),'longest',round(LEN.max()),flush=True)
json.dump(got,open('/tmp/screens%s.json'%('_roads' if ON_ROADS else ''),'w')); print(json.dumps(got))
