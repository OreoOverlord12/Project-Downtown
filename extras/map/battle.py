"""Looks for places for what the battle has left on Creekside (shell holes, sandbags, steel beams, wrecks, burned trees) and writes them into
creekside.json. A helper for the layout: the map script only reads the lists.
  python3 battle.py          looks for places and writes them down
  python3 battle.py walls    prints the windows where a wall could be blown open, for HITS in creekside.py"""
import sys; ARGS=sys.argv[1:]; sys.argv=['x','plan']
import creekside as c, numpy as np, math, shapely, layout, war
from shapely.geometry import box,Point,LineString,Polygon
from shapely.ops import unary_union
from shapely import affinity
J=c.J; J['cars']+=[[x,z,yaw,{'pickup':'pickup','suv':'van'}.get(k,'car')] for x,z,yaw,k in J.get('wrecks',[])]
J['trees']+=[[x,z,round((h/.62-5)/1.1,2)] for x,z,h in J.get('dead',[])]
for k in ('craters','bags','hogs','wrecks','rubble','dead'): J[k]=[]
FENCES=[LineString(q['line']) for q in J['fences']]
c.fence_line=lambda *a: None; c.finish=lambda: None      # both make room for the battle, not the other way around
c.main('draft'); F=c.Free(); g=np.random.default_rng(12); ROADS,WALKS=c.ROADS,c.WALKS; creek=c.land.creek
START=[h for h in c.HOMES if h['team'] is not None]; start=lambda x,z: min(Point(x,z).distance(h['area']) for h in START)
R=lambda x,z,w,d,yaw: affinity.translate(affinity.rotate(box(-w/2,-d/2,w/2,d/2),-yaw,origin=(0,0)),x,z)
free=lambda q,gap: c.FINE_AREA.buffer(-1.5).contains(q) and not any(o.distance(q)<gap for o in F.near(q,gap))
if 'walls' in ARGS:
    for h in c.HOMES:
        b=h.get('house')
        if b is None or h['team'] is not None: continue
        rooms=[b.p['rooms'],b.p['up'] or []]
        for o in b.holes:
            if not o.get('nr'): continue
            p,n,e=np.array(o['p']),np.array(o['n']),np.array(o['e']); fl=o['floor']; q=p+n*1.0; r=next((r[4] for r in rooms[fl] if r[0]<q[0]<r[2] and r[1]<q[1]<r[3]),'?'); a=Polygon([tuple(p+e*u*1.05+n*v) for u,v in ((-1,.15),(1,.15),(1,1.6),(-1,1.6))])
            busy=[round(a.intersection(f).area,2) for f,hh in b.stuff[fl] if a.intersection(f).area>.03]+[9 for f in c.as_list(b.p['hole']) if box(*f).intersects(a)]
            out=c.place(h,Polygon([tuple(p+e*u*1.05-n*v) for u,v in ((-1,.15),(1,.15),(1,2.0),(-1,2.0))])); near=[round(o2.area,1) for o2 in F.near(out,0) if o2.intersection(out).area>.05]; w=c.place(h,Point(*p))
            if not busy: print(h['i'],h['kind'],o['nr'],r,'w',round(o['w'],2),'at',round(w.x,1),round(w.y,1),'' if fl or not near else 'something outside %s'%near)
    sys.exit()
# ---- shell holes. In the streets they stay between the kerbs, on the lawns away from paths, houses and the creek
got=[(-87.4,3.0,1.62)]      # one in the turnaround on the left, because one comes up on the right, too
def try_(x,z,r,gap):
    q=Point(x,z).buffer(r*1.45)
    if any(math.dist((x,z),o[:2])<gap for o in got) or start(x,z)<9+r or creek.distance(q)<(6 if ROADS.contains(Point(x,z)) else 3.0): return False
    if ROADS.contains(Point(x,z)): return ROADS.buffer(-.25).contains(q) and free(q,1.1)
    return not WALKS.buffer(.45).union(ROADS.buffer(.45)).intersects(q) and F.homes.distance(q)>1.5 and F.ways.distance(q)>.35 and free(q,.5)
street=[(p.x+n[0]*k,p.y+n[1]*k) for r in c.ROAD.values() for d in np.arange(4,r['line'].length-4,1.5) for p,q in [(r['line'].interpolate(d),r['line'].interpolate(d+.5))] for t in [np.array([q.x-p.x,q.y-p.y])/max(1e-6,math.dist((p.x,p.y),(q.x,q.y)))] for n in [np.array([-t[1],t[0]])] for k in (-1.7,-1.1,0,1.1,1.7)]
lawn=[(x,z) for x in np.arange(-112,113,1.0) for z in np.arange(-69,70,1.0)]
for want,places,gap,size in ((10,street,24,(1.35,1.75)),(17,lawn,15,(1.25,2.0))):
    o=[places[i] for i in g.permutation(len(places))]; n=0
    for x,z in o:
        r=round(float(g.uniform(*size)),2)
        if n<want and try_(x,z,r,gap): got.append((round(float(x),2),round(float(z),2),r)); n+=1
    print('shell holes',n,'of',want)
