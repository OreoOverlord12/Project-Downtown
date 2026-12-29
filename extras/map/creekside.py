"""Creekside: a suburb on both sides of a creek, 240 x 150 m. The layout (roads, houses, fences, trees) is in creekside.json, the
houses are built by homes.py and the ground by land.py. This puts them together and adds everything in between.

  python3 creekside.py [draft|beta|final]     then  extras/tests/import_map.sh --name=creekside
  python3 creekside.py rules             only the hit boxes, doors, spawns and the water: seconds instead of minutes, to try out a
                                         layout. Then import_map.sh with --only=rules as well. What you see stays as it was
  python3 creekside.py plan              only a picture of the hit boxes from above, /tmp/creekside.png, and how far people can see

PLAIN = the first, simple version: sharp edges and only rough shapes for whatever isn't finished yet."""
import sys, json, os, collections
from homes import *
from land import *
from creekstuff import *
import fine, war
from shapely import affinity
import build, layout
PLAIN=True
FINE=set(range(99))     # these houses are finished, inside and out: see fine.py
FINE_AREA=box(-120,-75,120,75)     # and so is everything here. Beyond the edge of the map things stay simple
NICE=lambda x,z: FINE_AREA.contains(Point(x,z))
s=Scene(); s.plain=PLAIN; s.alike=True   # people start from any of their three houses
s.lookouts=.35 # so many bots like to watch from upstairs
CREEK=[]
J=layout.load()
W2,D2=120.0,75.0                       # half the size of the map
FAR=(-185.0,-128.0,185.0,128.0)        # and how far you can see ground
ROAD={}; land=Land(s)
CHUNK=40.0
def zone(x,z):
    """things are grouped by area, so whatever is out of view doesn't have to be drawn"""
    return '%d_%d'%(math.floor((x+W2)/CHUNK),math.floor((z+D2)/(2*D2/4)))
def ground_chunk(x,z): return ('ground_' if abs(x)<W2 and abs(z)<D2 else 'far_')+zone(x,z)
def street(x,z): return s.into('street_'+zone(x,z))
def yard(x,z): return s.into('yard_'+zone(x,z))
def mid(x,z): return s.into('yard_'+zone(x,z)+'_mid')       # what stands around in the gardens: drawn a bit further, because it can hide somebody
def near(x,z): return s.into('small_'+zone(x,z)+'_near')     # nobody misses it from far away, so it isn't drawn then: see MapLook
import contextlib
@contextlib.contextmanager
def nice(x,z):
    was=s.plain; s.plain=PLAIN and not NICE(x,z)
    try: yield
    finally: s.plain=was
fine.YARD=lambda h,x,z: mid(*s.tp((x,0,z))[[0,2]])
# ================================================================= the ground
def longer(p,k=70):
    """roads and the creek go on outside of the map"""
    a,b=np.array(p[0],float),np.array(p[1],float); c,d=np.array(p[-2],float),np.array(p[-1],float); return [tuple(a+(a-b)/np.linalg.norm(a-b)*k)]+[tuple(q) for q in p]+[tuple(d+(d-c)/np.linalg.norm(d-c)*k)]
def build_ground():
    AS=M('asphalt'); SW=M('sidewalk'); DR=M('concrete','d4cec2'); GR=M('grass'); PATH=M('dirt','d8c8a8'); SAND=M('dirt','ead7ae'); LOT=M('asphalt','d6d0c6')
    for r in J['roads']: ROAD[r['name']]=dict(r,line=bend(longer(r['points']) if r['name'] in('upper','lower') else r['points']))
    def band(r,e):
        a=r['line'].buffer(r['width']/2+e,cap_style=2 if r['name'] in('upper','lower') else 1); return a.union(Point(r['points'][-1]).buffer(r['turn']+e,24)) if 'turn' in r else a
    road=unary_union([band(r,0) for r in ROAD.values()]).buffer(3.4).buffer(-3.4); walk=unary_union([band(r,r['walk']) for r in ROAD.values()]).buffer(1.8).buffer(-1.8)
    line=bend([(-56,-128)]+[tuple(p) for p in J['creek']]+[(46,128)]); mid=np.array(line.coords); FORDS[:]=[tuple(mid[np.abs(mid[:,1]-z).argmin()]) for z in J['fords']]; creek=Creek(line,FORDS); land.creek=creek.area
    def kind(area,mat,level=1,surf='grass',along=None,bridge=False,way=False): land.add(area,mat,level,surf,along); land.kinds[-1].update(bridge=bridge,way=way)   # way = keep it free: a driveway or a path
    kind(road,AS,0,'concrete',None,True)
    for r in ROAD.values():
        if 'turn' not in r: continue
        # around the end of the street. The pattern goes around too, and begins where the street comes in
        (ax,az),(x,z)=r['points'][0],r['points'][-1]; a=math.atan2(az-z,ax-x)+np.linspace(0,2*np.pi,73); q=r['turn']+r['walk']/2
        kind(Point(x,z).buffer(r['turn']+r['walk'],24).difference(r['line'].buffer(r['width']/2+r['walk'])).intersection(walk),SW,1,'concrete',LineString(np.stack([x+q*np.cos(a),z+q*np.sin(a)],1)),True)
    for r in ROAD.values(): kind(band(r,r['walk']).intersection(walk),SW,1,'concrete',r['line'],True)
    kind(walk,SW,1,'concrete',None,True)
    # from every house to the street
    for h in HOMES:
        p=h['plan']; g=outline(p).bounds; out=[]
        def far(x,w):
            for k in np.arange(0,34,.25):
                l=place(h,LineString([(x-w/2,g[3]+k),(x+w/2,g[3]+k)]))
                if road.buffer(.1).contains(l): return k
                if any(l.distance(o['area'])<.3 for o in HOMES if o is not h) or l.intersects(creek.area): return None
        for d in p['doors']:
            if d[3] in('F','F2','S') and d[2]=='h' and abs(d[1]-area(p).bounds[3])<.01: w=max(d[4]+.25,1.5); k=far(d[0],w); out.append((d[0],w,g[3]+(k or 4)))
            if d[3]=='G': k=far(d[0],d[4]); out.append((d[0],d[4]+.4,g[3]+(k or 4)))
        for x,w,z in out: q=place(h,box(x-w/2,area(p).bounds[3]-.3,x+w/2,z)); kind(q,DR,1,'concrete',way=True)
        # the mailbox stands next to the first of them, just inside of the sidewalk
        for x,w,z in out[:0 if h['kind']=='store' else 1]:
            for k in np.arange(z,area(p).bounds[3],-.1):
                q=place(h,Point(x+w/2+.45,k))
                if not walk.buffer(.35).contains(q): MAIL.append((q.x,q.y,h['yaw'])); break
    for a in LOTS: kind(a,LOT,1,'concrete',way=True)
    for l in J['drives']: kind(bend([tuple(p) for p in l]).buffer(1.5,cap_style=2),DR,1,'concrete',way=True)
    for l in J['paths']: kind(bend([tuple(p) for p in l]).buffer(.85),PATH,1,'dirt',way=True)
    kind(box(38,-23.5,50,-12.5).buffer(.8),SAND,1,'dirt',way=True); kind(box(*FAR),GR,1,'grass')
    land.gone=[place(h,area(h['plan'])).buffer(-.05,join_style=2) for h in HOMES]+[affinity.translate(affinity.rotate(box(-DUG[0]/2,-DUG[1]/2,DUG[0]/2,DUG[1]/2),-yaw,origin=(0,0)),x,z) for k,x,z,yaw in J['things'] if k=='dugpool']
    rings=[Polygon(war.crater_ring(x,z,r,i)) for i,(x,z,r) in enumerate(J.get('craters',[]))]; land.gone+=rings; land.off=unary_union([affinity.scale(q,1.46,1.46) for q in rings]) if rings else None
    dens=8.0; decks=land.cut((-W2,-D2,W2,D2),12.0,dens,ground_chunk); land.gone=[]
    x0,z0,x1,z1=FAR
    for rect in ((x0,z0,x1,-D2),(x0,D2,x1,z1),(x0,-D2,-W2,D2),(W2,-D2,x1,D2)): land.cut(rect,42.0,1.0,ground_chunk,64.0)
    creek.build(s,lambda x,z:('creek_' if abs(z)<D2 else 'far_creek_')+zone(x,z),(creek.line.project(Point(-44,-D2-4)),creek.line.project(Point(34,D2+4))),walk)
    # one bridge for every road that crosses
    for n in ('upper','middle','lower'):
        r=ROAD[n]; e=r['line'].buffer(r['width']/2+r['walk']-.12,cap_style=2); mine=[(f,K) for f,K in decks if e.buffer(.4).contains(f.representative_point())]; bridge(s,mine,creek,[e.boundary],lambda x,z:'creek_'+zone(x,z))
    # the lines on the roads
    Y=M('plain','d9a82e'); 
    for r in ROAD.values():
        if 'turn' in r: continue
        me=r['line']; other=unary_union([band(q,1.0) for q in ROAD.values() if q is not r and 'turn' not in q]) if r['name'] in('left','right','middle') else unary_union([band(q,0) for q in ROAD.values() if q['name'] in('left','right')])
        for d in np.arange(2,me.length-2,5.0):
            q=substring(me,d,d+2.4)
            if not q.intersects(other): land.paint(q.buffer(.06,cap_style=2),Y)
    CREEK[:]=[creek]
    # for bots: which side of the creek is which, and where one can get across
    s.creek=[[round(float(v),2) for v in p] for p in creek.P[::3]]; s.crossings=[[float(x),creek.WATER-.2,float(z)] for x,z in FORDS]+[[(a[0]+b[0])/2,G+DECK,(a[1]+b[1])/2] for a,b in J['footbridges']]
    for n in ('upper','middle','lower'): p=creek.line.intersection(ROAD[n]['line']); s.crossings.append([p.x,.02,p.y])
    return road,walk,creek
# ================================================================= houses
SIDING=['e6dcc4','b9c7b4','d8c3a5','c9d0d6','e0cfa6','c9b7a4','a9bac6','ddd3c4','bfc7a8','e2c9bb']; ROOFS=['6b5a50','55606a','7a4f42','5d5a55','4f5a52','64524a']; DOORS=['8a3b32','3f6480','5a7a5a','c98f2e','6a4636','2f4a5c','efe7d8']
HOMES=[]; LOTS=[]; MAIL=[]; FORDS=[]; ROCKS=[]; LYING=[]; BLOWN=[]      # BLOWN: in front of the holes in the walls
def place(h,g):
    """from a house's own plan to the map"""
    return affinity.translate(affinity.rotate(g,-h['yaw'],origin=(0,0)),h['x'],h['z'])
def home_of(h,x,z):
    a=math.radians(h['yaw']); dx,dz=x-h['x'],z-h['z']; return dx*math.cos(a)-dz*math.sin(a),dx*math.sin(a)+dz*math.cos(a)
