"""Creekside: a suburb on both sides of a creek, 240 x 150 m. The layout (roads, houses, fences, trees) is in creekside.json, the
houses are built by homes.py and the ground by land.py. This puts them together and adds everything in between.

  python3 creekside.py [draft|beta|final]     then  extras/tests/import_map.sh --name=creekside
  python3 creekside.py rules             only the hit boxes, doors, spawns and the water: seconds instead of minutes, to try out a
                                         layout. Then import_map.sh with --only=rules as well. What you see stays as it was
  python3 creekside.py plan              only a picture of the hit boxes from above, /tmp/creekside.png, and how far people can see

PLAIN = the first, simple version: sharp edges and only rough shapes for whatever isn't finished yet."""
import sys, json, os
from homes import *
from land import *
from creekstuff import *
import fine
from shapely import affinity
import build, layout
PLAIN=True
FINE={8,14,15}     # these houses are finished, inside and out: see fine.py
FINE_AREA=box(-61,-67,5,3)     # and so is everything here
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
def near(x,z): return s.into('small_'+zone(x,z)+'_near')     # nobody misses it from far away, so it isn't drawn then: see MapLook
import contextlib
@contextlib.contextmanager
def nice(x,z):
    was=s.plain; s.plain=PLAIN and not NICE(x,z)
    try: yield
    finally: s.plain=was
fine.YARD=lambda h,x,z: yard(*s.tp((x,0,z))[[0,2]])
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
    land.gone=[place(h,area(h['plan'])).buffer(-.05,join_style=2) for h in HOMES]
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
HOMES=[]; LOTS=[]; MAIL=[]; FORDS=[]; ROCKS=[]; LYING=[]
def place(h,g):
    """from a house's own plan to the map"""
    return affinity.translate(affinity.rotate(g,-h['yaw'],origin=(0,0)),h['x'],h['z'])
def home_of(h,x,z):
    a=math.radians(h['yaw']); dx,dz=x-h['x'],z-h['z']; return dx*math.cos(a)-dz*math.sin(a),dx*math.sin(a)+dz*math.cos(a)