J['craters']=[list(q) for q in got]; [F.take(Point(x,z).buffer(r*1.45)) for x,z,r in got]
# ---- sandbags: across the edge of a street, so that somebody can lie behind them and look along it
bags=[]; spots=[(n,v,sd) for n,a in (('upper',(-108,108)),('lower',(-108,108)),('left',(-26,30)),('right',(-30,24)),('middle',(-56,60))) for v in np.arange(a[0],a[1],2.0) for sd in (-1,1)]
for i in g.permutation(len(spots)):
    n,v,sd=spots[i]; w=c.ROAD[n]['width']/2; x,z,yaw=c.at_road(n,v,sd*(w-1.25)); L=[2.4,2.9,3.3][i%3]; rows=[4,5,4][i%3]; L=min(L,2.4); a=yaw+(i%5-2)*7; q=R(x,z,L+.2,1.2,a)
    if len(bags)<14 and creek.distance(q)>1.2 and start(x,z)>7 and not any(math.dist((x,z),b[:2])<14 for b in bags) and free(q,.70) and ROADS.buffer(-.10).contains(q): bags.append([round(float(x),2),round(float(z),2),round(float(a),1),L,rows]); F.take(q)
print('sandbags in the streets',len(bags))
# and on the lawns next to a street, along it, in front of houses
n=0
for i in g.permutation(len(lawn)):
    x,z=lawn[i]; r=min(c.ROAD.values(),key=lambda r:r['line'].distance(Point(x,z))); d=r['line'].project(Point(x,z)); p,q_=r['line'].interpolate(d-.3),r['line'].interpolate(d+.3); yaw=math.degrees(math.atan2(-(q_.y-p.y),q_.x-p.x)); q=R(x,z,3.0,1.1,yaw)
    if n<8 and .5<WALKS.distance(q)<2.6 and not ROADS.intersects(q) and F.homes.distance(q)>1.6 and F.ways.distance(q)>.4 and creek.distance(q)>2.5 and start(x,z)>8 and not any(math.dist((x,z),b[:2])<17 for b in bags) and free(q,.9) and not any(f.distance(q)<.5 for f in FENCES): bags.append([round(float(x),2),round(float(z),2),round(float(yaw),1),2.8,4]); F.take(q); n+=1
print('and on the lawns',n); J['bags']=bags
# ---- steel beams, three in a row across a street
hogs=[]
for n,a in (('upper',(-104,104)),('lower',(-104,104)),('middle',(-52,56)),('left',(-24,28)),('right',(-28,22))):
    k=0
    for v in g.permutation(np.arange(a[0],a[1],2.0)):
        P=[c.at_road(n,v+dv,sd)[:2] for dv,sd in ((-.6,-2.5),(.7,0),(-.4,2.5))]; q=[Point(*p).buffer(.95) for p in P]
        if k<(2 if n in('upper','lower') else 1) and all(free(o,.7) and creek.distance(o)>2.5 and ROADS.buffer(-.2).contains(o) for o in q) and start(*P[1])>9 and not any(math.dist(P[1],h)<40 for h in hogs): hogs+=[[round(float(u),2) for u in p] for p in P]; [F.take(o) for o in q]; k+=1
print('steel beams',len(hogs)); J['hogs']=hogs
# ---- a third of the parked cars has burned out
cars=[q for q in J['cars'] if start(q[0],q[1])>9]; w=[]
for i in g.permutation(len(cars)):
    if len(w)<8 and not any(math.dist(cars[i][:2],o[:2])<26 for o in w): w.append(cars[i])
J['cars']=[q for q in J['cars'] if q not in w]; J['wrecks']=[[x,z,round(yaw+float(g.uniform(-9,9)),1),{'pickup':'pickup','van':'suv'}.get(k,['sedan','hatch'][i%2])] for i,(x,z,yaw,k) in enumerate(w)]; print('burned out',len(w),'of',len(cars))
# ---- trees near shell holes have burned, and a few others
T=[q for q in J['trees'] if c.NICE(*q[:2])]; near=lambda q: min(math.dist(q[:2],o[:2]) for o in got); dead=sorted(T,key=lambda q: near(q)+float(g.uniform(0,16))+max(0,abs(q[0])-84)*.6+max(0,abs(q[1])-50)*.7)[:16]
J['trees']=[q for q in J['trees'] if q not in dead]; J['dead']=[[x,z,round((5+r*1.1)*.62,2)] for x,z,r in dead]; print('burned trees',len(dead))
# ---- heaps of what was a wall once
rub=[]
for i in g.permutation(len(lawn)):
    x,z=lawn[i]; r=round(float(g.uniform(1.0,1.5)),2); q=Point(x,z).buffer(r*1.15)
    if len(rub)<8 and 1.4<F.homes.distance(q)<4 and not WALKS.buffer(.3).union(ROADS).intersects(q) and F.ways.distance(q)>.4 and creek.distance(q)>3 and start(x,z)>8 and not any(math.dist((x,z),b[:2])<24 for b in rub) and free(q,.7) and not any(f.distance(q)<.3 for f in FENCES): rub.append([round(float(x),2),round(float(z),2),r]); F.take(q)
J['rubble']=rub; print('heaps',len(rub)); layout.save(J)