def look(i,team):
    if team is not None: return dict(out=M('siding',['a8483a','5d7f9e'][team]),roof=['5a4a44','4a525c'][team],door='f1ece0',seed=i,w1=['efe7da','dbe4e8'][team],w2=['f1e8d8','e0e8ea'][team],w3=['c4b49a','aebfc6'][team])
    kind=(i*7)%10; return dict(out=M('brick_tan') if kind==3 else (M('brick_red','e8dcd4') if kind==7 else (M('stucco',SIDING[(i*3)%10]) if kind==5 else M('siding',SIDING[(i*3+i//10)%10]))),surf='concrete' if kind in(3,5,7) else 'wood',gable=M('siding',SIDING[(i*3+i//10)%10]),roof=ROOFS[(i*5)%6],door=DOORS[(i*4+1)%7],seed=i,
        w1=['efe7da','e6e2d2','dfe6da','eadfd0'][i%4],w2=['e6ebe4','efe6d6','e2e8ec','f0e6dc'][i%4],w3=['cfd8c6','d5c7b0','c6d0d6','d8cdb8'][(i//2)%4],w4=['e4e6de','d8e2dc','ece2cc'][i%3],c=['a8a08c','8d9a94','a3937f','8b97a3'][i%4],cab=['f0ebe0','d9e2d6','efe6da','c9b79a'][i%4])
# Roofs people can get onto: six of them, near the middle, where they can be shot at from all sides. Two houses have planks from the terrace
# over the garage (House.roofway), a shell went through the roof of two others (war.roof_hole), one was just getting a new roof and has a
# scaffold, and against the last one a tree has fallen
def _scaffold(h):
    with s.into('yard_'+zone(h['x'],h['z'])), nice(h['x'],h['z']):
        with s.at(2.55,0,-5.05,180): scaffold(s)
        with s.at(4.08,0,-5.74,6): pallet(s)
        with s.at(4.06,.14,-5.74,96): bundles(s,5,2)
        with s.at(1.15,0,-7.35,-14): old_shingles(s)
    with s.into(h['name']), nice(h['x'],h['z']): new_roof(s,RY,2.1,9.0,-.2,5.36)
def _tree(h):
    with s.into('yard_'+zone(h['x'],h['z'])), nice(h['x'],h['z']), s.at(4.45,0,-11.1): storm_tree(s)
# what the battle did to the houses, besides the windows that are shot out or boarded up: {house: {(floor, side, which window): 'breach'}}.
# Nothing to the ones people start in. "battle.py walls" lists where there is room for a hole
_B=lambda *q: {k:'breach' for k in q}
WAR=True; HITS={8:_B((0,'left',1)),14:_B((0,'left',1)),19:_B((1,'front',1)),21:_B((0,'front',0)),28:_B((1,'front',0)),33:_B((0,'front',0)),
    9:_B((0,'front',1)),11:_B((0,'front',0)),24:_B((1,'front',1)),25:_B((0,'left',1)),30:_B((0,'right',0)),34:_B((1,'front',1))}
CLIMB={14:('duplex_up2',None),30:('duplex_up',None),17:('garage2_up',None),27:('garage2_up',None),29:('cottage_up',_scaffold),10:('cottage_up',_tree)}
def read_homes():
    n=[0,0]
    for i,q in enumerate(J['houses']):
        t={'red':0,'blue':1}.get(q['team']); p=PLAN[CLIMB[i][0] if i in CLIMB else q['plan']]; p=mirror(p) if q['mirror'] else p; name='home%02d'%i
        if q.get('no_ramp'): p=dict(p,ext=[])      # the planks from next door need that end of the balcony
        if t is not None: n[t]+=1; name=['red','blue'][t]+'home%d'%n[t]
        HOMES.append(dict(q,plan=p,kind=q['plan'],team=t,name=name,i=i,nr=n[t] if t is not None else 0))
    for h in HOMES:
        h['area']=place(h,outline(h['plan']))
        for o in HOMES[:h['i']]:
            if h['area'].distance(o['area'])<1.2: print('  !! too close:',o['name'],o['kind'],h['name'],h['kind'],round(h['area'].distance(o['area']),2))
    for h in HOMES:
        if h['kind']=='store': g=area(h['plan']).bounds; LOTS.append(place(h,box(g[0]+.5,g[3]-.2,g[2]-.5,g[3]+17)))
def houses(only=None):
    for h in HOMES:
        if only and h['name'] not in only: continue
        with s.at(h['x'],G,h['z'],h['yaw']):
            b=House(s,h['plan'],h['name'],dict(look(h['i'],h['team']),fine=h['i'] in FINE,war=WAR,hits=HITS.get(h['i'],{})),h['team'],h['i']); b.gaps=h.get('gaps',[]); b.build(); h['house']=b; BLOWN.extend((q.x,q.y) for o in b.holes if o['what']=='breach' and o['floor']==0 for q in [place(h,Point(o['p'][0]-o['n'][0]*1.2,o['p'][1]-o['n'][1]*1.2))])
            if h['i'] in CLIMB and CLIMB[h['i']][1]: CLIMB[h['i']][1](h)
            if h['team'] is not None:
                spots=h['plan']['spots']; outs=[(d[0],d[1]) for d in h['plan']['doors'] if d[3] in('F','F2','S','M','B','G')]; grp=['RedSpawns','BlueSpawns'][h['team']]+('' if h['nr']==1 else str(h['nr']))
                for x,z in spots: ex=min(outs,key=lambda o:math.dist(o,(x,z))); s.spot(grp,x,F+.02,z,math.degrees(math.atan2(x-ex[0],z-ex[1])))
PW=1.07      # how wide the planks between two balconies are
def planks():
    """from one balcony to the next. The railings are open exactly as wide as the planks need it there"""
    for n_,(a,b) in enumerate(J['planks']):
        l=LineString([a,b]); way=l.buffer(PW/2+.07,cap_style=2); ends=0
        for h in HOMES:
            if h['plan']['up'] and place(h,area(h['plan'],True).buffer(TW/2,join_style=2)).intersects(l.buffer(PW/2,cap_style=2)): print('  !! planks',n_,'go through the wall of',h['name'])
            for d in h['plan']['decks']:
                q=place(h,box(*d['r']))
                if q.distance(Point(*a))<.01 or q.distance(Point(*b))<.01: h.setdefault('gaps',[]).append(Polygon([home_of(h,*c) for c in way.exterior.coords])); ends+=1
        if ends!=2: print('  !! a plank that leads nowhere',a,b,ends); continue
        L=l.length; yaw=math.degrees(math.atan2(-(b[1]-a[1]),b[0]-a[0])); mx,mz=(a[0]+b[0])/2,(a[1]+b[1])/2
        g=np.random.default_rng(60+n_)
        with yard(mx,mz), s.at(mx,G+DK+.03,mz,yaw):
            for i in range(4): s.box((L+g.uniform(-.05,.30),.05,.262),(g.uniform(-.08,.08),.004*(i%2),-.405+.27*i),war.old(g),0,yaw=g.uniform(-.5,.5),cell=1.4)
            for x_ in np.arange(-L/2+1.7,L/2-1.4,1.5): s.box((.11,.04,1.03),(x_,-.045,0),war.old(g),0,yaw=g.uniform(-3,3))
            s.solid((0,0,0),(L,.07,PW),surf='wood')
# ================================================================= yards and streets
def climbs(gap=.35,before=1.5):
    """the way up to the balconies, with room in front of it"""
    out=[]
    for h in HOMES:
        for x,z,w,run,yaw in h['plan']['ext']: a=math.radians(yaw); out.append(place(h,LineString([(x+math.sin(a)*before,z+math.cos(a)*before),(x-math.sin(a)*run,z-math.cos(a)*run)]).buffer(w/2+gap,cap_style=2)))
        if 'spiral' in h['plan']: out.append(place(h,Point(*h['plan']['spiral']).buffer(1.40+gap+before/2)))
    return out
def doorways():
    """in front of every door to the outside, and where planks or stairs lead up to a balcony"""
    return unary_union(climbs()+[place(h,box(x-w/2-.35,z-1.6,x+w/2+.35,z+1.6) if a=='h' else box(x-1.6,z-w/2-.35,x+1.6,z+w/2+.35)) for h in HOMES for x,z,a,k,w,*_ in h['plan']['doors'] if k in('F','F2','B','M','S','G')])
def broken_here(x,z,g,wood):
    """is this piece of a fence gone? Next to shell holes and in front of holes in houses always. Elsewhere only some of the low ones: the high ones keep people from seeing across
    the whole map. And none around the houses people start in"""
    if any(math.dist((x,z),c[:2])<c[2]*1.45+1.0 for c in J.get('craters',[])) or any(math.dist((x,z),q)<2.5 for q in BLOWN): return True
    return not wood and g.random()<.13 and all(h['team'] is None or math.dist((x,z),(h['x'],h['z']))>26 for h in HOMES)
def fence_line(line,wood):
    m=M('wood','a0968a') if wood else M('paint','f0ece2'); h=1.8 if wood else .95
    for (ax,az),(bx,bz) in [(a,b) for q in lines(LineString(line).difference(DOORWAYS)) if q.length>.6 for a,b in zip(q.coords[:-1],q.coords[1:])]:
        L=math.dist((ax,az),(bx,bz)); n=max(1,round(L/2.6)); yaw=math.degrees(math.atan2(-(bz-az),bx-ax))
        if L<.3: continue
        l=L/n; g=np.random.default_rng(int(abs(ax*31+az*17))%9999)
        for i in range(n):      # every piece can break on its own
            x,z=ax+(bx-ax)*(i+.5)/n,az+(bz-az)*(i+.5)/n
            if WAR and broken_here(x,z,g,wood):      # only a few boards on the ground are left of this piece
                with near(x,z), s.at(x,G,z,yaw):
                    for _ in range(int(g.integers(3,7))): s.box((.17 if wood else .085,.022,h*g.uniform(.4,1.0)),(g.uniform(-l/2,l/2),.016+.02*g.random(),g.uniform(-1.0,1.0)),m.but(tint=m.tint*g.uniform(.6,1.0)),0,yaw=g.uniform(0,180),pitch=g.uniform(-3,3))
                    s.box((.11,h*.35,.11),(-l/2+.055,h*.17,-.03),m.but(tint=m.tint*.75),0,roll=g.uniform(-9,9))
                continue
            with yard(x,z), s.at(x,G,z,yaw), s.thing('fence' if wood else 'picket'):
                if wood: k=max(1,round(l/.18)); [s.box((l/k-.004,h+g.uniform(-.02,.02),.022),(-l/2+l*(j+.5)/k,h/2+.03,.012),m.but(tint=m.tint*g.uniform(.80,1.08)),0,cell=1.9,faces='YzZ') for j in range(k)]; [s.box((l,.09,.035),(0,y,-.018),m.but(tint=m.tint*.85),0) for y in (.35,h-.30)]
                else: k=max(2,round(l/.16)); [s.box((.085,h-.06,.02),(-l/2+l*(j+.5)/k,h/2+.02,.022),m,0,cell=1.9,faces='xXYzZ') for j in range(k)]; [s.box((l,.07,.03),(0,y,-.004),m,0) for y in (.28,h-.24)]
                for x_ in ([-l/2+.055] if i==0 else [])+[l/2-(.055 if i==n-1 else 0)]: s.box((.11,h+.08,.11),(x_,(h+.08)/2,-.03),m.but(tint=m.tint*(.8 if wood else 1)),0); s.box((.13,.03,.13),(x_,h+.095,-.03),m,0)
                s.solid((0,h/2,0),(l,h,.10),surf='wood')
def shed(): s.box((2.5,2.05,2.1),(0,1.025,0),M('siding','9a7a5c'),.02,solid='wood'); gable(s,-1.25,-1.05,1.25,1.05,'x',2.02,2.0,.62,M('shingles','5d5a55'),M('siding','9a7a5c'),.22); s.box((1.0,1.8,.05),(0,.92,1.07),M('wood','e8dcc6'),.01)
def pool_water(half,y,depth,round_=False):
    """the water in a pool: what you see (still, and blue: the green of its color is 0), and for the game how high it stands there"""
    s.pools.append([*map(float,s.tp((0,y,0))),float(half[0]),float(half[1]),s.yaw(),int(round_),float(max(depth(-half[1]),depth(half[1])) if callable(depth) else depth)]); T=[]
    if round_:
        k=24; P=[(0,y,0)]+[(half[0]*f*math.cos(a),y,half[0]*f*math.sin(a)) for f in (.5,1) for a in np.arange(k)*2*np.pi/k]
        for i in range(k): j=(i+1)%k; T+=[(0,1+j,1+i),(1+i,1+j,1+k+j),(1+i,1+k+j,1+k+i)]
        D=[depth]*len(P)
    else:
        n,m=4,9; P=[(-half[0]+2*half[0]*i/n,y,-half[1]+2*half[1]*j/m) for j in range(m+1) for i in range(n+1)]; D=[depth(q[2]) for q in P]
        for j in range(m):
            for i in range(n): a=j*(n+1)+i; T+=[(a,a+n+1,a+n+2),(a,a+n+2,a+1)]
    P=np.array(P); q=s.tp(P); de=np.clip(np.array(D)/2,0,1); t=np.array(T); g=np.cross(q[t[:,1]]-q[t[:,0]],q[t[:,2]]-q[t[:,0]])[:,1]; t[g<0]=t[g<0][:,::-1]
    s.bucket('water').add(q,np.tile([0,1.,0],(len(q),1)),q[:,[0,2]],np.stack([de,np.zeros(len(q)),np.ones(len(q))],1),0,1,0,t)
def ring_pool():
    """a pool that stands on the lawn, with water in it up to the chest. People climb in over the steps, or jump"""
    r,h,k,th=2.35,1.04,12,.13; w=M('metal','4d86a8'); lin_=M('plain','8fd3e2'); WH=M('plain','ece7da',gloss=.3); L=2*r*math.tan(math.pi/k)
    for q in (np.arange(k)+.5)*2*np.pi/k: s.solid(((r-th/2)*math.cos(q),h/2,(r-th/2)*math.sin(q)),(th,h,L),yaw=-math.degrees(q),surf='metal')
    s.hull([(r*math.cos(q),y,r*math.sin(q)) for q in np.arange(k)*2*np.pi/k for y in (-.05,.05)],surf='soft'); n=30
    s.lathe([(r-.03,.02),(r-.03,h-.05)],(0,0,0),w,n,False); s.lathe([(r-th,h-.02),(r-th,.5),(r-th,.05)],(0,0,0),lin_,n,False); s.lathe([(r-th,.05),(r*.6,.05),(0,.05)],(0,0,0),M('subway_tile','9fdcea'),n,False); s.lathe([(r-th-.002,h-.20),(r-th-.002,h-.30)],(0,0,0),M('plain','2f7fa0'),n,False)
    s.lathe([(r+.05,h-.07),(r+.06,h),(r-th-.04,h),(r-th-.04,h-.06)],(0,0,0),WH,n,False); pool_water((r-th,r-th),h-.17,h-.22,True)
    for q in np.arange(10)*np.pi/5+.31: s.box((.09,h-.04,.06),((r-.01)*math.cos(q),(h-.04)/2,(r-.01)*math.sin(q)),WH,.008,yaw=90-math.degrees(q)); s.box((.20,.06,.12),((r+.02)*math.cos(q),.03,(r+.02)*math.sin(q)),IRON,.01,yaw=90-math.degrees(q))
    # steps on both sides of the wall, with a rail
    for y,z,d in ((.36,r+.46,.32),(.70,r+.14,.34),(.70,r-th-.15,.30),(.37,r-th-.44,.30)): s.box((.66,.05,d),(0,y-.025,z),WH,.01); [s.box((.05,y-.05,d-.04),(x*.30,(y-.05)/2,z),WH,.008) for x in (-1,1)]; s.solid((0,y/2,z),(.66,y,d),surf='wood')
    for x in (-1,1): s.tube([(x*.36,.0,r+.58),(x*.36,h+.35,r+.30),(x*.36,h+.62,r+.02),(x*.36,h+.62,r-th-.12),(x*.36,h+.25,r-th-.42),(x*.36,.05,r-th-.56)],.018,CHROME,7)
    s.tube([(.7+.38*math.cos(q),h-.13,-.5+.38*math.sin(q)) for q in np.linspace(0,2*np.pi,15)],.10,M('plain','e8564a',gloss=.5),8,False); s.box((.62,.05,1.7),(-.9,h-.13,.3),M('plain','e3a52c',gloss=.4),.02,yaw=35)
DUG=(3.5,6.6)      # how big the water of a pool in the ground is
def dug_pool(i=0):
    """a pool in the ground: people can stand at the end with the steps, and swim at the other one. The hole is cut in build_ground()"""
    W,L=DUG; w,l=W/2,L/2; lv=-.12; tile=M('subway_tile','a9e0ec'); band=M('subway_tile','3f8fb0'); cop=M('sidewalk',['e2d6c0','d9d3c6','e6d2b8'][i%3]); A,B=-1.05,-1.85; z1,z2=-1.0,1.0
    fl=lambda z: A if z<z1 else (B if z>z2 else A+(B-A)*(z-z1)/(z2-z1))
    # the floor and the walls, in pieces small enough for the light
    Z=np.array([-l,-2.4,-1.7,z1,-.33,.33,z2,1.8,2.6,l]); X=np.linspace(-w,w,6)
    P=[(x,fl(z),z) for z in Z for x in X]; n_=len(X); T=[]
    for j in range(len(Z)-1):
        for a_ in range(n_-1): q=j*n_+a_; T+=[(q,q+n_,q+n_+1),(q,q+n_+1,q+1)]
    s.tris(P,[(0,1,0)]*len(P),[(p[0]/tile.m,p[2]/tile.m) for p in P],T,tile)
    def wall(p,n,m):      # p: two corners at the bottom, two at the top
        v=np.array(p,float); v=v if np.cross(v[1]-v[0],v[3]-v[0])@np.array(n,float)>0 else v[::-1]; s.quad(v,m,uv=[((z if n[0] else x)/m.m,-y/m.m) for x,y,z in v],n=n)
    for sg in (-1,1):
        for (y0,y1),m in ((None,-.30),tile),((-.30,.02),band):
            for a_,b_ in zip(Z[:-1],Z[1:]): wall([(sg*w,fl(a_) if y0 is None else y0,a_),(sg*w,fl(b_) if y0 is None else y0,b_),(sg*w,y1,b_),(sg*w,y1,a_)],(-sg,0,0),m)
            for a_,b_ in zip(X[:-1],X[1:]): e=fl(sg*l) if y0 is None else y0; wall([(a_,e,sg*l),(b_,e,sg*l),(b_,y1,sg*l),(a_,y1,sg*l)],(0,0,-sg),m)
    for a_,b_ in ((-l,z1),(z1,z2),(z2,l)): s.hull([(x,fl(z)+(-1e-4 if z==a_ and a_==z1 else 0)-o,z) for x in (-w,w) for z in (a_,b_) for o in (0,.5)],surf='tile')
    for sg in (-1,1): s.solid((sg*(w+.15),-1.12,0),(.30,2.28,L+.6),surf='tile'); s.solid((0,-1.12,sg*(l+.15)),(W,2.28,.30),surf='tile')
    # steps at the shallow end
    for k_,y in enumerate((-.30,-.55,-.80)): z=-l+.16+k_*.32; s.box((W-.02,.25 if k_<2 else y-A,.32),(0,y-(.125 if k_<2 else (y-A)/2),z),tile.but(tint=tile.tint*(1-.05*k_)),.01,faces='yYZ'); s.solid((0,(y+A)/2,z),(W,y-A,.32),surf='tile')
    # stone slabs all around
    g=np.random.default_rng(40+i); c_=.42; H=.06
    for sg in (-1,1):
        n=round((L+2*c_)/.62); [s.box((c_+.03,H,(L+2*c_)/n-.012),(sg*(w+c_/2-.015),H/2,-l-c_+(L+2*c_)*(j+.5)/n),cop.but(tint=cop.tint*g.uniform(.90,1.06)),.012,faces='xXYzZ') for j in range(n)]
        n=round(W/.58); [s.box((W/n-.012,H,c_+.03),(-w+W*(j+.5)/n,H/2,sg*(l+c_/2-.015)),cop.but(tint=cop.tint*g.uniform(.90,1.06)),.012,faces='xXYzZ') for j in range(n)]
        s.solid((sg*(w+c_/2),H/2-.02,0),(c_,H+.04,L+2*c_)); s.solid((0,H/2-.02,sg*(l+c_/2)),(W,H+.04,c_))
    pool_water((w,l),lv,lambda z: lv-fl(z))
    # a rail at the steps, a ladder and a board to jump from at the deep end
    s.tube([(w-.55,-.52,-l+.62),(w-.55,.42,-l+.62),(w-.55,.86,-l+.30),(w-.55,.86,-l-.12),(w-.55,.05,-l-.30)],.021,CHROME,8)
    for z in (1.7,2.15): s.tube([(-w-.30,.05,z),(-w-.30,.62,z),(-w-.10,.80,z),(-w+.06,.62,z),(-w+.07,-1.05,z)],.019,CHROME,8)
    [s.box((.10,.03,.44),(-w+.08,y,1.925),STEEL,.004) for y in (-.35,-.65,-.95)]
    s.box((.46,.05,2.35),(.55,.62,l+.10),M('plain','dfe9ea',gloss=.3),.012); [s.box((.40,.58,.12),(.55,.33,l+z),M('plain','8f9a9c',gloss=.3),.01) for z in (.42,1.08)]; s.solid((.55,.61,l+.10),(.46,.07,2.35),surf='wood'); s.solid((.55,.30,l+.75),(.40,.56,.80),layer=CLIP)
def trampoline():
    """whoever lands on it goes up again, see Breakable.Kind.bouncy"""
    r=1.85; k=12 if s.plain else 24; pad=M('fabric','2f6fb0'); mat_=M('fabric','23262a')
    s.lathe([(r+.02,.80),(r+.02,.88),(r-.05,.915),(r-.27,.905),(r-.29,.875)],(0,0,0),pad,k,not s.plain); s.lathe([(r-.27,.872),(r*.5,.868),(0,.865)],(0,0,0),mat_,k,False); s.lathe([(0,.855),(r-.25,.855)],(0,0,0),mat_,k,False); s.lathe([(r-.06,.80),(r+.02,.80)],(0,0,0),pad,k,False)
    for i in range(6):
        a=i*np.pi/3; c,z=math.cos(a),math.sin(a); s.tube([((r-.10)*c,.82,(r-.10)*z),((r-.08)*c,.05,(r-.08)*z)],.024,CHROME,7)
        a2=a+.42; s.tube([((r-.08)*c,.05,(r-.08)*z),((r+.02)*math.cos(a+.21),.03,(r+.02)*math.sin(a+.21)),((r-.08)*math.cos(a2),.05,(r-.08)*math.sin(a2)),((r-.10)*math.cos(a2),.82,(r-.10)*math.sin(a2))],.024,CHROME,7)
        s.solid((0,.85,0),(2*r-.10,.10,1.02),yaw=i*30,surf='soft')
    if not s.plain: [s.box((.05,.004,.62),((r-.62)*math.cos(q),.874,(r-.62)*math.sin(q)),M('plain','d8dcdf'),0,yaw=90-math.degrees(q)) for q in np.arange(4)*np.pi/2+.4]
def picnic():
    s.box((1.9,.06,.80),(0,.75,0),WDD,0,solid='wood'); [(s.box((1.9,.05,.28),(0,.45,z*.68),WDD,0,solid='wood'),) for z in (-1,1)]; [s.box((.08,.74,1.4),(x*.70,.37,0),WDD,0) for x in (-1,1)]; s.solid((0,.36,0),(1.7,.7,.7),layer=CLIP)
def beds():
    for z in (-.85,.85): s.box((2.4,.38,1.1),(0,.19,z),M('wood','8f7355'),0,solid='wood'); s.box((2.2,.03,.9),(0,.385,z),M('dirt'),0); [put_(s,bush,x,z,x*70,.38,.5,.42,.5,7,int(abs(x)*50+z*9+30),'cfe0a8',False) for x in (-.8,-.27,.27,.8)]
def treehouse(seed):
    """a lookout around a big trunk, with stairs"""
    m=M('wood','b08a62'); d=M('wood','8a6a4a'); y=3.05; q=1.9; s.cyl(.42,y+2.5,(0,0,0),M('bark'),12,r2=.34); s.solid((0,2.6,0),(.70,5.2,.70),surf='wood')
    s.box((2*q,.14,2*q),(0,y-.07,0),m,0,solid='wood'); [(s.box((.16,y,.16),(x*(q-.12),y/2,z*(q-.12)),d,0,solid='wood')) for x in (-1,1) for z in (-1,1)]
    for z,L,x in ((-q+.04,2*q,0),(q-.04,2*q,0)): s.box((L,.95,.07),(x,y+.475,z),m,0,solid='wood')
    s.box((.07,.95,2*q),(-q+.04,y+.475,0),m,0,solid='wood'); s.box((.07,.95,2*q-1.45),(q-.04,y+.475,-.725),m,0,solid='wood'); stairs(s,q+3.8,0,q-.72,1.3,y,3.8,90,m,d,rail=(d,(-1,1)))
    [s.box((.12,2.2,.12),(x*(q-.1),y+1.1,z*(q-.1)),d,0,solid='wood') for x in (-1,1) for z in (-1,1)]; gable(s,-q,-q,q,q,'x',y+2.15,y+2.1,.95,M('shingles','6b5a50'),m,.3)
def playground():
    r,b,y=M('plain','c9402f'),M('plain','2f6f9f'),M('plain','e3a52c'); w=M('wood','c49a68')
    with s.at(-2.6,0,-.6): s.box((2.2,.12,2.2),(0,1.5,0),w,0,solid='wood'); [s.box((.14,2.9,.14),(x,1.45,z),b,0,solid='wood') for x in (-1.03,1.03) for z in (-1.03,1.03)]; gable(s,-1.1,-1.1,1.1,1.1,'x',2.85,2.8,.7,M('plain','c9402f'),y,.15); s.box((.06,.8,2.2),(-1.07,1.96,0),y,0,solid='wood'); s.box((2.2,.8,.06),(0,1.96,-1.07),y,0,solid='wood'); stairs(s,0,0,3.05,.95,1.5,1.95,0,w,w); s.box((.80,.06,3.1),(2.50,.80,.2),r,0,90,26); s.solid((2.50,.78,.2),(.80,.10,3.1),90,26,surf='metal')
    with s.at(3.6,0,-2.2):     # the swings: two pairs of legs that meet at the bar, chains on hooks, seats of rubber
        s.tube([(q,2.46,0) for q in (-1.92,-1.3,-.4,.4,1.3,1.92)],.055,b,10); s.solid((0,2.46,0),(3.84,.11,.11),surf='metal'); a=math.degrees(math.atan(.92/2.44))
        for x in (-1.7,1.7):
            for z in (-1,1): s.tube([(x,2.44-2.44*t,z*(.03+.89*t)) for t in (0,.05,.12,.3,.5,.7,.9,.97,1)],.045,b,9); s.cyl(.09,.03,(x,.015,z*.92),M('concrete','b9b3a6'),10); s.solid((x,1.22,z*.475),(.09,2.60,.09),pitch=-z*a,surf='metal')
            s.tube([(x,.95,q) for q in (-.575,-.5,-.25,.25,.5,.575)],.026,b,7); s.cyl(.10,.13,(x,2.46,0),y,10)
        for x in (-.8,.8):
            for k in (-1,1): s.tube([(x+k*.25,2.42,0),(x+k*.25,.60,0)],.014,STEEL,5); s.box((.05,.07,.05),(x+k*.25,2.41,0),IRON,0); s.box((.03,.10,.05),(x+k*.25,.60,0),IRON,0)
            s.box((.34,.035,.22),(x,.535,0),BLACK,.01); [s.box((.12,.035,.22),(x+k*.215,.556,0),BLACK,.01,roll=k*20) for k in (-1,1)]; s.solid((x,.54,0),(.52,.05,.22),surf='soft')
    with s.at(3.9,0,3.2): s.box((2.4,.35,2.4),(0,.175,0),w,0,solid='wood'); s.box((2.1,.02,2.1),(0,.352,0),M('dirt','ead7ae'),0)
def barrier():
    for z_ in (-2.6,2.6):
        with s.at(0,0,z_), s.thing('barrier'):
            for y in (.45,.85):
                for i in range(6): s.box((.04,.22,.40),(0,y,-1.0+i*.4),M('plain',['d9622b','f1eee6'][i%2]),0)
            [s.box((.5,.06,.10),(0,.03,k*.95),IRON,0) for k in (-1,1)]; [s.box((.06,1.0,.06),(0,.5,k*.95),IRON,0) for k in (-1,1)]; s.solid((0,.5,0),(.12,1.0,2.4),surf='wood')
# these burn
def school_bus(): parked(s,'school')
def moving_truck(c='e9e6de',c2='c9502f'): parked(s,'mover',c,c2)
def camper(c='efeadd',c2='4d7a86'): parked(s,'camper',c,c2)
def truck_wreck(seed=0): war.burnt_truck(s,seed)
def tank_wreck(seed=0): war.tank(s,seed)
def container(c='3f6f8f'):
    """6 m of steel, with doors at one end"""
    m=M('metal',c,gloss=.2); d=m.but(tint=m.tint*.72); s.solid((0,1.3,0),(2.45,2.6,6.1),surf='metal')
    for sg in (-1,1):      # the sides are folded: a wall further in, and the folds on it
        s.box((.04,2.30,5.8),(sg*1.17,1.33,0),d,0,faces='X' if sg>0 else 'x'); [s.box((.05,2.30,.16),(sg*1.195,1.33,-2.72+i*.32),m,0,faces=('X' if sg>0 else 'x')+'zZ') for i in range(18)]
        [s.box((.12,.14,6.1),(sg*1.165,y,0),m,.01) for y in (.09,2.53)]; [s.box((.16,2.6,.16),(sg*1.145,1.3,z*2.97),m,.01) for z in (-1,1)]; [s.box((.18,.13,.20),(sg*1.147,y,z*2.965),d,0) for y in (.065,2.535) for z in (-1,1)]
    [s.box((2.16,.16,.12),(0,y,z*2.985),m,.01) for y in (.08,2.52) for z in (-1,1)]; s.box((2.3,.03,5.9),(0,2.565,0),m.but(tint=m.tint*.9),0,faces='Y'); s.box((2.2,2.36,.05),(0,1.3,-3.0),m,0,faces='z'); [s.box((.10,2.3,.04),(-.98+i*.28,1.3,-3.03),d,0,faces='xXz') for i in range(8)]
    for x in (-1,1): s.box((1.08,2.34,.05),(x*.55,1.3,3.0),m,.01,faces='xXyYZ'); [s.box((.86,.05,.02),(x*.55,y,3.032),d,0,faces='yYZ') for y in (.55,1.3,2.05)]; [(s.tube([(x*q,.10,3.07),(x*q,2.50,3.07)],.019,STEEL,6,False),s.box((.05,.05,.26),(x*q,1.05,3.09),STEEL,0,yaw=x*68)) for q in (.27,.82)]
    s.box((.62,.30,.006),(.55,2.14,3.045),M('plain','e9e4d8'),0,faces='Z')
def skip(c='4f6d5a'):
    """an open box for rubble"""
    m=M('metal',c); d=m.but(tint=m.tint*.75); s.box((2.2,.9,5.3),(0,.55,0),M('dirt','8a8075'),0,solid='wood',faces='Y')
    for x in (-1,1): s.box((.10,1.75,5.4),(x*1.12,.98,0),m,0,solid='metal'); s.box((.17,.12,5.52),(x*1.12,1.87,0),d,.01); [s.box((.07,1.62,.13),(x*1.20,.96,-2.45+i*.70),d,0,faces=('X' if x>0 else 'x')+'zZ') for i in range(8)]
    for z in (-1,1): s.box((2.3,1.75,.10),(0,.98,z*2.68),m,0,solid='metal'); s.box((2.36,.12,.17),(0,1.87,z*2.68),d,.01); [s.box((.13,1.62,.07),(x,.96,z*2.76),d,0,faces='xX'+('Z' if z>0 else 'z')) for x in (-.8,0,.8)]
    [s.cyl(.14,.10,(x*.92,.14,z*2.3-.05),BLACK,10,pitch=90) for x in (-1,1) for z in (-1,1)]; g=np.random.default_rng(int(m.tint[0]*999)); [s.box((.8,.10,2.2),(x,1.35,z),WDD,0,yaw=a,pitch=18) for x,z,a in ((-.3,.8,20),(.4,-.9,-35))]
    for i in range(22): r=g.uniform(.10,.26); s.box((r,r*g.uniform(.35,.8),r*g.uniform(.7,1.4)),(g.uniform(-.95,.95),1.02+g.uniform(0,.16),g.uniform(-2.4,2.4)),[M('brick_red','c9b3a4'),M('concrete','b5ada0'),M('wood','b5935c')][i%3],0,g.uniform(0,180),g.uniform(-30,30))
def mound(seed=0,r=2.9,h=1.62):
    """a pile of dirt, nowhere too steep to walk up"""
    g=np.random.default_rng(seed); k=14; a=np.arange(k)*2*np.pi/k; q=r*np.clip(1+.05*np.sin(a*2+seed)+.03*np.sin(a*3+seed*2)+g.uniform(-.015,.015,k),.9,1.08); R=[(1,0),(.63,.60),(.36,.92)]
    P=np.array([(q[i]*f*math.cos(a[i]),h*y*g.uniform(.985,1.0) if y else 0,q[i]*f*math.sin(a[i])) for f,y in R for i in range(k)]+[(0,h,0)]); s.hull(P,surf='dirt'); m=M('dirt','a58c6c'); T=[]
    for i in range(k):
        j=(i+1)%k
        for b in (0,k): T+=[(b+i,b+k+j,b+j),(b+i,b+k+i,b+k+j)]
        T.append((2*k+i,3*k,2*k+j))
    N=P*np.array([1,0,1])/r; n_=np.linalg.norm(N,axis=1,keepdims=True); N/=np.maximum(n_,1e-6); N[:,1]=np.repeat([1.0,1.15,2.2,1],[k,k,k,1]); N[-1]=(0,1,0); N/=np.linalg.norm(N,axis=1,keepdims=True); s.tris(P,N,P[:,[0,2]]/m.m,T,m)
    if s.plain: return
    for i in range(16):     # clods that rolled down
        w=g.uniform(0,6.28); d=r*g.uniform(.92,1.22); z=g.uniform(.05,.13); s.box((z*2,z*1.3,z*1.7),(d*math.cos(w),z*.4,d*math.sin(w)),m.but(tint=m.tint*g.uniform(.72,.95)),z*.35,yaw=g.uniform(0,90))
def digger():
    """an excavator that somebody has left in the middle of the job"""
    Y=M('plain','e2a22b',gloss=.35); D=M('plain','2a2d31',gloss=.2); G_=M('metal','6b7074'); K=M('plain','c98a1e',gloss=.3)
    def side(P,w,x,m):      # a shape seen from the side, as (z, y) all around
        q=[(-z,y) for z,y in P]; ar=sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(q,q[1:]+q[:1])); s.poly(q if ar>0 else q[::-1],w,m,(x,0,0),yaw=90)
    for x in (-1,1):      # tracks
        s.solid((x*1.0,.38,0),(.55,.75,3.3),surf='metal'); r=.36; O=[(z*1.29+z*r*math.sin(a),.385+r*math.cos(a)) for z,A in ((1,np.linspace(0,math.pi,7)),(-1,np.linspace(math.pi,0,7))) for a in A]; side(O,.52,x*1.0,D)
        for i in range(11): s.box((.56,.05,.13),(x*1.0,.755,-1.25+i*.25),D.but(tint=D.tint*1.7),0,faces='xXYzZ')
        for z,q in ((-1.29,.25),(1.29,.25),(-.72,.15),(-.24,.15),(.24,.15),(.72,.15)): s.lathe([(q,0),(q,.05),(q*.45,.05),(q*.35,.02),(0,.02)],(x*1.26,.385 if q>.2 else .20,z),G_,12,roll=-90*x)
    s.box((1.5,.34,1.5),(0,.62,0),D,0,faces='xXzZ'); s.cyl(.78,.20,(0,.76,0),G_,18)
    s.solid((0,1.3,-.35),(2.3,1.0,2.7),surf='metal'); s.box((2.34,.18,2.75),(0,1.03,-.33),D,.02); s.box((2.24,.80,1.30),(0,1.50,-.88),Y,.05); s.box((1.10,.55,1.20),(.55,1.38,.35),Y,.04); s.box((2.30,.88,.34),(0,1.46,-1.60),K,.10)      # its body, with the weight at the back
    [s.box((.02,.045,.62),(x*1.125,1.42+i*.09,-.85),D,0,faces=('X' if x>0 else 'x')+'yY') for x in (-1,1) for i in range(5)]; s.tube([(.72,1.88,-1.05),(.72,2.24,-1.05),(.72,2.31,-1.13)],.045,D,8); [s.tube([(sx*1.05,1.90,-1.4),(sx*1.05,2.22,-1.4),(sx*1.05,2.22,-.45),(sx*1.05,1.90,-.45)],.018,Y,6) for sx in (1,)]
    # the cab, with windows all around
    s.solid((-.55,2.4,.1),(1.05,1.35,1.5),surf='metal'); s.box((1.08,.62,1.52),(-.55,1.42,.12),Y,.03); s.box((.98,1.16,1.42),(-.55,2.30,.12),GLASSD,0,faces='xXzZ'); s.box((1.16,.10,1.66),(-.55,2.99,.12),Y,.03); s.box((.98,.03,1.42),(-.55,2.93,.12),D,0,faces='y')
    [s.box((.075,1.26,.075),(-.55+x*.50,2.33,.12+z*.72),D,.01) for x in (-1,1) for z in (-1,1)]; s.box((.05,1.2,.05),(-1.05,2.33,-.10),D,0); s.box((.03,.05,.20),(-1.10,1.95,.12),G_,0); s.box((1.0,.05,.05),(-.55,1.90,.85),D,0); s.lathe([(0,0),(.075,0),(.075,.10),(.045,.14),(0,.145)],(-.35,3.04,-.35),M('plain','e8761f',glow=.35),10); s.tube([(-1.08,2.55,.88),(-1.24,2.62,1.02)],.012,D,5); s.box((.03,.26,.16),(-1.26,2.56,1.03),D,.01,yaw=20)
    # boom, stick and bucket, each moved by its own piston
    s.solid((.55,2.75,1.8),(.35,.40,3.0),pitch=-32,surf='metal'); s.solid((.55,2.55,3.75),(.28,.32,2.4),pitch=62,surf='metal'); s.solid((.55,1.15,4.1),(.95,.7,.7),surf='metal')
    side([(.42,1.70),(.62,1.62),(1.55,2.32),(2.35,3.12),(3.02,3.30),(3.12,3.42),(3.08,3.58),(2.92,3.66),(2.10,3.52),(1.20,2.72),(.42,1.95)],.32,.55,Y); side([(2.92,3.30),(3.08,3.20),(3.22,3.24),(4.28,1.62),(4.18,1.50),(4.04,1.54),(2.82,3.78),(2.72,3.96),(2.82,4.04),(2.98,3.96),(3.18,3.60)],.25,.55,Y)
    pin=lambda z,y,r=.09,w=.42: s.cyl(r,w,(.55-w/2,y,z),G_,10,roll=-90); [pin(*q) for q in ((.55,1.80),(3.02,3.46),(4.16,1.58),(1.62,2.78,.07,.60),(2.86,3.94,.06,.36),(2.20,3.50,.07,.40))]
    for x in (.27,.83): s.tube([(x,1.36,1.02),(x,2.16,1.36)],.075,D,8); s.tube([(x,2.16,1.36),(x,2.78,1.62)],.042,CHROME,7)
    s.tube([(.55,3.26,1.58),(.55,3.66,2.22)],.075,D,8); s.tube([(.55,3.66,2.22),(.55,3.94,2.82)],.040,CHROME,7); pin(1.58,3.24,.07,.36); side([(1.42,2.90),(1.70,3.12),(1.66,3.32),(1.50,3.30)],.10,.55,Y); s.tube([(.55,3.36,3.42),(.55,2.52,3.98)],.065,D,8); s.tube([(.55,2.52,3.98),(.55,1.98,4.30)],.035,CHROME,7); s.tube([(.55,1.98,4.30),(.55,1.42,4.42)],.040,G_,6)
    side([(4.02,1.60),(4.32,1.52),(4.50,1.30),(4.52,1.05),(4.38,.84),(4.12,.78),(3.86,.86),(3.62,1.06),(3.66,1.12),(3.95,1.02),(4.02,1.30)],.92,.55,M('metal','5b6166')); [s.box((.09,.05,.20),(.55-.38+i*.19,1.06,3.58),G_,0,pitch=-24) for i in range(5)]
def hoop():
    """for the end of the street"""
    s.box((.12,3.2,.12),(0,1.6,0),IRON,0,solid='metal'); s.box((.08,.08,.75),(0,3.05,.36),IRON,0); s.box((1.25,.85,.05),(0,3.30,.72),M('plain','efeee8'),0,solid='wood'); s.box((.50,.38,.01),(0,3.22,.75),M('plain','c9502f'),0); s.box((.44,.32,.012),(0,3.22,.751),M('plain','efeee8'),0); s.lathe([(.23,0),(.25,.0),(.25,.03),(.23,.03),(.23,0)],(0,2.98,1.01),M('plain','d9622b'),12)
def postbox(c='3a4148'):
    m=M('plain',c,gloss=.35); s.box((.10,1.0,.10),(0,.5,0),WDD,0); s.box((.21,.16,.50),(0,1.08,.06),m,0); s.lathe([(.105,0),(.105,.50)],(0,1.16,-.19),m,10,pitch=90); s.box((.02,.20,.04),(.118,1.26,-.05),M('plain','c9402f'),0); s.box((.19,.20,.01),(0,1.12,.312),M('metal','b9bdbf'),0); s.solid((0,.63,.05),(.22,1.26,.50),surf='metal')
def gravel(r,h,seed=0):
    """a little island"""
    g=np.random.default_rng(seed); k=12; a=np.arange(k)*2*np.pi/k; q=r*g.uniform(.88,1.12,k)*np.where(np.abs(np.sin(a))>.7,1.25,1); m=M('concrete','c4b698'); P=[(q[i]*f*math.cos(a[i]),y,q[i]*f*math.sin(a[i])) for f,y in ((1,0),(.62,h*.72),(.36,h)) for i in range(k)]+[(0,h+.02,0)]; T=[]
    for i in range(k):
        j=(i+1)%k
        for b in (0,k): T+=[(b+i,b+k+j,b+j),(b+i,b+k+i,b+k+j)]
        T.append((2*k+i,3*k,2*k+j))
    P=np.array(P); N=P*np.array([1,0,1])/r; N[:,1]=np.repeat([1.2,1.2,2.5,4],[k,k,k,1]); N/=np.linalg.norm(N,axis=1,keepdims=True); s.tris(P,N,P[:,[0,2]]/m.m,T,m,tint=m.tint*np.repeat([.6,.85,1,1],[k,k,k,1])[:,None]); s.hull(P,surf='dirt')
def crossings():
    """the footbridges, what ends a straight view down each of them, and what swims and lies in the water"""
    c=CREEK[0]
    for k,(a,b) in enumerate(J['footbridges']):
        x,z=(a[0]+b[0])/2,(a[1]+b[1])/2; L=math.dist(a,b)
        with yard(x,z), s.at(x,G,z,math.degrees(math.atan2(a[1]-b[1],b[0]-a[0]))):
            footbridge_base(s,L,bed=c.BED-G)
            with s.thing('footbridge',nr=k): footbridge(s,L,flip=1 if k%2 else -1)
    for i,(what,x,z,yaw) in enumerate(J['covers']):
        with yard(x,z), s.at(x,G,z,yaw): dict(board=trail_board,green=green_wall,wood=firewood,rocks=two_boulders)[what](*((s,) if what=='board' else (s,3.0,i) if what=='green' else (s,2.9,i) if what=='wood' else (s,i)))
    for what,d,side,turn,nr,*long in J['afloat']:
        (x,z),yaw=c.bank(d,side); yaw+=turn
        with yard(x,z), s.at(x,G,z,yaw):
            if what=='landing': b=1 if nr%2 else -1; landing(s,boat=b,seed=nr); mine=[box(-1.35,.4,1.35,4.2),box(min(b*1.3,b*2.85),.6,max(b*1.3,b*2.85),4.0)]
            else: L=long[0]; fallen_tree(s,L,nr,-1.02 if L>7 else -.86); mine=[box(-.40,.2,.40,L+.1),box(-1.0,-.7,1.0,.3)]
        a=math.radians(yaw); LYING.extend(affinity.translate(affinity.rotate(q,-yaw,origin=(0,0)),x,z) for q in mine)
    g=np.random.default_rng(31)
    for k in range(90):     # reeds along the water's edge, not where people cross
        d,sd=g.uniform(58,235),int(g.integers(2)); i=int(np.abs(c.d-d).argmin()); w=c.edge[sd][i]+g.uniform(-.5,.35); p=c.P[i]+c.n[i]*w*(1,-1)[sd]; q=Point(*p)
        if min(abs(d-e) for e in c.fords)<5.5 or WALKS.buffer(2).contains(q) or any(LineString([a,b]).distance(q)<3.2 for a,b in J['footbridges']) or any(m.distance(q)<.9 for m in LYING): continue
        with near(*p), s.at(p[0],c.SHORE-.10,p[1],g.uniform(0,360)): reeds(s,k,int(g.integers(9,17)),g.uniform(.45,.85))
def fords():
    """where the creek is shallow: rocks on both sides of the way through, some of them big enough to hide behind, and on two of
    them a little island with first aid"""
    c=CREEK[0]
    for n,(d0,(x,z)) in enumerate(zip(c.fords,FORDS)):
        i=int(np.abs(c.d-d0).argmin()); t,r=c.t[i],c.n[i]; g=np.random.default_rng(90+n); yaw=math.degrees(math.atan2(t[0],t[1])); isle=n in(1,2)
        if isle:
            with yard(x,z), s.at(x,c.FORD-.02,z,yaw): gravel(1.75,.70,n)
        put=[]
        for k,(u,v) in enumerate(BIG[n]):      # they block the view along the creek, and leave room to swim past
            q=g.uniform(1.0,1.18); put.append((u,v,q)); px,pz=c.P[i]+t*u+r*v; y=min(c.bed[int(np.abs(c.d-c.line.project(Point(px,pz))).argmin())],c.SHORE)
            with yard(px,pz), s.at(px,y,pz,g.uniform(0,360)): boulder(s,q,G+g.uniform(.34,.52)-y,n*5+k,.25)
            ROCKS.append((float(px),float(pz),float(q)*1.02))
        for k in range(260):
            u=g.choice([-1,1])*g.uniform(1.9,5.4); v=g.uniform(-4.3,4.3); q=g.uniform(.28,.72)
            if len(put)>=12 or any(math.dist((u,v),o[:2])<q+o[2]+1.0 for o in put) or (isle and math.hypot(u/1.25,v)<1.95+q+1.0): continue     # nobody may get stuck between them
            row=sorted([(o[1]-o[2]-.42,o[1]+o[2]+.42) for o in put+[(u,v,q)] if o[0]*u>0]); at,room=-4.3,0     # somewhere there has to be a way past
            for lo,hi in row+[(4.3,4.3)]: room=max(room,lo-at); at=max(at,hi)
            if room<1.1: continue
            put.append((u,v,q)); px,pz=c.P[i]+t*u+r*v; j=int(np.abs(c.d-c.line.project(Point(px,pz))).argmin()); y=c.height(0 if v>0 else 1,j,v)
            with yard(px,pz), s.at(px,y,pz,g.uniform(0,360)): rock(s,q,(c.WATER-y)+g.uniform(-.12,.30)*q*2,int(k+n*100),q>.34)
            if q>.34: ROCKS.append((float(px),float(pz),float(q)))
# along the creek and across it, seen from the ford
BIG=[[(-4.1,-2.7),(-4.5,1.5),(4.1,3.0),(4.6,-1.2)],[(-4.2,2.6),(-4.6,-1.6),(4.2,-3.0),(4.5,1.3)],[(-4.1,-2.7),(-4.5,1.5),(4.1,3.0),(4.6,-1.2)],[(-4.2,2.6),(-4.6,-1.6),(4.2,-3.0),(4.5,1.3)]]
def grate():
    """where the creek leaves the map"""
    c=CREEK[0]
    for sg in (-1,1):
        i=int(np.abs(c.P[:,1]-sg*D2).argmin()); x=c.P[i][0]; w=9.6
        with s.into('creek_'+zone(x,sg*(D2-1))), s.at(x,0,sg*D2): [s.box((.16,2.9,.16),(-w/2+w*k/6,-.95,0),WDD,0) for k in range(7)]; [s.box((w,.07,.07),(0,y,0),IRON,0) for y in (-.72,-.32,.08)]; [s.box((.03,2.2,.03),(-w/2+w*k/40,-.95,0),IRON,0) for k in range(41)]
def block_wall(L,h=2.0,c='b9ab93'): s.box((L,h,.30),(0,h/2,0),M('brick_tan',c),0,solid='concrete'); s.box((L+.1,.10,.42),(0,h+.05,0),M('concrete'),0)
def tall_hedge(L,h=2.1,d=.95,seed=0):
    """thick enough that nobody sees or shoots through"""
    s.box((L-.30,h-.2,d-.40),(0,h/2-.05,0),M('plain','2d4a24'),0,solid='grass'); s.solids[-1][3]+=.10; s.solids[-1][5]+=.03; fine.leaves(s,L-.16,.20,h-.12,d-.20,seed)
CARC=['8a2f2b','2f5f86','3c4a42','c9c6bc','23282d','b9782e','5a6b74','7a8f6a','d8d4c8','4b3557']
def at_road(name,v,side=0.0):
    """the place on a road at that x (or z, for the two that run up and down), a bit to one side, and which way the road goes there"""
    l=ROAD[name]['line']; k=1 if name in('left','right') else 0; c=np.array([l.interpolate(q).coords[0] for q in np.arange(0,l.length,.5)]); i=int(np.abs(c[:,k]-v).argmin()); d=c[min(i+2,len(c)-1)]-c[max(i-2,0)]; d/=np.linalg.norm(d); p=c[i]+np.array([-d[1],d[0]])*side; return p[0],p[1],math.degrees(math.atan2(d[0],d[1]))
# big things that break up the long streets: (what, road, where, how far to the side, turned by, ...). Without them you could see
# from one end of the map to the other.
BLOCKS=[
 (school_bus,'upper',-58,1.2,22),(moving_truck,'upper',-43,-2.4,-8),(container,'upper',4,2.3,10),(digger,'upper',12,-1.8,-55),(mound,'upper',17,1.7,0,3),(skip,'upper',20.5,-2.9,0),(camper,'upper',62,1.6,-24),(truck_wreck,'upper',76,1.2,194,0),
 (truck_wreck,'lower',-80,1.2,198,1),(container,'lower',-66,-2.3,-6,'a8483a'),(school_bus,'lower',-4,-1.4,24),(camper,'lower',10,2.3,-9),(skip,'lower',56,1.6,20),(mound,'lower',62,-1.4,0,5),(digger,'lower',67,1.4,140),(moving_truck,'lower',84,-1.9,-16),
 (tank_wreck,'middle',-4,.3,24),(moving_truck,'lower',-30.5,-1.2,-32,'c9b28a','5a4a3a'),(moving_truck,'upper',32,1.2,-32,'6f8a5c','3c4a42'),(moving_truck,'lower',19.5,-1.2,32,'e4e1d8','2f5f86'),(container,'left',-22,2.4,-16,'8a8f94'),
 (moving_truck,'upper',-28,1.2,32,'b9c4cc','a8483a'),(skip,'lower',-55.5,2.5,16,'a86a32'),(camper,'lower',39.5,-1.2,32,'e6e0d0','6a7f4a'),(container,'upper',52,-2.4,16,'b9782e'),(moving_truck,'middle',13.5,2.3,16,'e9e6de','4b3557'),   # these ten were found by screens.py
 (camper,'middle',-40,.9,28,'e6e0d0','a8483a'),(skip,'middle',-31,-1.9,0),(moving_truck,'middle',24,-.9,-26),(container,'middle',35,1.6,8,'c98f2e'),
]
BURN=(school_bus,moving_truck,camper); WAR_=(truck_wreck,tank_wreck)
def blocks():
    for f,r,v,side,turn,*a in BLOCKS:
        x,z,yaw=at_road(r,v,side); q=Point(x,z).buffer(1.5)
        for i,c in enumerate(list(J['cars'])):
            if math.dist((c[0],c[1]),(x,z))<7.0: J['cars'].remove(c)   # their place is taken
        with s.into('cars_'+zone(x,z)) if f in BURN else street(x,z), s.at(x,0,z,yaw+turn), nice(x,z): f(*a)
def dress():
    for i,(k,x,z,yaw) in enumerate(J['things']):
        f=dict(shed=shed,pool=ring_pool,dugpool=lambda i=i: dug_pool(i),tramp=trampoline,table=picnic,veg=beds,play=playground,barrier=barrier,hoop=hoop).get(k); y=0 if k=='barrier' else G
        if k=='treehouse': f=lambda i=i: treehouse(i)
        if f is None: print('  !! what is a',k); continue
        near=min(math.inf if k in('barrier','treehouse','play') else Point(x,z).distance(h['area']) for h in HOMES)
        if near<{'shed':1.7,'pool':2.5,'dugpool':2.2,'tramp':2.0,'table':1.2,'veg':1.5}.get(k,0): print('  !! no room for',k,round(x),round(z),round(near,1)); continue
        if NICE(x,z): f=dict(shed=lambda: fine.fine_shed(s,['9a7a5c','7d8f82','a8906c'][i%3]),veg=lambda: (beds(),[tom(z_,i) for z_ in (-.85,)])).get(k,f)
        with (mid if k in('table','hoop','veg','tramp') else yard)(x,z), s.at(x,y,z,yaw), nice(x,z):
            if k in('table','tramp','hoop'):
                with s.thing(dict(table='picnic_table',tramp='trampoline',hoop='hoop')[k]): f()
            else: f()
    for i,(x,z,yaw,k) in enumerate(J['cars']):
        with s.into('cars_'+zone(x,z)), s.at(x,0 if ROADS.contains(Point(x,z)) else G,z,yaw), nice(x,z): parked(s,'suv' if k=='van' else (k if k=='pickup' else ['sedan','hatch','suv','sedan'][(i*3)%4]),CARC[(i*7+2)%10],i)
    global DOORWAYS
    DOORWAYS=doorways()
    for q in J['fences']: fence_line(q['line'],q['wood'])
    for i,(x,z,yaw) in enumerate(MAIL):
        with mid(x,z), s.at(x,G,z,yaw), s.thing('postbox'): postbox(['3a4148','ece7da','5a6b52','7a3b32'][(i*5)%4])
    crossings(); fords(); grate()
    for i,(x,z,yaw,L,k) in enumerate(J.get('screens',[])):   # found by screens.py
        with yard(x,z), s.at(x,G,z,yaw), nice(x,z): tall_hedge(L,2.15,.95,700+i) if k!='wall' else (fine.fine_wall(s,L,2.0,['b9ab93','a8786a'][i%2],i) if NICE(x,z) else block_wall(L,2.0,['b9ab93','a8786a'][i%2]))
    for i,(x,z,r) in enumerate(J['trees']):
        if any(Point(x,z).distance(h['area'])<1.1 for h in HOMES): print('  tree left out',round(x),round(z)); continue
        with yard(x,z), s.at(x,G,z): tree(s,5.0+r*1.1,r*.86,300+i,False)
    for i,(x,z,r) in enumerate(J['bushes']):
        if any(Point(x,z).distance(h['area'])<.35 for h in HOMES) or WALKS.contains(Point(x,z)) or any(math.dist((x,z),q)<2.3 for q in BLOWN) or any(math.dist((x,z),c[:2])<c[2]*1.45+r for c in J.get('craters',[])): continue
        with yard(x,z), s.at(x,G,z,i*47): bush(s,r*2,r*1.75,r*2,14,500+i)
    finish()
def tom(z,i):
    with s.at(0,0,z): fine.tomatoes(s,i)
# ================================================================= the battle
WRECKS=['sedan','hatch','suv','pickup']
def battle():
    """what the fighting has left in the streets and on the lawns, see war.py. Where everything is, is in creekside.json; battle.py looks for places"""
    y=lambda x,z: 0 if ROADS.contains(Point(x,z)) else G; was,s.plain=s.plain,False
    for i,(x,z,r) in enumerate(J.get('craters',[])):
        st=y(x,z)==0
        with (street if st else yard)(x,z), s.at(0,y(x,z),0): war.crater(s,x,z,r,i,st)
    for i,(x,z,yaw,L,rows,*more) in enumerate(J.get('bags',[])):
        with mid(x,z), s.at(x,y(x,z),z,yaw):
            war.sandbags(s,L,rows,i)
            if i%3==0: 
                with s.at(L*.18,0,.62,8): war.ammo(s,i)
            if i%4==1:
                with s.at(-L*.5-.42,0,.10): war.drum(s,['4a5a48','8a4a32','55606a'][i%3])
    for i,(x,z) in enumerate(J.get('hogs',[])):
        with mid(x,z), s.at(x,y(x,z),z): war.hedgehog(s,i)
    for i,(x,z,yaw,k) in enumerate(J.get('wrecks',[])):
        with s.into('cars_'+zone(x,z)), s.at(x,y(x,z),z,yaw), nice(x,z): war.burnt(s,k,i)
    for i,(x,z,h) in enumerate(J.get('dead',[])):
        with yard(x,z), s.at(x,G,z): war.burnt_tree(s,h,i)
    for i,(x,z,r) in enumerate(J.get('rubble',[])):
        with mid(x,z), s.at(x,y(x,z),z): war.rubble(s,r,r*.42,i,['brick_red','wood'][i%2])
    for n,x,z,yaw,L in BALCONY:      # and up on the balconies
        h=next(h for h in HOMES if h['i']==n)
        with s.at(h['x'],G,h['z'],h['yaw']), s.at(x,DK,z,yaw), mid(*s.tp((0,0,0))[[0,2]]): war.sandbags(s,L,4,n+40,1)
    s.plain=was
BALCONY=[(8,-3.0,7.36,0,1.9),(15,3.1,7.36,0,1.9),(19,2.7,7.36,0,1.9),(25,-2.5,7.36,0,1.9),(20,4.6,-7.06,0,2.3),(16,-1.5,-8.06,0,1.9),(28,-1.0,-8.06,0,1.9),(9,1.9,8.36,0,2.3),(34,.6,-8.06,0,1.9)]
# ================================================================= what makes it look lived in, in FINE_AREA
class Free:
    """where there is still room"""
    def __init__(f):
        f.g=[]; f.at={}; a,b,c,d=FINE_AREA.buffer(3).bounds; add=f.take
        for q in s.solids:
            if not(a<q[0]<c and b<q[2]<d) or q[1]+q[4]<G+.14 or q[1]-q[4]>2.2 or q[8] not in(1,4,128): continue
            cy,sy=math.cos(q[6]),math.sin(q[6]); w=abs(q[5]*math.cos(q[7]))+abs(q[4]*math.sin(q[7])); add(Polygon([(q[0]+dx*q[3]*cy+dz*w*sy,q[2]-dx*q[3]*sy+dz*w*cy) for dx,dz in((-1,-1),(1,-1),(1,1),(-1,1))]))
        for ly,sf,p in s.hulls:
            if ly in(1,4) and a<p[:,0].mean()<c and b<p[:,2].mean()<d and p[:,1].max()>G+.14 and p[:,1].min()<2: add(shapely.MultiPoint(p[:,[0,2]]).convex_hull)
        for k,x,z,yaw in J['things']:      # pools in the ground, and what lies within a round one or under a trampoline
            w,d_=dict(dugpool=(5.0,8.1),pool=(5.0,5.8),tramp=(4.0,4.0)).get(k,(0,0))
            if w: add(affinity.translate(affinity.rotate(box(-w/2,-d_/2,w/2,d_/2),-yaw,origin=(0,0)),x,z))
        for x,z,r in J.get('craters',[]): add(Point(x,z).buffer(r*1.45))
        f.ways=unary_union(climbs(.1,1.2)+[k['area'] for k in land.kinds if k.get('way')]+[place(h,LineString([(x,z),(x+(0 if a=='h' else dx*1.7),z+(dx*1.7 if a=='h' else 0))]).buffer(.75)) for h in HOMES for x,z,a,k,w in h['plan']['doors'] if k in 'FBSMF2G' for dx in (-1,1)]); f.homes=unary_union([place(h,outline(h['plan'])) for h in HOMES]); f.start=len(f.g)
        out=[]
        for a,b in J['footbridges']: a,b=np.array(a),np.array(b); e=(b-a)/np.linalg.norm(b-a); out.append(LineString([a-e*6,b+e*6]).buffer(1.7))
        for x,z in FORDS: c=CREEK[0]; i=int(np.abs(c.d-c.line.project(Point(x,z))).argmin()); r=c.n[i]; out.append(LineString([(x-r[0]*17,z-r[1]*17),(x+r[0]*17,z+r[1]*17)]).buffer(2.4))
        f.ways=unary_union([f.ways]+out); f.homes_=f.homes.buffer(.5)
        for q in (f.ways,f.homes,f.homes_,WALKS,ROADS,land.creek): shapely.prepare(q)
    def room(f,g,gap=.5,way=True,walk=True,water=True):
        if not FINE_AREA.contains(g) or any(q.distance(g)<gap for q in f.near(g,gap)): return False
        if way and shapely.dwithin(f.ways,g,.25): return False
        if walk and shapely.dwithin(WALKS,g,.5): return False
        return not(water and shapely.dwithin(land.creek,g,1.6))
    def take(f,g):
        a,b,c,d=g.bounds; f.g.append(g)
        for i in range(int(a//4),int(c//4)+1):
            for j in range(int(b//4),int(d//4)+1): f.at.setdefault((i,j),[]).append(g)
    def near(f,g,gap=0):
        """what stands there or right next to it"""
        a,b,c,d=g.bounds; seen=set()
        for i in range(int((a-gap)//4),int((c+gap)//4)+1):
            for j in range(int((b-gap)//4),int((d+gap)//4)+1):
                for q in f.at.get((i,j),()):
                    if id(q) not in seen: seen.add(id(q)); yield q
PUT=[]; PATIOS=[]; _buf={}
def wide(g,r):
    """g.buffer(r), worked out only once"""
    k=(id(g),r)
    if k not in _buf: _buf[k]=(g,g.buffer(r)); shapely.prepare(_buf[k][1])
    return _buf[k][1]
def stone(p,seed):
    """one flat stone in the lawn"""
    g=np.random.default_rng(seed); k=7; a=np.arange(k)*2*np.pi/k+g.uniform(0,1); r=g.uniform(.24,.33,k); land.paint(Polygon([(p[0]+r[i]*math.cos(a[i]),p[1]+r[i]*math.sin(a[i])*.8) for i in range(k)]),M('concrete',['b9b1a2','a79f91','c4bcac'][seed%3]),1,.012)
def finish():
    holes_=unary_union([Point(x,z).buffer(r*1.36) for x,z,r in J.get('craters',[])]+[Point(-999,-999).buffer(1)]); shapely.prepare(holes_)
    f=Free(); g=np.random.default_rng(77); roads=[r for r in ROAD.values() if 'turn' not in r]; R=lambda x,z,w,d,yaw: affinity.translate(affinity.rotate(box(-w/2,-d/2,w/2,d/2),-yaw,origin=(0,0)),x,z)
    def along(r,d,off): l=r['line']; d=min(d,l.length-.4); p,q=l.interpolate(d),l.interpolate(d+.3); t=np.array([q.x-p.x,q.y-p.y]); t/=np.linalg.norm(t)+1e-9; n=np.array([-t[1],t[0]]); return np.array([p.x,p.y])+n*off,t,n
    water=land.creek.buffer(1.0); cross=lambda r,p: any(Point(*p).distance(q['line'])<q['width']/2+q['walk']+1.0 for q in ROAD.values() if q is not r)
    # ---- the street: lamps, poles with wires, hydrants, signs, lids and drains
    for r in roads:
        L=r['line'].length; w=r['width']/2; side=1; last=None
        for d in np.arange(9,L-6,26.0):
            side=-side
            for e in (0,2,-2,4,-4,6,-6,9,-9):
                p,t,n=along(r,min(max(d+e,1),L-1),side*(w+.42)); q=Point(*p).buffer(.20)
                if NICE(*p) and not water.contains(Point(*p)) and not cross(r,p) and f.room(q,.55,True,False):
                    with s.into('street_'+zone(*p)), s.at(p[0],G,p[1],math.degrees(math.atan2(-n[0]*side,-n[1]*side))), s.thing('street_lamp'): street_lamp(s)
                    f.take(q); break
        for d in np.arange(4,L-2,17.0):
            p,t,n=along(r,d,(1 if int(d)%2 else -1)*w*.45)
            if NICE(*p) and not wide(land.creek,.5).contains(Point(*p)) and int(d/17)%2==0 and holes_.distance(Point(*p))>.5:
                with near(*p), s.at(p[0],.004,p[1],math.degrees(math.atan2(t[0],t[1]))+g.uniform(0,40)): fine.manhole(s)
            sg=1 if int(d/17)%2 else -1; p,t,n=along(r,d+5,sg*(w-.20))
            if NICE(*p) and not wide(land.creek,.5).contains(Point(*p)) and not cross(r,p) and holes_.distance(Point(*p))>.6:
                with near(*p), s.at(p[0],.002,p[1],math.degrees(math.atan2(-t[1],t[0]))): fine.drain(s)
        if r['name'] in('upper','lower'):      # one line of poles, on the outer side
            sg=-1 if r['name']=='upper' else 1; tops=[]
            for d in np.arange(3,L,29.0):
                for e in (0,3,-3,6,-6,9,-9):
                    p,t,n=along(r,min(max(d+e,1),L-1),sg*(w+r['walk']+.55)); q=Point(*p).buffer(.2)
                    if NICE(*p) and not water.contains(Point(*p)) and f.room(q,.9,True,False):
                        yaw=math.degrees(math.atan2(t[0],t[1]))
                        with s.into('street_'+zone(*p)), s.at(p[0],G,p[1],yaw): fine.pole(s); tops.append([s.tp((x*.98,7.15,.12)) for x in (-1,-.5,.5,1)]+[s.tp((.0,5.9,.17))])
                        f.take(q); break
            for a,b in zip(tops[:-1],tops[1:]):
                m=(a[0]+b[0])/2
                with s.into('street_'+zone(m[0],m[2])): [wire(s,a[i],b[i],.55 if i<4 else .7,.012 if i<4 else .022,11) for i in range(5)]
            for h in HOMES:      # and to every house
                if h['i'] in FINE and tops:
                    x0,z0,x1,z1,ax,fl,ri=(h['plan']['roofs'] or [(*area(h['plan'],True).bounds,'x',1,.5)])[0]; c=[place(h,Point(x,z)) for x in (x0,x1) for z in ((z0+z1)/2,)]; y=(RY2 if fl else RY)+ri*.55+G; t_=min(tops,key=lambda t:min(math.dist((t[4][0],t[4][2]),(q.x,q.y)) for q in c)); e=min(c,key=lambda q:math.dist((t_[4][0],t_[4][2]),(q.x,q.y)))
                    if math.dist((t_[4][0],t_[4][2]),(e.x,e.y))<34:
                        with s.into('street_'+zone(e.x,e.y)): wire(s,t_[4],(e.x,y,e.y),.8,.012,11)
        for d in np.arange(14,L,58.0):
            for e in (0,2,-2,5,-5):
                p,t,n=along(r,min(d+e,L-1),(w+.45)*(-1 if r['name']=='upper' else 1)); q=Point(*p).buffer(.2)
                if NICE(*p) and not water.contains(Point(*p)) and not cross(r,p) and f.room(q,.6,True,False):
                    with street(*p), s.at(p[0],G,p[1],math.degrees(math.atan2(-n[0],-n[1]))): hydrant(s)
                    f.take(q); break
    NAME=dict(upper='st_orchard',lower='st_mill',left='st_willow',right='st_maple',middle='st_creek',west='st_heron',east='st_heron')
    for a in ('left','right'):
        for b in ('upper','lower','middle'):
            q=ROAD[a]['line'].intersection(ROAD[b]['line']); q=q if not q.is_empty else ROAD[a]['line'].interpolate(ROAD[a]['line'].project(Point(*ROAD[b]['points'][0 if a=='left' else -1])))
            q=q if q.geom_type=='Point' else q.centroid; done=False
            for dx,dz in ((1,1),(1,-1),(-1,1),(-1,-1)):
                p=np.array([q.x+dx*(ROAD[a]['width']/2+.75),q.y+dz*(ROAD[b]['width']/2+.75)])
                if not done and NICE(*p) and not wide(ROADS,.25).contains(Point(*p)) and f.room(Point(*p).buffer(.12),.4,True,False):
                    with street(*p), s.at(p[0],G,p[1],0), s.thing('street_names'): fine.names(s,NAME[b],NAME[a])
                    f.take(Point(*p).buffer(.12)); done=True
    # tar on the cracks, and patches where somebody dug
    for r in roads:
        for d in np.arange(3,r['line'].length-3,7.5):
            p,t,n=along(r,d+g.uniform(-2,2),g.uniform(-.8,.8)*r['width']/2)
            if not NICE(*p) or wide(land.creek,1.2).contains(Point(*p)): continue
            if g.random()<.24: land.paint(R(p[0],p[1],g.uniform(1.0,2.4),g.uniform(.8,1.5),math.degrees(math.atan2(t[0],t[1]))+g.uniform(-3,3)).intersection(ROADS),M('asphalt',['a9a7a2','d9d6cf'][int(g.integers(2))]),0,.003)
            else:
                l=[p]; a=g.uniform(0,6.28)
                for _ in range(int(g.integers(5,12))): a+=g.uniform(-.7,.7); l.append(l[-1]+np.array([math.cos(a),math.sin(a)])*g.uniform(.25,.55))
                land.paint(LineString([tuple(q) for q in l]).buffer(g.uniform(.012,.024),cap_style=2,join_style=2).intersection(wide(ROADS,-.05)),M('plain','2a2a2c',gloss=.25),0,.004)
    # ---- cones around what stands in the street
    for k_,rd,v,side,turn,*a in BLOCKS:
        if k_ in BURN or k_ in WAR_: continue
        x,z,yaw=at_road(rd,v,side); wd,dp={container:(2.9,6.7),digger:(3.0,9.0),mound:(5.6,5.6),skip:(2.8,6.0)}[k_]
        for u,w_ in ((-1,-1),(1,-1),(-1,1),(1,1)):
            c=affinity.translate(affinity.rotate(Point(u*(wd/2+.35),w_*(dp/2+.35)),-(yaw+turn),origin=(0,0)),x,z); q=c.buffer(.13)
            if wide(ROADS,-.3).contains(c) and f.room(q,.12,False,False,False):
                with street(c.x,c.y), s.at(c.x,0,c.y,g.uniform(0,90)), s.thing('cone'): fine.cone(s)
                f.take(q)
    # ---- the yards
    for h in HOMES:
        if h['i'] not in FINE: continue
        i=h['i']; p=h['plan']; P=lambda x,z: (lambda q:(q.x,q.y))(place(h,Point(x,z))); back=area(p).bounds[1]
        def put_(what,q,yaw,kind=None,y=G,name=None,small=False):
            x,z=q.centroid.x,q.centroid.y; f.take(q); PUT.append((i,kind or name or getattr(what,'__name__','?'),round(x,1),round(z,1)))
            with near(x,z) if small else mid(x,z), s.at(x,y,z,yaw), nice(x,z):
                if kind:
                    with s.thing(kind): what(s)
                else: what(s)
        # a patio behind the back door, with a table, chairs and a grill
        for x,z,a,k,w,*_ in p['doors']:
            if k not in('B','S') or a!='h' or abs(z-back)>.01 or z>0: continue
            for wd,dp,sh in [(w_,d_,q*s_) for w_,d_ in ((5.2,3.6),(4.6,3.2),(4.0,2.8),(3.6,2.3)) for q in (0,.6,1.2) for s_ in (1,-1)]:
                under=any(d.get('posts') and d['r'][1]<back-.1 for d in p['decks']); z0=back-TW/2; pat=place(h,box(x+sh-wd/2,z0-dp-(1.0 if under else 0),x+sh+wd/2,z0))
                if WALKS.distance(pat)>.6 and land.creek.distance(pat)>2 and not any(q.distance(pat)<.05 and q.area>.12 for q in f.near(pat,.05) if not f.homes_.contains(q)): break
            else: continue
            PATIOS.append(pat); land.paint(pat,M('sidewalk','d9c4a4'),1,.010); [land.paint(LineString([e0,e1]).buffer(.09,cap_style=3),M('brick_red','c9b3a4'),1,.014) for e0,e1 in zip(list(pat.exterior.coords)[:-1],list(pat.exterior.coords)[1:])]
            spots=[(x+sh+sg*(wd/2-u),z0-v) for sg in (1,-1) for u in (1.0,1.25,.8) for v in (dp-1.0,dp-.7,1.3,dp)]; c=['c2453a','3f7f8f','c98f2e'][i%3]
            for a_,b_ in spots:
                x_,z_=P(a_,b_); q=Point(x_,z_).buffer(.48)
                if f.room(q,.35,False) and f.ways.distance(q)>.35:
                    fire=i%4==2; away=1.22 if fire else .80      # some have a fire pit instead
                    if fire: put_(lambda s: fine.fire_pit(s,i),Point(x_,z_).buffer(.62),g.uniform(0,45),name='fire_pit')
                    else: put_(lambda s: umbrella_table(s,c),q,g.uniform(0,45),'umbrella_table')
                    for an in np.arange(4)*90+h['yaw']+45+(g.uniform(-12,12) if fire else 0):
                        cx,cz=x_+away*math.sin(math.radians(an)),z_+away*math.cos(math.radians(an)); qc=R(cx,cz,.46,.46,an+180)
                        if not any(o.distance(qc)<.06 for o in f.near(qc,.06)) and FINE_AREA.contains(qc): put_(lambda s: (fallen if WAR and g.random()<.4 else (lambda s,f: f(s)))(s,lambda s: fine.garden_chair(s,['f1eee6','3f5a4a','8a4b3a'][i%3])),qc,an+180+g.uniform(-14,14),'chair')
                    break
            for a_,b_ in spots[::-1]:
                x_,z_=P(a_,b_); q=Point(x_,z_).buffer(.30)
                if f.room(q,.45,False) and f.ways.distance(q)>.3: put_(bbq,q,g.uniform(0,90),'bbq'); break
        # and what else lies around in the garden
        todo=[(fine.laundry,(4.0,1.3),'laundry',1.0),(fine.doghouse,(1.2,1.5),None,.6),(fine.hammock,(4.2,1.1),None,1.0),(fine.woodpile,(1.3,1.0),None,.6),(fine.lounger,(.7,2.0),None,.7),(fine.birdbath,(.7,.7),None,.8),(fine.barrow,(.7,1.4),None,.5),(fine.compost,(1.1,1.1),None,.6),(fine.toys,(1.3,1.2),None,.4),(fine.mower,(.6,1.6),None,.5),(fine.gnome,(.25,.25),None,.3)]
        mine=h['area'].buffer(9.5).difference(h['area'].buffer(.9)).difference(unary_union([o['area'].buffer(4) for o in HOMES if o is not h]+[wide(WALKS,.6),wide(land.creek,2.0),wide(f.ways,.35)])).intersection(FINE_AREA); inner=place(h,box(area(p).bounds[0]-7,area(p).bounds[1]-10,area(p).bounds[2]+7,area(p).bounds[3]-1.5))
        big=[q for q in todo if q[1][0]>3]; small=[q for q in todo if q[1][0]<=3]; todo=[big[(i//2+i)%2]]+[small[(j*2+i*3)%len(small)] for j in range(len(small))]     # what needs the most room first
        for j,(what,(wd,dp),kind,gap) in enumerate(todo):
            for _ in range(160):
                bx=(inner.intersection(mine) if j<8 and not inner.intersection(mine).is_empty else mine); x0,z0,x1,z1=bx.bounds; x_,z_=g.uniform(x0,x1),g.uniform(z0,z1); yaw=h['yaw']+90*int(g.integers(4))+g.uniform(-12,12); q=R(x_,z_,wd,dp,yaw)
                if bx.contains(q) and f.room(q,gap+.25): put_(lambda s: what(s,*((i,) if what in(fine.laundry,fine.toys,fine.woodpile) else ())),q,yaw,kind,name=what.__name__,small=what in(fine.gnome,fine.toys)); break
        # stones that lead from the front door's path around the house
        ring_=place(h,area(p).buffer(1.5,join_style=2)).exterior; n=int(ring_.length/.78); run=[ring_.interpolate(k*ring_.length/n) for k in range(n)]
        a0=int(g.integers(n)); cnt=0
        for k in range(n):
            q=run[(k+a0)%n]; o=q.buffer(.30)
            if cnt<14 and NICE(q.x,q.y) and not wide(f.ways,.1).intersects(o) and not WALKS.intersects(o) and not any(b.distance(o)<.1 for b in f.near(o,.1)): stone((q.x,q.y),i*50+k); cnt+=1
            elif cnt: cnt=99
    # ---- around the trees, along the walls and the fences
    for k,(x,z,r) in enumerate(J['trees']):
        if NICE(x,z) and all(Point(x,z).distance(h['area'])>=1.1 for h in HOMES):
            q=Point(x,z).buffer(.95); ok=f.ways.distance(q)>.1 and WALKS.distance(q)>.1 and not any(o.distance(q)<.05 for o in f.near(q,.05) if o.area>.2)
            with near(x,z), s.at(x,G,z): fine.ring(s,.85,k) if ok and k%2 else [tuft_(.15*math.cos(a)*1.6,.15*math.sin(a)*1.6,k*9+n) for n,a in enumerate(np.arange(7)*.9)]
    edge=[place(h,outline(h['plan'])).buffer(.16).exterior for h in HOMES if NICE(h['x'],h['z'])]+[l for q in J['fences'] for l in (LineString(q['line']).parallel_offset(.14,'left'),LineString(q['line']).parallel_offset(.14,'right')) if not l.is_empty]+[R(x,z,L+.1,.75 if k!='wall' else .55,yaw).exterior for x,z,yaw,L,k in J['screens']]
    hard=unary_union([WALKS]+[k['area'] for k in land.kinds if k.get('way')]+[land.creek]+[q.buffer(.05) for q in PATIOS]+[holes_]); beds_=f.homes
    for l in lines(shapely.MultiLineString([c for l in edge for c in ([l] if l.geom_type!='MultiLineString' else l.geoms)])):
        for d in np.arange(.2,l.length,.62):
            p=l.interpolate(d+g.uniform(-.25,.25)); x,z=p.x,p.y
            if g.random()<.30 or not NICE(x,z) or wide(hard,.12).contains(p) or f.homes.contains(p): continue
            with near(x,z), s.at(x,G,z): fine.tuft(s,int(x*37+z*91)%9999,int(g.integers(6,11)),.13,g.uniform(.16,.30))
    for _ in range(int(FINE_AREA.area*.09)):      # and here and there on the lawn, more of them near the creek
        x,z=g.uniform(*FINE_AREA.bounds[::2]),g.uniform(*FINE_AREA.bounds[1::2]); q=Point(x,z); dc=land.creek.distance(q)
        if wide(hard,.2).contains(q) or wide(f.homes,.3).contains(q) or (dc>3 and g.random()<.72): continue
        with near(x,z), s.at(x,G,z): fine.tuft(s,int(x*41+z*77)%9999,int(g.integers(5,10)),.16,g.uniform(.14,.24) if dc>3 else g.uniform(.24,.42))
    for h in HOMES:      # the corner stores have a parking lot
        if h['kind']!='store': continue
        g_=area(h['plan']).bounds; P=lambda *q: place(h,box(*q)); land.paint(P(g_[0]+.5,g_[3]+TW/2,g_[2]-.5,g_[3]+1.75),M('sidewalk','cfc8bb'),1,.008); line_=M('plain','d9d7cf')
        for x in (-2.9,0,2.9,-7.1,-9.4,7.1,9.4): land.paint(P(x-.05,g_[3]+2.5,x+.05,g_[3]+7.3),line_,1,.012)
        for k,(x,c,col) in enumerate(((-1.45,'hatch',3),(8.25,'suv',6))):
            q=place(h,Point(x,g_[3]+5.2))
            with s.into('cars_'+zone(q.x,q.y)), s.at(q.x,G,q.y,h['yaw']+(180 if k else 0)), nice(q.x,q.y): parked(s,c,CARC[(col+h['i'])%10],70+k+h['i'])
        for x in (-1.45,1.45,-8.25,8.25):
            q=place(h,Point(x,g_[3]+2.75))
            with near(q.x,q.y), s.at(q.x,G,q.y,h['yaw']): s.box((1.7,.13,.18),(0,.065,0),M('concrete','c9c2b4'),.02)
    if WAR:      # what lies around in the streets since then: most of it near the shell holes and in front of the damaged houses
        at=[(x,z,r+3.5) for x,z,r in J.get('craters',[]) for _ in range(5)]+[(x,z,3.0) for x,z in BLOWN for _ in range(7)]; street_=unary_union([WALKS,ROADS]).intersection(FINE_AREA); x0,z0,x1,z1=street_.bounds; shapely.prepare(street_); n=0
        for i in range(900):
            if i<len(at)*2: a,b=at[i%len(at)][:2]; w=at[i%len(at)][2]; x,z=float(g.normal(a,w*.55)),float(g.normal(b,w*.55))
            else: x,z=float(g.uniform(x0,x1)),float(g.uniform(z0,z1))
            q=Point(x,z)
            if n>420 or not street_.contains(q) and i>=len(at)*2 or not NICE(x,z) or holes_.contains(q) or land.creek.distance(q)<.4 or f.homes.contains(q) or any(o.distance(q)<.15 for o in f.near(q.buffer(.2),.15)): continue
            with near(x,z), s.at(x,0 if ROADS.contains(q) else G,z,float(g.uniform(0,360))): war.litter(s,i); n+=1
    c=collections.Counter(q[1] for q in PUT); print('  things placed in the yards and streets',len(f.g)-f.start,dict(c),'patios',len(PATIOS))
def fallen(s,f,hh=.27):
    """a chair that somebody has knocked over"""
    with s.ghost(), s.at(0,hh,.10,0,0,90), s.at(0,-.45,0): f(s)
    s.solid((0,.26,0),(.90,.50,.56),surf='wood')
def tuft_(x,z,k):
    with s.at(x,0,z): fine.tuft(s,k,7,.10,.24)
# ================================================================= the edge of the map
def edges():
    m=M('wood','8f867b'); g=np.random.default_rng(8)
    for sg in (-1,1):   # wooden fences, open where a road or the creek leaves
        for horizontal in (True,False):
            L=2*W2 if horizontal else 2*D2; line=LineString([(-W2,sg*D2),(W2,sg*D2)] if horizontal else [(sg*W2,-D2),(sg*W2,D2)]); keep=line.difference(ROADS.buffer(.2)).difference(land.creek.buffer(-.3))
            for q in lines(keep):
                (ax,az),(bx,bz)=q.coords[0],q.coords[-1]; n=max(1,round(q.length/6)); yaw=0 if horizontal else 90
                for i in range(n):
                    x,z=ax+(bx-ax)*(i+.5)/n,az+(bz-az)*(i+.5)/n
                    with s.into('edge_'+zone(x,z)), s.at(x,G,z,yaw): l=q.length/n; s.box((l,1.95,.06),(0,1.0,0),m,0); s.box((l+.02,.06,.14),(0,2.0,0),m,0); [s.box((.13,2.1,.13),(-l/2+l*k/2,1.05,.07),m,0) for k in (0,1)]; s.solid((0,1.0,0),(l,2.0,.12),surf='wood')
    for sg in (-1,1): s.solid((0,9,sg*(D2+.42)),(2*W2+4,24,1.0),layer=CLIP); s.solid((sg*(W2+.42),9,0),(1.0,24,2*D2+4),layer=CLIP)
    s.solid((0,17.5,0),(2*W2+4,1,2*D2+4),layer=CLIP)
    # trees and houses behind it, only to look at
    with s.ghost():
        spots=[]; block=unary_union([ROADS.buffer(5),land.creek.buffer(3)])
        for i in range(900):
            a=g.uniform(0,1); d=g.uniform(3.5,34); x,z=(g.uniform(-W2-25,W2+25),g.choice([-1,1])*(D2+d)) if a<.62 else (g.choice([-1,1])*(W2+d),g.uniform(-D2-20,D2+20))
            if len(spots)>105 or block.contains(Point(x,z)) or any(math.dist((x,z),q)<5.2 for q in spots): continue
            spots.append((x,z))
        rows=[(x,sg*(D2+16+3*((i*5)%3)),0 if sg<0 else 180) for sg in (-1,1) for i,x in enumerate(np.arange(-150,160,24.0))]+[(sg*(W2+20),z,90 if sg<0 else -90) for sg in (-1,1) for z in (-52,-6,50 if sg<0 else 2,)]; far=[]
        for i,(x,z,yaw) in enumerate(rows):
            if block.buffer(6).contains(Point(x,z)): continue
            far.append(Point(x,z).buffer(9));
            with s.into('far_'+zone(x,z)), s.at(x+g.uniform(-3,3),G,z+g.uniform(-2,2),yaw+g.uniform(-7,7)): far_house(i)
        for i,(x,z) in enumerate(spots):
            if any(f.contains(Point(x,z)) for f in far): continue
            with s.into('far_trees_'+zone(x,z)), s.at(x,G,z): tree(s,g.uniform(6.5,9.5),g.uniform(2.0,3.0),900+i,False,'d8ecc4',60)
def far_house(i):
    w,d=[(11,9),(14,9),(9,11),(16,10)][i%4]; two=i%3!=0; h=RY2 if two else RY; m=M('siding',SIDING[(i*7+3)%10]); dn=1.5
    for o,u,L in (((-w/2,0,d/2),(1,0,0),w),((w/2,0,-d/2),(-1,0,0),w),((w/2,0,d/2),(0,0,-1),d),((-w/2,0,-d/2),(0,0,1),d)): s.face(o,u,(0,1,0),L,h,m,density=dn)
    for fl in range(2 if two else 1):
        for k in range(int(w/3.2)): x=-w/2+w*(k+.5)/int(w/3.2); y=F+1.5+fl*(F2-F); [s.box((1.5,1.35,.06),(x,y,zz),GLASSD,0) for zz in (d/2,-d/2)]; [s.box((1.75,1.6,.03),(x,y,zz),TRIM,0) for zz in (d/2,-d/2)]
    s.box((1.1,2.1,.08),(w*.18,F+1.05,d/2),M('paint',DOORS[i%7]),0); gable(s,-w/2,-d/2,w/2,d/2,'x',h,h-.1,2.3,M('shingles',ROOFS[i%6]),m)
def packs():
    """where health is: (house or None, x, z, floor), or on the little island at that ford"""
    for n,x,z,up in PACKS:
        if up=='isle': (x,z)=FORDS[n]; s.spot('HealthPacks',x,Creek.FORD+.70,z); continue
        if n is None: s.spot('HealthPacks',x,G+.02,z); continue
        h=next(h for h in HOMES if h['i']==n)
        with s.at(h['x'],G,h['z'],h['yaw']): s.spot('HealthPacks',x,(F2 if up else F)+.02,z)
PACKS=[(6,-3.0,1.2,0),(9,0.0,-4.6,0),(11,2.4,-1.0,0),(12,.6,.7,0),(14,-6.4,-2.6,0),(17,-1.6,3.9,0),(20,5.0,-4.0,0),(22,-8.6,-2.2,0),(24,5.0,3.6,0),(27,4.4,-.6,0),(30,-1.4,-4.6,0),(33,-1.6,-4.9,0),(34,-1.0,4.9,0),(1,0,0,'isle'),(2,0,0,'isle'),(None,44.5,-17.0,'')]
ROADS=WALKS=None
def picture(path,S=10,top=2.0):
    """all hit boxes from above. top = nothing higher than this over the floor"""
    import cv2
    im=np.full((int((2*D2+6)*S),int((2*W2+6)*S),3),(150,190,170),np.uint8); T=lambda P: np.array([((x+W2+3)*S*16,(z+D2+3)*S*16) for x,z in P],np.int32)
    col={0:(178,184,188),4:(96,150,104),7:(150,190,215),9:(190,140,70),1:(110,150,190),5:(170,160,150),8:(120,120,190)}
    for ly,sf,p in sorted(s.hulls,key=lambda h:h[2][:,1].max()):
        q=p[p[:,1]>p[:,1].max()-(.05 if sf!=4 else 9)]
        if p[:,1].max()>G+DK+3: continue
        h=shapely.MultiPoint([(a[0],a[2]) for a in q]).convex_hull
        if h.geom_type=='Polygon': c=col.get(sf,(200,200,200)); c=(120,120,124) if sf==0 and abs(p[:,1].max())<.01 else c; cv2.fillPoly(im,[T(h.exterior.coords)],c,cv2.LINE_AA,4)
    if CREEK:   # water, darker where it's too deep to stand
        c=CREEK[0]; over=unary_union([r for r in (WALKS,ROADS) if r is not None])
        for area_,col_,k in ((c.area.buffer(-1.5),(196,150,96),.55),(c.deep(),(168,112,52),.60)):
            la=im.copy(); [cv2.fillPoly(la,[T(q.exterior.coords)],col_,cv2.LINE_AA,4) for q in polys(area_.difference(over))]; im=cv2.addWeighted(la,k,im,1-k,0)
    for b in sorted(s.solids,key=lambda b:b[1]):
        lo,hi=b[1]-b[4],b[1]+b[4]
        if b[8] not in(1,) or lo>top or (hi<G+.05 and hi>-1) or hi<-1: continue
        cy,sy=math.cos(b[6]),math.sin(b[6]); P=[(b[0]+dx*b[3]*cy+dz*b[5]*math.cos(b[7])*sy,b[2]-dx*b[3]*sy+dz*b[5]*math.cos(b[7])*cy) for dx,dz in((-1,-1),(1,-1),(1,1),(-1,1))]; c=(60,62,72) if hi>G+2.2 else ((90,120,160) if hi>G+.5 else (195,205,215)); cv2.fillPoly(im,[T(P)],c,cv2.LINE_AA,4)
    for d in s.doors:
        if d['p'][1]<2: e=(math.cos(d['yaw'])*d['w']/2,-math.sin(d['yaw'])*d['w']/2); x,_,z=d['p']; q=T([(x-e[0],z-e[1]),(x+e[0],z+e[1])]); cv2.line(im,tuple(map(int,q[0])),tuple(map(int,q[1])),(40,40,215),3,cv2.LINE_AA,4)
    for g,c in (('RedSpawns',(40,40,230)),('BlueSpawns',(230,90,30)),('HealthPacks',(60,200,60))):
        for k,v in s.spots.items():
            if k.startswith(g):
                for x,_,z,_ in v: q=T([(x,z)])[0]; cv2.circle(im,tuple(map(int,q)),int((.9 if g=='HealthPacks' else .4)*S*16),c,-1,cv2.LINE_AA,4)
    cv2.imwrite(path,im)
def main(q='draft',only=None):
    global ROADS,WALKS
    s.density={'draft':7,'beta':9,'final':12}[q]; read_homes(); planks(); road,walk,creek=build_ground(); ROADS,WALKS=road,walk
    houses(only); blocks(); WAR and battle(); dress(); edges(); packs()
    creek.no_room(s,walk,[LineString([tuple(a),tuple(b)]) for a,b in J['footbridges']],ROCKS,LYING); return s
from kit import tidy as kit_tidy
if __name__=='__main__':
    if sys.argv[1:]==['rooms']:      # for find_rooms.gd: every room of every house, where health packs can be
        read_homes(); import json as j_; j_.dump([[h['i'],G+y,[list(map(float,c)) for c in place(h,box(*r[:4])).exterior.coords[:4]]] for h in HOMES for y,rs in ((F,h['plan']['rooms']),(F2,h['plan']['up'] or [])) for r in rs],open('/tmp/rooms.json','w')); sys.exit()
    q=sys.argv[1] if len(sys.argv)>1 else 'draft'; main('draft' if q in('plan','rules') else q)
    import collections; c=collections.Counter(); kd=collections.Counter()
    for n,ch in s.chunks.items():
        for k,b in ch.items(): t=sum(len(i) for i in b.idx); c[n.rstrip('0123456789_') if '_in' not in n else 'inside']+=t; kd[k]+=t
    print(dict(c)); print(dict(kd),'all',sum(kd.values()),'chunks',len(s.chunks),'solids',len(s.solids),'hulls',len(s.hulls),'doors',len(s.doors),'panes',len(s.panes),'lamps',len(s.lamps))
    if q=='rules': build.only_rules(s,'creekside')
    elif q=='plan':
        import sight,cv2; picture('/tmp/creekside.png'); im=cv2.imread('/tmp/creekside.png'); sight.report(s,W2,D2,im[30:-30,30:-30],'/tmp/creekside_sight.png')
    else:
        kit_tidy(s); W,H,spp,ps={'draft':(4096,4096,48,2),'beta':(4096,4096,96,3),'final':(4096,4096,196,4)}[q]; set_=dict(W=W,H=H,spp=spp,passes=ps,bounds=(-W2-2,-D2-2,W2+2,D2+2,8.0),probe=(1.25,1.25),low=-2.75); build.build(s,'creekside',**set_)
        import broken; broken.write(s,'creekside',set_)