def look(i,team):
    if team is not None: return dict(out=M('siding',['a8483a','5d7f9e'][team]),roof=['5a4a44','4a525c'][team],door='f1ece0',seed=i,w1=['efe7da','dbe4e8'][team],w2=['f1e8d8','e0e8ea'][team],w3=['c4b49a','aebfc6'][team])
    kind=(i*7)%10; return dict(out=M('brick_tan') if kind==3 else (M('brick_red','e8dcd4') if kind==7 else (M('stucco',SIDING[(i*3)%10]) if kind==5 else M('siding',SIDING[(i*3+i//10)%10]))),surf='concrete' if kind in(3,5,7) else 'wood',gable=M('siding',SIDING[(i*3+i//10)%10]),roof=ROOFS[(i*5)%6],door=DOORS[(i*4+1)%7],seed=i,
        w1=['efe7da','e6e2d2','dfe6da','eadfd0'][i%4],w2=['e6ebe4','efe6d6','e2e8ec','f0e6dc'][i%4],w3=['cfd8c6','d5c7b0','c6d0d6','d8cdb8'][(i//2)%4],w4=['e4e6de','d8e2dc','ece2cc'][i%3],c=['a8a08c','8d9a94','a3937f','8b97a3'][i%4],cab=['f0ebe0','d9e2d6','efe6da','c9b79a'][i%4])
def read_homes():
    n=[0,0]
    for i,q in enumerate(J['houses']):
        t={'red':0,'blue':1}.get(q['team']); p=PLAN[q['plan']]; p=mirror(p) if q['mirror'] else p; name='home%02d'%i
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
            b=House(s,h['plan'],h['name'],dict(look(h['i'],h['team']),fine=h['i'] in FINE),h['team'],h['i']); b.gaps=h.get('gaps',[]); b.build()
            if h['team'] is not None:
                spots=h['plan']['spots']; outs=[(d[0],d[1]) for d in h['plan']['doors'] if d[3] in('F','F2','S','M','B','G')]; grp=['RedSpawns','BlueSpawns'][h['team']]+('' if h['nr']==1 else str(h['nr']))
                for x,z in spots: ex=min(outs,key=lambda o:math.dist(o,(x,z))); s.spot(grp,x,F+.02,z,math.degrees(math.atan2(x-ex[0],z-ex[1])))
def planks():
    """from one balcony to the next"""
    m=M('wood','b9a184')
    for a,b in J['planks']:
        l=LineString([a,b]); ends=[]
        for h in HOMES:
            for d in h['plan']['decks']:
                q=place(h,box(*d['r'])); hit=l.intersection(q.exterior)
                if not hit.is_empty and q.distance(Point(*a))<.01 or not hit.is_empty and q.distance(Point(*b))<.01: p=hit if hit.geom_type=='Point' else list(hit.geoms)[0]; h.setdefault('gaps',[]).append((home_of(h,p.x,p.y),1.5)); ends.append(p)
        if len(ends)!=2: print('  !! a plank that leads nowhere',a,b,len(ends)); continue
        L=l.length; yaw=math.degrees(math.atan2(-(b[1]-a[1]),b[0]-a[0])); mx,mz=(a[0]+b[0])/2,(a[1]+b[1])/2
        with yard(mx,mz): [s.box((L,.06,.42),(mx+math.sin(math.radians(yaw))*o,G+DK+.03,mz+math.cos(math.radians(yaw))*o),m.but(tint=m.tint*t),.01,yaw) for o,t in ((-.45,.9),(0,1.0),(.45,.86))]; s.solid((mx,G+DK+.03,mz),(L,.07,1.34),yaw,surf='wood')
# ================================================================= yards and streets
def doorways():
    """in front of every door to the outside"""
    return unary_union([place(h,box(x-w/2-.35,z-1.6,x+w/2+.35,z+1.6) if a=='h' else box(x-1.6,z-w/2-.35,x+1.6,z+w/2+.35)) for h in HOMES for x,z,a,k,w,*_ in h['plan']['doors'] if k in('F','F2','B','M','S','G')])
def fence_line(line,wood):
    m=M('wood','a0968a') if wood else M('paint','f0ece2'); h=1.8 if wood else .95
    for (ax,az),(bx,bz) in [(a,b) for q in lines(LineString(line).difference(DOORWAYS)) if q.length>.6 for a,b in zip(q.coords[:-1],q.coords[1:])]:
        L=math.dist((ax,az),(bx,bz)); n=max(1,round(L/2.6)); yaw=math.degrees(math.atan2(-(bz-az),bx-ax))
        if L<.3: continue
        l=L/n; g=np.random.default_rng(int(abs(ax*31+az*17))%9999)
        for i in range(n):      # every piece can break on its own
            x,z=ax+(bx-ax)*(i+.5)/n,az+(bz-az)*(i+.5)/n
            with yard(x,z), s.at(x,G,z,yaw), s.thing('fence' if wood else 'picket'):
                if wood: k=max(1,round(l/.15)); [s.box((l/k-.004,h+g.uniform(-.02,.02),.022),(-l/2+l*(j+.5)/k,h/2+.03,.012),m.but(tint=m.tint*g.uniform(.80,1.08)),0,cell=1.9,faces='YzZ') for j in range(k)]; [s.box((l,.09,.035),(0,y,-.018),m.but(tint=m.tint*.85),0) for y in (.35,h-.30)]
                else: k=max(2,round(l/.16)); [s.box((.085,h-.06,.02),(-l/2+l*(j+.5)/k,h/2+.02,.022),m,0,cell=1.9,faces='xXYzZ') for j in range(k)]; [s.box((l,.07,.03),(0,y,-.004),m,0) for y in (.28,h-.24)]
                for x_ in ([-l/2+.055] if i==0 else [])+[l/2-(.055 if i==n-1 else 0)]: s.box((.11,h+.08,.11),(x_,(h+.08)/2,-.03),m.but(tint=m.tint*(.8 if wood else 1)),0); s.box((.13,.03,.13),(x_,h+.095,-.03),m,0)
                s.solid((0,h/2,0),(l,h,.10),surf='wood')
def shed(): s.box((2.5,2.05,2.1),(0,1.025,0),M('siding','9a7a5c'),.02,solid='wood'); gable(s,-1.25,-1.05,1.25,1.05,'x',2.02,2.0,.62,M('shingles','5d5a55'),M('siding','9a7a5c'),.22); s.box((1.0,1.8,.05),(0,.92,1.07),M('wood','e8dcc6'),.01)
def ring_pool():
    """a pool that stands on the lawn"""
    r,h,k=2.35,1.12,12; w=M('metal','4d86a8'); a=np.arange(k)*2*np.pi/k; s.hull([(r*math.cos(q),y,r*math.sin(q)) for q in a for y in (0,h)],surf='metal')
    if s.plain: s.lathe([(r,0),(r,h),(r-.16,h),(r-.16,h-.14)],(0,0,0),w,k,False); s.lathe([(r-.15,0),(0,0)],(0,h-.12,0),M('plain','3fa9c8',gloss=.9),k,False); return
    k=30; s.lathe([(r-.03,.02),(r-.03,h-.05)],(0,0,0),w,k,False); s.lathe([(r-.10,h-.02),(r-.14,h-.13)],(0,0,0),M('plain','2f7fa0'),k,False); s.lathe([(r-.13,0),(r*.5,.004),(0,0)],(0,h-.13,0),M('plain','3fa9c8',gloss=1),k,False); s.lathe([(r+.05,h-.06),(r+.06,h+.01),(r-.12,h+.01),(r-.12,h-.05)],(0,0,0),M('plain','ece7da',gloss=.3),k,False)
    for q in np.arange(10)*np.pi/5: s.box((.09,h-.04,.06),((r-.01)*math.cos(q),(h-.04)/2,(r-.01)*math.sin(q)),M('plain','ece7da',gloss=.3),.008,yaw=90-math.degrees(q)); s.box((.20,.06,.12),((r+.02)*math.cos(q),.03,(r+.02)*math.sin(q)),IRON,.01,yaw=90-math.degrees(q))
    with s.at(0,0,r+.02): [s.tube([(x*.22,0,.28),(x*.22,h+.55,.06),(x*.22,h+.55,-.16),(x*.22,h-.1,-.24)],.018,CHROME,7) for x in (-1,1)]; [s.box((.42,.03,.09),(0,.25+i*.27,.235-i*.05),PLASTIC('ece7da'),.006) for i in range(4)]
    s.tube([(.7+.38*math.cos(q),h-.10,-.5+.38*math.sin(q)) for q in np.linspace(0,2*np.pi,15)],.10,M('plain','e8564a',gloss=.5),8,False); s.box((.62,.05,1.7),(-.9,h-.10,.3),M('plain','e3a52c',gloss=.4),.02,yaw=35)
def trampoline():
    k=12; r=1.85; s.lathe([(r-.14,.84),(r,.84),(r,.90),(r-.14,.90)],(0,0,0),M('fabric','2f5f86'),k,False); s.lathe([(r-.14,.87),(0,.87)],(0,0,0),M('fabric','2a2d31'),k,False); s.lathe([(0,.86),(r-.14,.86)],(0,0,0),M('fabric','2a2d31'),k,False)
    [s.box((.06,.86,.06),(1.7*math.cos(a),.43,1.7*math.sin(a)),IRON,0) for a in np.arange(6)*np.pi/3]; s.hull([(r*math.cos(q),y,r*math.sin(q)) for q in np.arange(k)*2*np.pi/k for y in (.80,.90)],surf='soft')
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
    with s.at(3.6,0,-2.2): [s.box((.10,2.5,.10),(x*1.7,1.25,z*.7),b,0,pitch=z*-14) for x in (-1,1) for z in (-1,1)]; s.box((3.6,.10,.10),(0,2.42,0),b,0,solid='metal'); [(s.box((.5,.04,.24),(x,.55,0),BLACK,0),[s.box((.015,1.85,.015),(x+k*.22,1.48,0),IRON,0) for k in (-1,1)]) for x in (-.8,.8)]; [s.solid((x*1.7,1.25,0),(.12,2.5,.5),surf='metal') for x in (-1,1)]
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
def container(c='3f6f8f'):
    m=M('metal',c,gloss=.2); s.box((2.45,2.6,6.1),(0,1.3,0),m,0,solid='metal'); [s.box((.06,2.4,.07),(x*1.24,1.3,-2.8+i*.7),m.but(tint=m.tint*.8),0) for x in (-1,1) for i in range(9)]; [s.box((.05,2.3,.05),(x*.55,1.25,3.07),STEEL,0) for x in (-1,1)]
def skip(c='4f6d5a'):
    m=M('metal',c); [s.box((.10,1.75,5.4),(x*1.12,.98,0),m,0,solid='metal') for x in (-1,1)]; [s.box((2.3,1.75,.10),(0,.98,z*2.68),m,0,solid='metal') for z in (-1,1)]; s.box((2.2,.9,5.3),(0,.55,0),M('dirt','8a8075'),0,solid='wood'); [s.box((.8,.10,2.2),(x,1.35,z),WDD,0,yaw=a,pitch=18) for x,z,a in ((-.3,.8,20),(.4,-.9,-35))]
def mound(seed=0,r=2.6,h=1.75):
    g=np.random.default_rng(seed); k=11; a=np.arange(k)*2*np.pi/k; q=r*g.uniform(.86,1.10,k); lo=[(q[i]*math.cos(a[i]),0,q[i]*math.sin(a[i])) for i in range(k)]; hi=[(q[i]*.34*math.cos(a[i]),h,q[i]*.34*math.sin(a[i])) for i in range(k)]; s.hull(lo+hi,surf='dirt'); m=M('dirt','a58c6c'); P=np.array(lo+hi+[(0,h,0)]); T=[]
    for i in range(k): j=(i+1)%k; T+=[(i,k+j,j),(i,k+i,k+j),(k+i,2*k,k+j)]
    N=P*np.array([1,0,1])/max(r,1); N[:,1]=.62; N[k:,1]=1.3; N/=np.linalg.norm(N,axis=1,keepdims=True); s.tris(P,N,P[:,[0,2]]/m.m,T,m)
def digger():
    y=M('plain','e2a22b',gloss=.3); [s.box((.55,.75,3.3),(x*1.0,.38,0),M('plain','2a2d31'),0,solid='metal') for x in (-1,1)]; s.box((2.3,1.0,2.7),(0,1.3,-.35),y,0,solid='metal'); s.box((1.05,1.35,1.5),(-.55,2.4,.1),GLASSD,0,solid='metal'); s.box((1.15,.08,1.6),(-.55,3.1,.1),y,0); s.box((.35,.40,3.0),(.55,2.75,1.8),y,0,pitch=-32,solid='metal'); s.box((.28,.32,2.4),(.55,2.55,3.75),y,0,pitch=62,solid='metal'); s.box((.95,.7,.7),(.55,1.15,4.1),M('metal','5b6166'),0,solid='metal')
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
            put.append((u,v,q)); px,pz=c.P[i]+t*u+r*v; j=int(np.abs(c.d-c.line.project(Point(px,pz))).argmin()); w=abs(v); sd=0 if v>0 else 1; f=c.foot[sd][j]; e=c.edge[sd][j]; y=c.bed[j] if w<f else c.bed[j]+(c.SHORE-c.bed[j])*min((w-f)/(e-f),1)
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
 (school_bus,'upper',-58,1.2,22),(moving_truck,'upper',-43,-2.4,-8),(container,'upper',4,2.3,10),(digger,'upper',12,-1.8,-55),(mound,'upper',17,1.7,0,3),(skip,'upper',20.5,-2.9,0),(camper,'upper',62,1.6,-24),(moving_truck,'upper',76,-2.2,14,'d9d2c2','2f5f86'),
 (moving_truck,'lower',-78,1.4,24),(container,'lower',-66,-2.3,-6,'a8483a'),(school_bus,'lower',-4,-1.4,24),(camper,'lower',10,2.3,-9),(skip,'lower',56,1.6,20),(mound,'lower',62,-1.4,0,5),(digger,'lower',67,1.4,140),(moving_truck,'lower',84,-1.9,-16),
 (camper,'middle',-4,0,32),(moving_truck,'lower',-30.5,-1.2,-32,'c9b28a','5a4a3a'),(moving_truck,'upper',32,1.2,-32,'6f8a5c','3c4a42'),(moving_truck,'lower',19.5,-1.2,32,'e4e1d8','2f5f86'),(container,'left',-22,2.4,-16,'8a8f94'),
 (moving_truck,'upper',-28,1.2,32,'b9c4cc','a8483a'),(skip,'lower',-55.5,2.5,16,'a86a32'),(camper,'lower',39.5,-1.2,32,'e6e0d0','6a7f4a'),(container,'upper',52,-2.4,16,'b9782e'),(moving_truck,'middle',13.5,2.3,16,'e9e6de','4b3557'),   # these ten were found by screens.py
 (camper,'middle',-40,.9,28,'e6e0d0','a8483a'),(skip,'middle',-31,-1.9,0),(moving_truck,'middle',24,-.9,-26),(container,'middle',35,1.6,8,'c98f2e'),
]
BURN=(school_bus,moving_truck,camper)
def blocks():
    for f,r,v,side,turn,*a in BLOCKS:
        x,z,yaw=at_road(r,v,side); q=Point(x,z).buffer(1.5)
        for i,c in enumerate(list(J['cars'])):
            if math.dist((c[0],c[1]),(x,z))<7.0: J['cars'].remove(c)   # their place is taken
        with s.into('cars_'+zone(x,z)) if f in BURN else street(x,z), s.at(x,0,z,yaw+turn), nice(x,z): f(*a)
def dress():
    for i,(k,x,z,yaw) in enumerate(J['things']):
        f=dict(shed=shed,pool=ring_pool,tramp=trampoline,table=picnic,veg=beds,play=playground,barrier=barrier,hoop=hoop).get(k); y=0 if k=='barrier' else G
        if k=='treehouse': f=lambda i=i: treehouse(i)
        if f is None: print('  !! what is a',k); continue
        near=min(math.inf if k in('barrier','treehouse','play') else Point(x,z).distance(h['area']) for h in HOMES)
        if near<{'shed':1.7,'pool':2.5,'tramp':2.0,'table':1.2,'veg':1.5}.get(k,0): print('  !! no room for',k,round(x),round(z),round(near,1)); continue
        if NICE(x,z): f=dict(shed=lambda: fine.fine_shed(s,['9a7a5c','7d8f82','a8906c'][i%3]),veg=lambda: (beds(),[tom(z_,i) for z_ in (-.85,)])).get(k,f)
        with yard(x,z), s.at(x,y,z,yaw), nice(x,z):
            if k in('table','tramp','hoop'):
                with s.thing(dict(table='picnic_table',tramp='trampoline',hoop='hoop')[k]): f()
            else: f()
    for i,(x,z,yaw,k) in enumerate(J['cars']):
        with s.into('cars_'+zone(x,z)), s.at(x,0 if ROADS.contains(Point(x,z)) else G,z,yaw), nice(x,z): parked(s,'suv' if k=='van' else (k if k=='pickup' else ['sedan','hatch','suv','sedan'][(i*3)%4]),CARC[(i*7+2)%10],i)
    global DOORWAYS
    DOORWAYS=doorways()
    for q in J['fences']: fence_line(q['line'],q['wood'])
    for i,(x,z,yaw) in enumerate(MAIL):
        with yard(x,z), s.at(x,G,z,yaw), s.thing('postbox'): postbox(['3a4148','ece7da','5a6b52','7a3b32'][(i*5)%4])
    crossings(); fords(); grate()
    for i,(x,z,yaw,L,k) in enumerate(J.get('screens',[])):   # found by screens.py
        with yard(x,z), s.at(x,G,z,yaw), nice(x,z): tall_hedge(L,2.15,.95,700+i) if k!='wall' else (fine.fine_wall(s,L,2.0,['b9ab93','a8786a'][i%2],i) if NICE(x,z) else block_wall(L,2.0,['b9ab93','a8786a'][i%2]))
    for i,(x,z,r) in enumerate(J['trees']):
        if any(Point(x,z).distance(h['area'])<1.1 for h in HOMES): print('  tree left out',round(x),round(z)); continue
        with yard(x,z), s.at(x,G,z): tree(s,5.0+r*1.1,r*.86,300+i,False)
    for i,(x,z,r) in enumerate(J['bushes']):
        if any(Point(x,z).distance(h['area'])<.35 for h in HOMES) or WALKS.contains(Point(x,z)): continue
        with yard(x,z), s.at(x,G,z,i*47): bush(s,r*2,r*1.75,r*2,14,500+i)
    finish()
def tom(z,i):
    with s.at(0,0,z): fine.tomatoes(s,i)
# ================================================================= what makes it look lived in, in FINE_AREA
class Free:
    """where there is still room"""
    def __init__(f):
        f.g=[]; a,b,c,d=FINE_AREA.buffer(3).bounds
        for q in s.solids:
            if not(a<q[0]<c and b<q[2]<d) or q[1]+q[4]<G+.14 or q[1]-q[4]>2.2 or q[8] not in(1,4,128): continue
            cy,sy=math.cos(q[6]),math.sin(q[6]); w=abs(q[5]*math.cos(q[7]))+abs(q[4]*math.sin(q[7])); f.g.append(Polygon([(q[0]+dx*q[3]*cy+dz*w*sy,q[2]-dx*q[3]*sy+dz*w*cy) for dx,dz in((-1,-1),(1,-1),(1,1),(-1,1))]))
        for ly,sf,p in s.hulls:
            if ly in(1,4) and a<p[:,0].mean()<c and b<p[:,2].mean()<d and p[:,1].max()>G+.14 and p[:,1].min()<2: f.g.append(shapely.MultiPoint(p[:,[0,2]]).convex_hull)
        f.ways=unary_union([k['area'] for k in land.kinds if k.get('way')]+[place(h,LineString([(x,z),(x+(0 if a=='h' else dx*1.7),z+(dx*1.7 if a=='h' else 0))]).buffer(.75)) for h in HOMES for x,z,a,k,w in h['plan']['doors'] if k in 'FBSMF2G' for dx in (-1,1)]); f.homes=unary_union([place(h,outline(h['plan'])) for h in HOMES]); f.start=len(f.g)
        out=[]
        for a,b in J['footbridges']: a,b=np.array(a),np.array(b); e=(b-a)/np.linalg.norm(b-a); out.append(LineString([a-e*6,b+e*6]).buffer(1.7))
        for x,z in FORDS: c=CREEK[0]; i=int(np.abs(c.d-c.line.project(Point(x,z))).argmin()); r=c.n[i]; out.append(LineString([(x-r[0]*17,z-r[1]*17),(x+r[0]*17,z+r[1]*17)]).buffer(2.4))
        f.ways=unary_union([f.ways]+out)
    def room(f,g,gap=.5,way=True,walk=True,water=True):
        if not FINE_AREA.contains(g) or any(q.distance(g)<gap for q in f.g): return False
        if way and f.ways.distance(g)<.25: return False
        if walk and WALKS.distance(g)<.5: return False
        return not(water and land.creek.distance(g)<1.6)
    def take(f,g): f.g.append(g)
PUT=[]; PATIOS=[]
def stone(p,seed):
    """one flat stone in the lawn"""
    g=np.random.default_rng(seed); k=7; a=np.arange(k)*2*np.pi/k+g.uniform(0,1); r=g.uniform(.24,.33,k); land.paint(Polygon([(p[0]+r[i]*math.cos(a[i]),p[1]+r[i]*math.sin(a[i])*.8) for i in range(k)]),M('concrete',['b9b1a2','a79f91','c4bcac'][seed%3]),1,.012)
def finish():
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
            if NICE(*p) and not land.creek.buffer(.5).contains(Point(*p)) and int(d/17)%2==0:
                with near(*p), s.at(p[0],.004,p[1],math.degrees(math.atan2(t[0],t[1]))+g.uniform(0,40)): fine.manhole(s)
            sg=1 if int(d/17)%2 else -1; p,t,n=along(r,d+5,sg*(w-.20))
            if NICE(*p) and not land.creek.buffer(.5).contains(Point(*p)) and not cross(r,p):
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
                    x0,z0,x1,z1,ax,fl,ri=h['plan']['roofs'][0]; c=[place(h,Point(x,z)) for x in (x0,x1) for z in ((z0+z1)/2,)]; y=(RY2 if fl else RY)+ri*.55+G; t_=min(tops,key=lambda t:min(math.dist((t[4][0],t[4][2]),(q.x,q.y)) for q in c)); e=min(c,key=lambda q:math.dist((t_[4][0],t_[4][2]),(q.x,q.y)))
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
                if not done and NICE(*p) and not ROADS.buffer(.25).contains(Point(*p)) and f.room(Point(*p).buffer(.12),.4,True,False):
                    with street(*p), s.at(p[0],G,p[1],0), s.thing('street_names'): fine.names(s,NAME[b],NAME[a])
                    f.take(Point(*p).buffer(.12)); done=True
    # tar on the cracks, and patches where somebody dug
    for r in roads:
        for d in np.arange(3,r['line'].length-3,7.5):
            p,t,n=along(r,d+g.uniform(-2,2),g.uniform(-.8,.8)*r['width']/2)
            if not NICE(*p) or land.creek.buffer(1.2).contains(Point(*p)): continue
            if g.random()<.24: land.paint(R(p[0],p[1],g.uniform(1.0,2.4),g.uniform(.8,1.5),math.degrees(math.atan2(t[0],t[1]))+g.uniform(-3,3)).intersection(ROADS),M('asphalt',['a9a7a2','d9d6cf'][int(g.integers(2))]),0,.003)
            else:
                l=[p]; a=g.uniform(0,6.28)
                for _ in range(int(g.integers(5,12))): a+=g.uniform(-.7,.7); l.append(l[-1]+np.array([math.cos(a),math.sin(a)])*g.uniform(.25,.55))
                land.paint(LineString([tuple(q) for q in l]).buffer(g.uniform(.012,.024),cap_style=2,join_style=2).intersection(ROADS.buffer(-.05)),M('plain','2a2a2c',gloss=.25),0,.004)
    # ---- cones around what stands in the street
    for k_,rd,v,side,turn,*a in BLOCKS:
        if k_ in BURN: continue
        x,z,yaw=at_road(rd,v,side); wd,dp={container:(2.9,6.7),digger:(3.0,9.0),mound:(5.6,5.6),skip:(2.8,6.0)}[k_]
        for u,w_ in ((-1,-1),(1,-1),(-1,1),(1,1)):
            c=affinity.translate(affinity.rotate(Point(u*(wd/2+.35),w_*(dp/2+.35)),-(yaw+turn),origin=(0,0)),x,z); q=c.buffer(.13)
            if ROADS.buffer(-.3).contains(c) and f.room(q,.12,False,False,False):
                with street(c.x,c.y), s.at(c.x,0,c.y,g.uniform(0,90)), s.thing('cone'): fine.cone(s)
                f.take(q)
    # ---- the yards
    for h in HOMES:
        if h['i'] not in FINE: continue
        i=h['i']; p=h['plan']; P=lambda x,z: (lambda q:(q.x,q.y))(place(h,Point(x,z))); back=area(p).bounds[1]
        def put_(what,q,yaw,kind=None,y=G):
            x,z=q.centroid.x,q.centroid.y; f.take(q); PUT.append((i,kind or getattr(what,'__name__','?'),round(x,1),round(z,1)))
            with yard(x,z), s.at(x,y,z,yaw), nice(x,z):
                if kind:
                    with s.thing(kind): what(s)
                else: what(s)
        # a patio behind the back door, with a table, chairs and a grill
        for x,z,a,k,w,*_ in p['doors']:
            if k not in('B','S') or a!='h' or abs(z-back)>.01 or z>0: continue
            for wd,dp,sh in [(w_,d_,q*s_) for w_,d_ in ((5.2,3.6),(4.6,3.2),(4.0,2.8),(3.6,2.3)) for q in (0,.6,1.2) for s_ in (1,-1)]:
                under=any(d.get('posts') and d['r'][1]<back-.1 for d in p['decks']); z0=back-TW/2; pat=place(h,box(x+sh-wd/2,z0-dp-(1.0 if under else 0),x+sh+wd/2,z0))
                if WALKS.distance(pat)>.6 and land.creek.distance(pat)>2 and not any(q.distance(pat)<.05 and q.area>.12 for q in f.g if not f.homes.buffer(.5).contains(q)): break
            else: continue
            PATIOS.append(pat); land.paint(pat,M('sidewalk','d9c4a4'),1,.010); [land.paint(LineString([e0,e1]).buffer(.09,cap_style=3),M('brick_red','c9b3a4'),1,.014) for e0,e1 in zip(list(pat.exterior.coords)[:-1],list(pat.exterior.coords)[1:])]
            spots=[(x+sh+sg*(wd/2-u),z0-v) for sg in (1,-1) for u in (1.0,1.25,.8) for v in (dp-1.0,dp-.7,1.3,dp)]; c=['c2453a','3f7f8f','c98f2e'][i%3]
            for a_,b_ in spots:
                x_,z_=P(a_,b_); q=Point(x_,z_).buffer(.48)
                if f.room(q,.35,False) and f.ways.distance(q)>.35:
                    put_(lambda s: umbrella_table(s,c),q,g.uniform(0,45),'umbrella_table')
                    for an in np.arange(4)*90+h['yaw']+45:
                        cx,cz=x_+.80*math.sin(math.radians(an)),z_+.80*math.cos(math.radians(an)); qc=R(cx,cz,.46,.46,an+180)
                        if not any(o.distance(qc)<.06 for o in f.g) and FINE_AREA.contains(qc): put_(lambda s: fine.garden_chair(s,['f1eee6','3f5a4a','8a4b3a'][i%3]),qc,an+180+g.uniform(-14,14),'chair')
                    break
            for a_,b_ in spots[::-1]:
                x_,z_=P(a_,b_); q=Point(x_,z_).buffer(.30)
                if f.room(q,.45,False) and f.ways.distance(q)>.3: put_(bbq,q,g.uniform(0,90),'bbq'); break
        # and what else lies around in the garden
        todo=[(fine.laundry,(4.0,1.3),'laundry',1.0),(fine.doghouse,(1.2,1.5),None,.6),(fine.hammock,(4.2,1.1),None,1.0),(fine.woodpile,(1.3,1.0),None,.6),(fine.lounger,(.7,2.0),None,.7),(fine.birdbath,(.7,.7),None,.8),(fine.barrow,(.7,1.4),None,.5),(fine.compost,(1.1,1.1),None,.6),(fine.toys,(1.3,1.2),None,.4),(fine.mower,(.6,1.6),None,.5),(fine.gnome,(.25,.25),None,.3)]
        mine=h['area'].buffer(9.5).difference(h['area'].buffer(.9)).difference(unary_union([o['area'].buffer(4) for o in HOMES if o is not h]+[WALKS.buffer(.6),land.creek.buffer(2.0),f.ways.buffer(.35)])).intersection(FINE_AREA); inner=place(h,box(area(p).bounds[0]-7,area(p).bounds[1]-10,area(p).bounds[2]+7,area(p).bounds[3]-1.5))
        big=[q for q in todo if q[1][0]>3]; small=[q for q in todo if q[1][0]<=3]; todo=[big[(i//2+i)%2]]+[small[(j*2+i*3)%len(small)] for j in range(len(small))]     # what needs the most room first
        for j,(what,(wd,dp),kind,gap) in enumerate(todo):
            for _ in range(160):
                bx=(inner.intersection(mine) if j<8 and not inner.intersection(mine).is_empty else mine); x0,z0,x1,z1=bx.bounds; x_,z_=g.uniform(x0,x1),g.uniform(z0,z1); yaw=h['yaw']+90*int(g.integers(4))+g.uniform(-12,12); q=R(x_,z_,wd,dp,yaw)
                if bx.contains(q) and f.room(q,gap+.25): put_(lambda s: what(s,*((i,) if what in(fine.laundry,fine.toys,fine.woodpile) else ())),q,yaw,kind); break
        # stones that lead from the front door's path around the house
        ring_=place(h,area(p).buffer(1.5,join_style=2)).exterior; n=int(ring_.length/.78); run=[ring_.interpolate(k*ring_.length/n) for k in range(n)]
        a0=int(g.integers(n)); cnt=0
        for k in range(n):
            q=run[(k+a0)%n]; o=q.buffer(.30)
            if cnt<14 and NICE(q.x,q.y) and not f.ways.buffer(.1).intersects(o) and not WALKS.intersects(o) and not any(b.distance(o)<.1 for b in f.g): stone((q.x,q.y),i*50+k); cnt+=1
            elif cnt: cnt=99
    # ---- around the trees, along the walls and the fences
    for k,(x,z,r) in enumerate(J['trees']):
        if NICE(x,z) and all(Point(x,z).distance(h['area'])>=1.1 for h in HOMES):
            q=Point(x,z).buffer(.95); ok=f.ways.distance(q)>.1 and WALKS.distance(q)>.1 and not any(o.distance(q)<.05 for o in f.g if o.area>.2)
            with near(x,z), s.at(x,G,z): fine.ring(s,.85,k) if ok and k%2 else [tuft_(.15*math.cos(a)*1.6,.15*math.sin(a)*1.6,k*9+n) for n,a in enumerate(np.arange(7)*.9)]
    edge=[place(h,outline(h['plan'])).buffer(.16).exterior for h in HOMES if NICE(h['x'],h['z'])]+[l for q in J['fences'] for l in (LineString(q['line']).parallel_offset(.14,'left'),LineString(q['line']).parallel_offset(.14,'right')) if not l.is_empty]+[R(x,z,L+.1,.75 if k!='wall' else .55,yaw).exterior for x,z,yaw,L,k in J['screens']]
    hard=unary_union([WALKS]+[k['area'] for k in land.kinds if k.get('way')]+[land.creek]+[q.buffer(.05) for q in PATIOS]); beds_=f.homes
    for l in lines(shapely.MultiLineString([c for l in edge for c in ([l] if l.geom_type!='MultiLineString' else l.geoms)])):
        for d in np.arange(.2,l.length,.62):
            p=l.interpolate(d+g.uniform(-.25,.25)); x,z=p.x,p.y
            if g.random()<.30 or not NICE(x,z) or hard.buffer(.12).contains(p) or f.homes.contains(p): continue
            with near(x,z), s.at(x,G,z): fine.tuft(s,int(x*37+z*91)%9999,int(g.integers(6,11)),.13,g.uniform(.16,.30))
    for _ in range(420):      # and here and there on the lawn, more of them near the creek
        x,z=g.uniform(*FINE_AREA.bounds[::2]),g.uniform(*FINE_AREA.bounds[1::2]); q=Point(x,z); dc=land.creek.distance(q)
        if hard.buffer(.2).contains(q) or f.homes.buffer(.3).contains(q) or (dc>3 and g.random()<.72): continue
        with near(x,z), s.at(x,G,z): fine.tuft(s,int(x*41+z*77)%9999,int(g.integers(5,10)),.16,g.uniform(.14,.24) if dc>3 else g.uniform(.24,.42))
    print('  finished corner: things placed',len(f.g)-f.start,PUT)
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
    houses(only); blocks(); dress(); edges(); packs()
    creek.no_room(s,walk,[LineString([tuple(a),tuple(b)]) for a,b in J['footbridges']],ROCKS,LYING); return s
from kit import tidy as kit_tidy
if __name__=='__main__':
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
