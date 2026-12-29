"""What makes a house of homes.py look lived in, inside and out, and its yard and street. All of it follows from the floor plan: where
walls are free, where windows and doors are, what stands where. So it fits every plan, and changes along with it.
House.build() calls inside() and outside() for every house with look['fine']."""
from props import *
import homes, kit, war
from homes import F,F2,RY,RY2,H,DK,TW,TI,TRIM,WINDOW,area,as_list,gable
from shapely.geometry import box as rect, Point, Polygon, LineString
from shapely import affinity
from shapely.ops import unary_union
# how much room furniture takes: width, depth, height
FOOT=dict(wtv=(1.4,.14,1.8),sofa=(2.15,.95,.85),coffee=(1.15,.62,.45),tv=(1.6,.48,1.25),shelf=(1.0,.34,2.1),armchair=(.95,.9,.9),chair=(.46,.48,.9),bed=(1.6,2.12,.95),dresser=(1.2,.5,.86),wardrobe=(1.35,.62,2.1),desk=(1.3,.68,1.25),cab=(.8,.64,.92),cabsink=(.8,.64,.92),stove=(.62,.62,.95),fridge=(.76,.68,1.8),island=(1.5,.8,.92),tub=(.8,1.65,.6),toilet=(.42,.68,.8),vanity=(.8,.5,1.7),car=(2.1,4.6,1.5),bench=(1.8,.66,1.95),wire=(1.2,.46,1.85),gondola=(2.4,.8,1.55),checkout=(.7,2.1,1.0),cooler=(2.9,.8,2.1),crates=(1.6,.8,1.3))
def near_(h): return h.s.into(h.n+'_near')      # what is only drawn from close up, outside
STONE=M('concrete','a9a398')
ART=['art_leaves','art_shapes','art_sunset','poster_hills','art_lake','poster_sun','poster_music','poster_cat']
CLOTH=['a8483a','4d6f86','6a7f4a','c98f2e','7d6aa8','d8cdb8','5c6470']; TOWEL=['d9c7a8','8fa9b8','c98f7a','a9b88f']
def footprint(it):
    nm,x,z,yaw,*a=it; w,d,h=(a[0],a[1],.78) if nm=='dtable' else FOOT.get(nm,(.6,.6,.9)); return affinity.translate(affinity.rotate(rect(-w/2,-d/2,w/2,d/2),-yaw,origin=(0,0)),x,z),h
class Side:
    """one wall of a room, seen from inside: a = where it begins, e = along it, n = into the room"""
    def __init__(q,h,floor,r,a,e,n,L): q.h,q.floor,q.r,q.a,q.e,q.n,q.L=h,floor,r,np.array(a,float),np.array(e,float),np.array(n,float),L; q.yaw=math.degrees(math.atan2(n[0],n[1])); q.ar=area(h.p,floor)
    def thick(q,t): p=q.a+q.e*t-q.n*.06; return TI/2 if q.ar.contains(Point(*p)) else TW/2
    def at(q,t,out=0.0): p=q.a+q.e*t+q.n*(q.thick(t)+out); return p[0],p[1]
    def holes(q):
        for o in q.h.holes:
            if o['floor']!=q.floor: continue
            d=np.array(o['p'])-q.a
            if abs(d@q.n)<.03 and abs(abs(np.array(o['e'])@q.e)-1)<.01 and -.01<d@q.e<q.L+.01: yield d@q.e,o
    def free(q,y0,y1,margin=.15,deep=.55,ends=.12):
        """the stretches where nothing is between these heights"""
        cut=[(t-o['w']/2-margin,t+o['w']/2+margin) for t,o in q.holes() if o['y']<y1 and o['y']+o['h']>y0]
        cut+=[(a,b) for f,x,z,a,b,lo,hi in q.h.hung if f==q.floor and abs(x-q.a[0])+abs(z-q.a[1])<.01 and lo<y1 and hi>y0]
        for g,hh in q.h.stuff[q.floor]:
            if hh<=y0: continue
            c=[(np.array(p)-q.a) for p in g.exterior.coords]; dn=[p@q.n for p in c]; de=[p@q.e for p in c]
            if min(dn)<deep and max(dn)>0 and max(de)>0 and min(de)<q.L: cut.append((min(de)-.06,max(de)+.06))
        for a,b,c,d in (as_list(q.h.p['hole']) if q.floor==1 or q.h.p['stair'] else []):      # stairs along the wall
            for p,w in (((a,b),(c,d)),): t0,t1=sorted(((np.array((a,b))-q.a)@q.e,(np.array((c,d))-q.a)@q.e)); s0,s1=sorted(((np.array((a,b))-q.a)@q.n,(np.array((c,d))-q.a)@q.n)); s0<.5 and s1>0 and cut.append((t0-.1,t1+.1))
        out=[(ends,q.L-ends)]
        for u,v in cut: out=[z for f0,f1 in out for z in ((f0,min(f1,u)),(max(f0,v),f1)) if z[1]-z[0]>.05]
        return sorted(out,key=lambda z:z[0]-z[1])
def sides(h,floor,i):
    x0,z0,x1,z1,k=(h.p['up'] if floor else h.p['rooms'])[i]
    return [Side(h,floor,i,(x0,z0),(1,0),(0,1),x1-x0),Side(h,floor,i,(x1,z1),(-1,0),(0,-1),x1-x0),Side(h,floor,i,(x0,z1),(0,-1),(1,0),z1-z0),Side(h,floor,i,(x1,z0),(0,1),(-1,0),z1-z0)]
def fits(h,floor,g,room,gap=.0):
    """is there room for something with this outline? Doors stay free, and the places where people start"""
    x0,z0,x1,z1,k=room
    if not rect(x0+.07,z0+.07,x1-.07,z1-.07).contains(g): return False
    if any(g.distance(q)<=gap for q,hh in h.stuff[floor]): return False
    for o in h.holes:
        if o['floor']==floor and o['y']<.1:
            p,e,n=np.array(o['p']),np.array(o['e']),np.array(o['n']); w=o['w']/2+.12; c=[p+e*w*a+n*b for a,b in ((-1,-1.0),(1,-1.0),(1,1.0),(-1,1.0))]
            if Polygon([tuple(q) for q in c]).intersects(g): return False
    if any(rect(*q).buffer(.35).intersects(g) for q in as_list(h.p['hole'])): return False
    return not (floor==0 and any(g.distance(Point(*q))<.45 for q in h.p['spots']))
def put(h,floor,room,x,z,yaw,w,d,hh,kind,f,*a):
    """something that stands on the floor; "kind" = what it is when it breaks, or None"""
    g=affinity.translate(affinity.rotate(rect(-w/2,-d/2,w/2,d/2),-yaw,origin=(0,0)),x,z)
    if not fits(h,floor,g,room): return False
    s=h.s; h.stuff[floor].append((g,hh))
    with s.at(x,(F,F2)[floor],z,yaw):
        if kind:
            with s.thing(kind): f(s,*a)
        else: f(s,*a)
    return True
# ================================================================= small things
def unlit(s,h=1.42,c='f3e3c0'): s.lathe([(0,0),(.14,0),(.14,.015),(.02,.035),(.012,.05),(.012,h)],(0,0,0),IRON,10); s.lathe([(.20,h-.07),(.13,h+.24)],(0,0,0),M('fabric',c,glow=.30),14); s.lathe([(.128,h+.24),(.198,h-.07)],(0,0,0),M('fabric',c,glow=.45),14); s.solid((0,h/2+.1,0),(.1,h+.2,.1),surf='metal')
def small_lamp(s,y,c='e8c98a',b='5a7d86'): s.lathe([(0,0),(.06,0),(.075,.05),(.03,.16),(.012,.20),(.012,.26)],(0,y,0),PLASTIC(b),10); s.lathe([(.14,.22),(.09,.40)],(0,y,0),M('fabric',c,glow=.32),12)
def bedside(s,k=0): nightstand(s,False); small_lamp(s,.50,['e8c98a','dfe3e0','e2b9a4'][k%3],['5a7d86','8a4b3a','6a7f4a'][k%3]); s.box((.13,.03,.19),(.13,.515,.06),M('plain',CLOTH[k%7]),.004,yaw=18)
def basket(s,c='c9a878'): s.lathe([(0,0),(.17,0),(.21,.42),(.215,.44),(.19,.44),(.16,.06),(0,.06)],(0,0,0),M('fabric',c),12); s.box((.26,.10,.24),(0,.42,0),FAB('e4ddd0'),.04,yaw=20); s.box((.18,.08,.20),(.03,.47,-.02),FAB('8fa9b8'),.04,yaw=-30); s.solid((0,.22,0),(.36,.44,.36),surf='soft')
def shoes(s,k=0):
    for i in range(3):
        c=['3a2f28','a8483a','e4e0d6','4d6f86'][(i+k)%4]
        for x in (-.055,.055): s.box((.085,.055,.26),(i*.30-.30+x,.028,(i%2)*.03),M('plain',c,gloss=.2),.025,yaw=(i-1)*6); s.box((.08,.05,.12),(i*.30-.30+x,.075,-.06+(i%2)*.03),M('plain',c,gloss=.2),.025,yaw=(i-1)*6)
def coats(s,L=1.1,k=0):
    s.box((L,.10,.025),(0,1.66,.013),WDD,.006); n=max(3,int(L/.24))
    for i in range(n):
        x=-L/2+L*(i+.5)/n; s.tube([(x,1.66,.02),(x,1.63,.07),(x,1.67,.085)],.008,IRON,5)
        if (i*3+k)%4!=1: c=CLOTH[(i*2+k)%7]; s.box((.30,.78,.10),(x,1.24,.085),FAB(c),.045); s.box((.09,.62,.08),(x-.17,1.24,.09),FAB(c),.035,roll=5); s.box((.09,.62,.08),(x+.17,1.24,.09),FAB(c),.035,roll=-5)
def towel(s,k=0): s.tube([(-.28,1.25,.055),(.28,1.25,.055)],.010,CHROME,6); [s.box((.02,.03,.055),(x,1.25,.027),CHROME,.004) for x in (-.28,.28)]; c=FAB(TOWEL[k%4]); s.box((.36,.50,.022),(-.02,1.01,.07),c,.008); s.box((.36,.34,.020),(-.02,1.09,.04),c.but(tint=c.tint*.9),.008); s.box((.361,.05,.024),(-.02,.82,.07),FAB('f0ebe0'),.004)
def roll(s): s.box((.03,.05,.09),(-.07,.72,.045),CHROME,.004); s.lathe([(.018,-.05),(.052,-.05),(.052,.05),(.018,.05)],(0,.72,.075),WHITE,12,roll=90)
def shower(s,L=1.62,k=0):
    """a rail with a curtain, over the edge of the tub. x = along it"""
    s.tube([(-L/2,2.0,0),(L/2,2.0,0)],.012,CHROME,6); curtain(s,-L/2+.02,1.99,0,.62,1.62,FAB(['e9e4d8','c9d8dc','e6d2b8'][k%3]),-1)
def switch(s): s.box((.075,.115,.010),(0,1.12,.005),WHITE,.003); s.box((.022,.045,.012),(0,1.125,.010),M('plain','e4ddcf'),.003)
def outlet(s): s.box((.075,.115,.008),(0,.30,.004),WHITE,.003); [s.box((.034,.028,.003),(0,.30+q,.0095),M('plain','d8d2c4'),.001) for q in (-.025,.025)]
def smoke(s): s.lathe([(0,-.035),(.05,-.035),(.062,-.02),(.062,0)],(0,0,0),WHITE,12)
def picture(s,name,w,c):
    was=s.plain; s.plain=True; frame_pic(s,name,w,1.58,c); s.plain=was
ON_TOP=[]
def _t(f): ON_TOP.append(f); return f
@_t
def toaster(s): s.box((.27,.17,.16),(0,.09,0),STEEL,.03); [s.box((.20,.006,.025),(0,.176,z),BLACK,.001) for z in (-.03,.03)]; s.box((.012,.03,.03),(.14,.11,0),BLACK,.004)
@_t
def kettle(s): s.lathe([(0,0),(.085,0),(.09,.03),(.075,.15),(.05,.18),(0,.19)],(0,0,0),M('plain','a8322a',gloss=.6),12); s.tube([(-.07,.05,0),(-.13,.08,0),(-.13,.17,0),(-.05,.19,0)],.011,BLACK,5); s.tube([(.07,.10,0),(.12,.16,0)],.016,M('plain','a8322a',gloss=.6),6)
@_t
def fruit(s): s.lathe([(0,.02),(.05,0),(.06,.01),(.14,.08),(.145,.085),(.05,.03),(0,.03)],(0,0,0),M('wood','b08a5c'),14); [s.ball(.040,(.055*math.cos(a),.085,.055*math.sin(a)),M('plain',c,gloss=.4),9,6) for a,c in ((0,'c23a2a'),(1.6,'e0a02c'),(3.1,'7fa03a'),(4.7,'d9622b'))]; s.ball(.042,(0,.13,0),M('plain','c23a2a',gloss=.4),9,6)
@_t
def knives(s): s.box((.10,.20,.15),(0,.10,0),M('wood','7a5a3c'),.01,pitch=-12); [s.box((.014,.075,.024),(-.03+i*.02,.23,-.055+.02*(i%2)),BLACK,.004,pitch=-12) for i in range(4)]
@_t
def coffee_maker(s): s.box((.19,.05,.24),(0,.025,0),BLACK,.012); s.box((.19,.30,.09),(0,.16,-.075),BLACK,.012); s.box((.19,.09,.23),(0,.29,0),BLACK,.015); s.lathe([(0,0),(.06,0),(.068,.05),(.055,.12),(.058,.125),(0,.125)],(0,.052,.03),M('plain','3a2417',gloss=1),12)
@_t
def jars(s):
    for i,(r,hh,c) in enumerate(((.055,.20,'d9b98a'),(.050,.16,'8a5a3a'),(.045,.12,'e6dcc4'))): x=-.12+i*.115; s.lathe([(0,0),(r,0),(r,hh*.8),(0,hh*.8)],(x,0,0),M('plain',c,gloss=.8),10); s.lathe([(r*.9,hh*.8),(r*.95,hh*.82),(r*.95,hh),(0,hh)],(x,0,0),M('wood','a37a50'),10)
@_t
def board(s): s.box((.34,.018,.23),(0,.009,0),M('wood','c9a06c'),.006); s.box((.16,.07,.09),(-.03,.053,0),M('plain','c98a42'),.03); [s.box((.012,.07,.085),(.075+i*.018,.050,0),M('plain','e0b878'),.004) for i in range(2)]
@_t
def bottles(s): [(s.lathe([(0,0),(.032,0),(.032,.13),(.012,.19),(.012,.23),(0,.23)],(x,0,z),M('plain',c,gloss=.9),9)) for x,z,c in ((-.09,0,'3f5a2e'),(0,.03,'c9a83a'),(.09,-.02,'5a2a20'))]
@_t
def paper(s): s.cyl(.075,.012,(0,0,0),M('wood','a37a50'),12); s.cyl(.010,.30,(0,0,0),M('wood','a37a50'),6); s.lathe([(.02,.015),(.058,.015),(.058,.26),(.02,.26)],(0,0,0),WHITE,12)
def mug(s,x,y,z,c='4d6f86'): s.lathe([(0,0),(.036,0),(.038,.085),(.032,.085),(.030,.01),(0,.01)],(x,y,z),M('plain',c,gloss=.5),10)
def set_table(s,w,d,k):
    """what's on a dining table, part of the table"""
    if k%3==0: s.lathe([(0,0),(.05,0),(.075,.08),(.04,.17),(.05,.21),(.04,.21),(.03,.17),(0,.15)],(0,.75,0),M('plain','8fa9b8',gloss=.6),12); g=np.random.default_rng(k); [s.card((g.uniform(-.09,.09),1.05+g.uniform(-.05,.08),g.uniform(-.09,.09)),.20,g.random()*6.3,g.uniform(-.5,.5),M('plain','d2ebb8'),.1,(0,.9,0)) for _ in range(6)]; [s.ball(.028,(g.uniform(-.11,.11),1.10+g.uniform(-.03,.08),g.uniform(-.11,.11)),M('plain',['e8564a','f2c14a','f4f0e6'][i%3]),4,2) for i in range(7)]
    elif k%3==1:
        with s.at(0,.75,0): fruit(s)
    for sg in (-1,1): x=(-1 if k%2 else 1)*sg*w*.24; plate(s,x,.752,sg*(d/2-.20),(k+sg)%3); mug(s,x+.18,.75,sg*(d/2-.26),CLOTH[(k+sg)%5]); s.box((.016,.004,.17),(x-.15,.753,sg*(d/2-.20)),CHROME,0)
# ================================================================= inside
def rooms_(h): return h.s.into(h.n+'_in')      # what can be seen through a window from far away. Everything else here is only drawn from close up
def inside(h):
    s,p=h.s,h.p; seed=h.i; g=np.random.default_rng(7000+seed)
    for floor in ((0,1) if p['up'] else (0,)):
        rooms=p['up'] if floor else p['rooms']; furn=p['upfurn'] if floor else p['furn']; y=(F,F2)[floor]
        for i,room in enumerate(rooms):
            x0,z0,x1,z1,k=room; S=sides(h,floor,i); mine=[it for it in furn if rect(x0,z0,x1,z1).contains(Point(it[1],it[2]))]; cx,cz=(x0+x1)/2,(z0+z1)/2
            # skirting boards, light switches, outlets
            for q in S:
                doors=sorted([(t-o['w']/2-.09,t+o['w']/2+.09) for t,o in q.holes() if o['y']<.1]); t=.0
                for a,b in doors+[(q.L,q.L)]:
                    if a-t>.10 and k!='garage':
                        for u,v in split(q,t,a): px,pz=q.at((u+v)/2,.008); s.box((v-u,.11,.016),(px,y+.055,pz),TRIM,.005,q.yaw)
                    t=max(t,b)
                for t,o in q.holes():
                    if o['y']<.1 and o['kind']=='door' and k not in('garage','shop','stock'):
                        for u in (t+o['w']/2+.28,t-o['w']/2-.28):
                            if any(a<=u-.05 and u+.05<=b for a,b in q.free(1.0,1.25,.12,.10)): fix(s,q,u,y,switch); break
                fr=q.free(.2,.45,.2,.30)
                if fr and fr[0][1]-fr[0][0]>1.2 and k not in('bath','garage','shop','stock'): fix(s,q,fr[0][0]+.35,y,outlet)
            if k=='hall' and floor==0:
                for q in sorted(S,key=lambda q:q.L):
                    fr=[(a,b) for a,b in q.free(.0,1.9,.18,.35) if b-a>1.25]
                    if fr:
                        a,b=fr[0]; L=min(b-a-.15,1.3); fix(s,q,(a+b)/2,y,lambda s,L=L: (coats(s,L,seed),s.box((L,.04,.30),(0,.10,.17),WDD,.006),[s.box((.03,.10,.28),(xx*(L/2-.05),.05,.17),WDD,.004) for xx in (-1,1)]),L+.2,0,2.05); fix(s,q,(a+b)/2,y+.12,lambda s:[shoes_at(s,seed)]); break
            # pictures: on the biggest free walls
            if k in('living','hall','bed','study','dining','foyer'):
                walls=sorted([(b-a,j,a,b) for j,q in enumerate(S) for a,b in q.free(1.15,2.05,.25)[:2]],reverse=True)
                for n,(L,j,a,b) in enumerate(walls[:{'living':3,'hall':3,'bed':2}.get(k,2)]):
                    if L<.75: break
                    nm=ART[(seed*3+i*2+n+floor)%len(ART)]; sh=s.sheet[nm]; w=min(L-.30,1.15 if nm.startswith('art') else .62); w=min(w,.80*sh[2]/sh[3]) ; fix(s,S[j],(a+b)/2,y,lambda s,nm=nm,w=w,c=['2b2622','6b4a30','e4ddd0'][(seed+n)%3]: picture(s,nm,w,c),w+.2,1.1,2.05)
            if k in('hall','living') and floor==0 or k=='hall':
                with s.at(cx+.7,y+H,cz+.5): smoke(s)
            if k=='living':
                for it in mine:
                    if it[0]=='coffee':
                        with s.at(it[1],y+.006,it[2],it[3]): rug(s,2.5,1.75)
                    if it[0]=='sofa':
                        a=math.radians(it[3])
                        for lx in ((1.32,-1.32) if seed%2 else (-1.32,1.32)):
                            with rooms_(h): lit=put(h,floor,room,it[1]+lx*math.cos(a)-.12*math.sin(a),it[2]-lx*math.sin(a)-.12*math.cos(a),it[3],.34,.34,1.7,'floor_lamp',unlit,1.42,['f3e3c0','e9d3b0','dfe3e0'][seed%3])
                            if lit: break
                with rooms_(h): corners(h,floor,room,'plant',lambda s: plant(s,1.15,['b8613f','4d6f86','e4ddd0'][seed%3]),.40,g)
            if k=='hall' and floor==0:
                for o in h.holes:
                    if o['floor']==0 and o['kind']=='door' and o['style']=='front' and rect(x0-.1,z0-.1,x1+.1,z1+.1).contains(Point(*o['p'])):
                        n=np.array(o['n']); c=np.array(o['p'])+n*1.55
                        with s.at(c[0],y+.004,c[1],math.degrees(math.atan2(n[0],n[1]))): rug(s,1.0,1.9)
            if k=='bed':
                for it in mine:
                    if it[0]!='bed': continue
                    a=math.radians(it[3]); w2l=lambda lx,lz: (it[1]+lx*math.cos(a)+lz*math.sin(a),it[2]-lx*math.sin(a)+lz*math.cos(a)); done=0
                    for lx in (1.08,-1.08):
                        px,pz=w2l(lx,-.80); done+=put(h,floor,room,px,pz,it[3],.48,.42,.95,'nightstand',bedside,seed+i+int(lx>0))
                    for lx in (1.35,-1.35):
                        px,pz=w2l(lx,.30); r=affinity.translate(affinity.rotate(rect(-.55,-.85,.55,.85),-it[3],origin=(0,0)),px,pz)
                        if rect(x0+.1,z0+.1,x1-.1,z1-.1).contains(r):
                            with s.at(px,y+.006,pz,it[3]): rug(s,1.05,1.65)
                            break
                corners(h,floor,room,'bin_',lambda s: basket(s),.42,g)
            if k=='study':
                for it in mine:
                    if it[0]=='desk': a=math.radians(it[3]); put(h,floor,room,it[1]+.62*math.sin(a),it[2]+.62*math.cos(a),it[3]+180+g.uniform(-25,25),.5,.5,1.0,'office_chair',lambda s: office_chair(s,['2e3338','6a3a2e','3f5a4a'][seed%3]))
                with s.at(cx,y+.006,cz): rug(s,min(2.3,x1-x0-.9),min(1.6,z1-z0-1.0)) if min(x1-x0,z1-z0)>2.2 else None
                with rooms_(h): corners(h,floor,room,'plant',lambda s: plant(s,.95,'8a4b3a'),.38,g)
            if k=='kitchen': kitchen_(h,floor,room,S,mine,y,seed)
            if k=='dining':
                with s.at(cx,y+H,cz+.6): smoke(s)
                with rooms_(h): corners(h,floor,room,'plant',lambda s: plant(s,1.0,'e4ddd0'),.40,g)
            if k=='shop':
                with rooms_(h): shop_walls(h,floor,room,S,y)
            if k=='bath':
                for it in mine:
                    a=math.radians(it[3]); at=lambda lx,lz: (it[1]+lx*math.cos(a)+lz*math.sin(a),it[2]-lx*math.sin(a)+lz*math.cos(a))
                    if it[0]=='tub':
                        n=1 if rect(x0,z0,x1,z1).contains(Point(*at(.9,0))) else -1; px,pz=at(.36*n,0)
                        with s.at(px,y,pz,it[3]+90): shower(s,1.60,seed)
                        px,pz=at(.75*n,.1)
                        with s.at(px,y,pz,it[3]): s.box((.52,.022,.80),(0,.012,0),FAB(TOWEL[(seed+1)%4]),.008)
                for j,(what,y0,y1,need) in enumerate(((lambda s: towel(s,seed),.75,1.4,.75),(roll,.6,.85,.3))):
                    for q in sorted(S,key=lambda q:-q.L):
                        fr=[(a,b) for a,b in q.free(y0,y1,.12,.35) if b-a>need]
                        if fr: fix(s,q,(fr[0][0]+fr[0][1])/2 if j==0 else fr[0][0]+.2,y,what); break
            if k in('garage','stock'):
                n=0
                for q in S:
                    for a,b in q.free(.0,1.4,.35,.8):
                        if b-a>1.35 and n<3: px,pz=q.at(a+.75,.42); n+=put(h,floor,room,px,pz,q.yaw,1.25,.62,1.0,'boxes',boxes,seed+n)
                car=[it for it in mine if it[0]=='car']
                for it in car: s.quad([(it[1]-.5,y+.012,it[2]+.9),(it[1]+.4,y+.012,it[2]+1.1),(it[1]+.5,y+.012,it[2]+.2),(it[1]-.4,y+.012,it[2]+.1)],M('plain','2a2725',gloss=.5))
                for o in h.holes:
                    if o['floor']==0 and o['kind']=='open' and o['w']>3 and rect(x0-.1,z0-.1,x1+.1,z1+.1).contains(Point(*o['p'])):
                        n_=np.array(o['n']); e_=np.array(o['e']); yw=math.degrees(math.atan2(n_[0],n_[1])); c=np.array(o['p'])+n_*1.45
                        with rooms_(h), s.at(c[0],y+2.46,c[1],yw): [s.box((o['w']-.06,.045,.50),(0,.02,-.94+i_*.52),M('paint','ece6d8'),.008) for i_ in range(5)]; [s.tube([(x_*(o['w']/2+.02),-.05,-1.35),(x_*(o['w']/2+.02),-.05,1.75)],.022,STEEL,6) for x_ in (-1,1)]
def shoes_at(s,k):
    with s.at(0,0,.17): shoes(s,k)
def split(q,a,b):
    """a stretch of wall, cut where it goes from an outside wall to an inside one"""
    out=[]; t=a; n=max(1,int((b-a)/.25)); was=q.thick(a+.02); last=a
    for i in range(1,n+1):
        u=a+(b-a)*i/n; now=q.thick(min(u,b-.02))
        if now!=was: out.append((last,u-(b-a)/n)); last=u-(b-a)/n; was=now
    out.append((last,b)); return [(u,v) for u,v in out if v-u>.05]
def fix(s,q,t,y,f,w=0,lo=0,hi=0):
    """on a wall. w, lo, hi: how much room it takes there"""
    x,z=q.at(t); w and q.h.hung.append((q.floor,q.a[0],q.a[1],t-w/2,t+w/2,lo,hi))
    with s.at(x,y,z,q.yaw): f(s)
def corners(h,floor,room,kind,f,r,g):
    x0,z0,x1,z1,k=room; c=[(x0+r,z0+r),(x1-r,z0+r),(x0+r,z1-r),(x1-r,z1-r)]
    for j in g.permutation(4):
        if put(h,floor,room,*c[j],0,.36,.36,1.0,kind,lambda s: f(s)): return True
    return False
def kitchen_(h,floor,room,S,mine,y,seed):
    s=h.s; c=h.look.get('cab','f0ebe0'); n=0
    for j,it in enumerate(mine):
        if it[0] not in('cab','cabsink','stove','fridge'): continue
        a=math.radians(it[3]); back=np.array([-math.sin(a),-math.cos(a)]); q=max(S,key=lambda q:-(q.n@back)); t=(np.array(it[1:3])-q.a)@q.e; near=((np.array(it[1:3])-q.a)@q.n)<.8
        if not near: continue
        w=.8 if it[0]!='stove' else .62; hidden=any(abs(t-u)<o['w']/2+w/2-.02 and o['y']<2.2 and o['y']+o['h']>1.4 for u,o in q.holes()); low=any(abs(t-u)<o['w']/2+w/2-.02 and o['y']<1.4 for u,o in q.holes())
        with s.at(it[1],y,it[2],it[3]):
            if it[0]!='fridge' and not low: s.box((w,.50,.012),(0,1.17,-.315),M('subway_tile'),0)
            if not hidden:
              with rooms_(h):
                if it[0]=='stove': s.box((.62,.13,.50),(0,1.66,-.06),STEEL,.012); s.poly([(-.31,0),(.31,0),(.13,.26),(-.13,.26)],.26,STEEL,(0,1.72,-.18)); s.box((.24,H-1.98,.22),(0,(H+1.98)/2,-.18),STEEL,.008)
                elif it[0]=='fridge': s.box((.76,.42,.40),(0,2.06,-.13),M('paint',c),.006); [s.box((.36,.38,.018),(x*.185,2.06,.078),M('paint',c),.006) for x in (-1,1)]
                else:
                    with s.at(0,0,-.145): wall_cabinet(s,.79,c,1.45,.72,.33)
            if it[0]=='cab':
                with s.at((n%3-1)*.10,.905,-.10,(n*37)%40-20): ON_TOP[(seed*2+n*3)%len(ON_TOP)](s)
                n+=1
            if it[0]=='cabsink': s.lathe([(0,0),(.028,0),(.028,.12),(.012,.15),(.012,.18),(0,.18)],(.30,.90,-.18),M('plain','4aa06a',gloss=.7),8); s.box((.09,.035,.06),(-.30,.918,-.16),M('plain','e8c93a'),.008)
# ================================================================= outside
YARD=lambda h,x,z: h.s.into(h.n)      # which chunk things in the yard go into. The map sets this
SIDE={(0,1):'front',(0,-1):'back',(1,0):'right',(-1,0):'left'}
class Out:
    """an outside wall, seen from outside: a = where it begins, e = along it, to the right; n = away from the house"""
    def __init__(q,h,w): (ax,az),(bx,bz),e,ins,floor=w; q.h,q.floor=h,floor; q.a=np.array([bx,bz]); q.e=-np.array(e); q.n=-np.array(ins); q.L=math.dist((ax,az),(bx,bz)); q.yaw=math.degrees(math.atan2(q.n[0],q.n[1])); q.side=SIDE[(round(q.n[0]),round(q.n[1]))]
    def at(q,t,out=0.0): p=q.a+q.e*t+q.n*(TW/2+out); return p[0],p[1]
    holes=Side.holes
    def free(q,y0,y1,margin=.2,ends=.2,deep=0):
        cut=[(t-o['w']/2-margin,t+o['w']/2+margin) for t,o in q.holes() if o['y']<y1 and o['y']+o['h']>y0]
        if deep and q.floor==0:
            p=q.h.p; no=[rect(*a) for a in p['porch']]+[LineString([(x,z),(x-math.sin(math.radians(yaw))*run,z-math.cos(math.radians(yaw))*run)]).buffer(w/2+.1,cap_style=2) for x,z,w,run,yaw in p['ext']]+([Point(*p['spiral']).buffer(1.5)] if 'spiral' in p else [])+q.h.busy
            for g in no:
                c=[np.array(v)-q.a for v in g.exterior.coords]; dn=[v@q.n for v in c]; de=[v@q.e for v in c]
                if min(dn)<deep+TW/2 and max(dn)>.05: cut.append((min(de)-.08,max(de)+.08))
        out=[(ends,q.L-ends)]
        for u,v in cut: out=[z for f0,f1 in out for z in ((f0,min(f1,u)),(max(f0,v),f1)) if z[1]-z[0]>.05]
        return sorted(out,key=lambda z:z[0]-z[1])
def digits(s,n,h,m,c):
    D={'0':'111101101101111','1':'010110010010111','2':'111001111100111','3':'111001111001111','4':'101101111001001','5':'111100111001111','6':'111100111101111','7':'111001001001001','8':'111101111101111','9':'111101111001111'}; q=h/5; w=len(n)*4*q-q
    with s.at(*c):
        for k,ch in enumerate(n):
            for r in range(5):
                for i in range(3):
                    if D[ch][r*3+i]=='1': x0=-w/2+(k*4+i)*q; y=h/2-r*q; s.quad([(x0,y-q,0),(x0+q,y-q,0),(x0+q,y,0),(x0,y,0)],m)
def lantern(s): s.box((.10,.16,.02),(0,0,.01),BLACK,.004); s.tube([(0,.04,.01),(0,.07,.08),(0,.02,.12)],.010,BLACK,5); s.box((.11,.17,.11),(0,-.08,.12),M('plain','ffe9bd',glow=.45),.01); [s.box((.012,.18,.012),(x*.055,-.08,.12+z*.055),BLACK,0) for x in (-1,1) for z in (-1,1)]; s.lathe([(.095,0),(.02,.06),(0,.075)],(0,.01,.12),BLACK,4,False,yaw=45)
def flowers(s,L,k=0,d=.55):
    """a bed along a wall, z = away from it"""
    g=np.random.default_rng(k); s.box((L,.07,d),(0,.03,d/2),M('dirt','7d6248'),.02); n=max(2,int(L/.42)); [s.box((L/n-.015,.11,.09),(-L/2+L*(i+.5)/n,.05,d+.03),M('concrete',['b5ada0','a59d90','c2baac'][(i*5)%3]),.02) for i in range(n)]
    for i in range(int(L*2.1)):
        x=-L/2+.22+(L-.44)*(i+.5)/int(L*2.1); z=g.uniform(.16,d-.12); hh=g.uniform(.22,.42); [s.card((x+g.uniform(-.12,.12),.07+hh*.55,z+g.uniform(-.08,.08)),g.uniform(.28,.44),g.random()*6.3,g.uniform(-.5,.5),M('plain','cfe6b4').but(tint=lin(hexc('cfe6b4'))*g.uniform(.7,1.0)),.25,(x,-.1,z),g.random()*3) for _ in range(3)]
        c=['e8564a','f2c14a','f4f0e6','c86ab0','e88a3a','8a7fd0'][int(g.integers(6))]; [s.ball(.030,(x+g.uniform(-.17,.17),.10+hh*g.uniform(.8,1.1),z+g.uniform(-.12,.12)),M('plain',c),4,2) for _ in range(4)]
def window_box(s,w,k=0):
    g=np.random.default_rng(k); s.box((w,.17,.19),(0,-.16,.115),M('wood','8a6a48') if k%2 else M('paint','f0ebe0'),.01); s.box((w-.05,.012,.15),(0,-.078,.115),M('dirt'),0); [s.card((g.uniform(-w/2+.1,w/2-.1),.0,.12+g.uniform(-.04,.05)),g.uniform(.22,.30),g.random()*6.3,g.uniform(-.4,.4),M('plain','cfe6b4'),.2,(0,-.3,.1),g.random()*3) for _ in range(int(w*8))]; c=['e8564a','c86ab0','f2c14a','f4f0e6'][k%4]; [s.ball(.026,(g.uniform(-w/2+.07,w/2-.07),.04+g.uniform(-.05,.06),.12+g.uniform(-.06,.09)),M('plain',c),4,2) for _ in range(int(w*13))]
def ac(s):
    """an air conditioner on a slab"""
    s.box((1.1,.08,1.0),(0,.04,0),M('concrete','c4beb2'),0,faces='xXYzZ'); m=M('metal','d5d6d2'); s.box((.95,.70,.85),(0,.43,0),m,.015); [s.box((.90,.02,.01),(0,.18+i*.075,.43),M('plain','6d7276'),0,faces='YZ') for i in range(8)]
    s.lathe([(.32,0),(.32,.03),(.27,.03),(.27,.012),(0,.012)],(0,.78,0),M('metal','3d4246'),14); [s.box((.62,.008,.012),(0,.815,0),STEEL,0,yaw=a,faces='xXY') for a in (0,45,90,135)]; s.solid((0,.40,0),(.95,.8,.85),surf='metal')
def meter_box(s): s.box((.30,.42,.11),(0,1.35,.055),M('metal','a9afb2'),.012); s.lathe([(0,0),(.085,0),(.085,.05),(.06,.075),(0,.08)],(0,1.40,.11),M('plain','cfd8da',gloss=1),12,pitch=90); s.tube([(0,1.14,.05),(0,.05,.05)],.020,M('metal','8f979b'),6); s.tube([(0,1.56,.05),(0,2.9,.05)],.020,M('metal','8f979b'),6)
def hose(s): s.box((.10,.30,.05),(0,.80,.025),IRON,.006); [s.lathe([(.14,-.018),(.17,-.018),(.18,0),(.17,.018),(.14,.018)],(0,.80,.07+.036*i),M('plain','3f7a45',gloss=.4),14,pitch=90) for i in range(3)]; s.tube([(.17,.80,.10),(.19,.40,.12),(.10,.06,.22),(.32,.04,.40)],.013,M('plain','3f7a45',gloss=.4),6); s.tube([(-.28,.45,0),(-.28,.45,.08)],.014,M('metal','b08a3a'),6); s.lathe([(0,0),(.035,0),(.035,.015),(0,.015)],(-.28,.47,.06),M('plain','c23a2a'),8)
def dryer(s): s.box((.17,.17,.03),(0,.55,.015),WHITE,.006); [s.box((.14,.035,.03),(0,.50+i*.045,.035),WHITE,.004,pitch=25) for i in range(3)]
def shutter(s,hh,c,w=.34,near=None):
    """near: where the slats go. They are only drawn from close up"""
    m=M('paint',c); s.box((w-.08,hh+.02,.018),(0,hh/2,.009),m.but(tint=m.tint*.62),0,faces='Z'); [s.box((.045,hh+.06,.036),(x*(w/2-.022),hh/2,.018),m,0,faces='xXyYZ',cell=2.2) for x in (-1,1)]; [s.box((w-.09,.05,.036),(0,y,.018),m,0,faces='yYZ') for y in (.0,hh*.5,hh)]; n=int(hh/.085)
    with s.into(near or s.chunk): [s.box((w-.09,.045,.010),(0,.05+(hh-.08)*(i+.5)/n,.024),m,0,pitch=28,faces='YZ') for i in range(n)]
def outside(h):
    s,p=h.s,h.p; seed=h.i; W=[Out(h,w) for w in h.outer]; C=M('concrete','b7b0a4'); up=area(p,True) if p['up'] else None; decks=[rect(*d['r']) for d in p['decks']]; col=h.look['door']; h.busy=[]
    for q in W:
        if q.floor==0: px,pz=q.at(q.L/2,.02); s.box((q.L+.28,.19,.05),(px,.085,pz),C,.012,q.yaw)
        # shutters and window boxes on the windows that face the street
        if q.side=='front' or (q.floor==1 and q.side=='back' and seed%2):
            for t,o in q.holes():
                if o['kind']!='window' or o['h']<1 or o.get('what')=='boards': continue
                room=[u for u in (-1,1) if .02<t+u*(o['w']/2+.47) and t+u*(o['w']/2+.47)<q.L-.02 and all(o2 is o or abs(t+u*(o['w']/2+.28)-t2)>o2['w']/2+.26 for t2,o2 in q.holes())]
                if len(room)==2 and seed%5!=2:
                    for u in room:
                        px,pz=q.at(t+u*(o['w']/2+.27))
                        with s.at(px,(F,F2)[q.floor]+o['y'],pz,q.yaw): shutter(s,o['h'],col,near=h.n+'_near')
                if q.floor==0 and seed%3!=1 and q.side=='front':
                    px,pz=q.at(t,.03)
                    with near_(h), s.at(px,F+o['y'],pz,q.yaw): window_box(s,o['w']+.1,seed+int(t*3))
        for t,o in q.holes():
            y_=(F,F2)[q.floor]+o['y']
            if o.get('what')=='boards':
                px,pz=q.at(t)
                with s.at(px,y_,pz,q.yaw), s.thing('fence'): war.boards_over(s,o['w'],o['h'],seed*20+int(t*5))
            if o.get('what')=='gone' and (seed+int(t*3))%3:      # it has burned in there
                px,pz=q.at(t,.12); s.soot.append(dict(p=(lambda v:(v[0],v[1],v[2]))([float(z_) for z_ in s.tp((px,y_+o['h']*.80,pz))]),r=1.05,a=.93,up=1.9,n=tuple(s.tn(np.array([[q.n[0],0,q.n[1]]]))[0])))
        if h.look.get('war'):      # and bullet holes, most of them around the windows
            g_=np.random.default_rng(3300+seed*9+int(q.L*7)+q.floor)
            for _ in range(int(g_.integers(1,3+int(q.L>8)))):
                t=float(g_.uniform(.9,q.L-.9)) if q.L>2 else q.L/2; w_,hh=g_.uniform(.8,2.0),g_.uniform(.7,1.4); y_=(F,F2)[q.floor]+g_.uniform(.9,1.9)
                if any(a_<t+w_/2 and b_>t-w_/2 for a_,b_ in [(t2-o2['w']/2-.10,t2+o2['w']/2+.10) for t2,o2 in q.holes()]): t,w_=next((((a_+b_)/2,min(1.3,(b_-a_)*.8)) for a_,b_ in q.free(.8,2.0,.12,.2) if b_-a_>.6),(None,0))
                if t is None: continue
                px,pz=q.at(t)
                with near_(h), s.at(px,y_,pz,q.yaw): war.shots(s,w_,hh,int(g_.integers(5,13)),seed*30+int(t*9),'c9b49a' if h.look.get('surf')!='concrete' else 'c4b8a8')
        for t,o in q.holes():
            if o['kind']=='door' and o['style']=='front' and q.floor==0:
                for u in (-1,1):
                    v=t+u*(o['w']/2+.36)
                    if any(a<=v-.08 and v+.08<=b for a,b in q.free(1.7,2.2,.12,.05)):
                        px,pz=q.at(v)
                        with near_(h), s.at(px,F+1.98,pz,q.yaw): lantern(s)
                        break
                px,pz=q.at(t); n=str(100+((h.i*14+6)%89)*2)
                with near_(h), s.at(px,F+2.34,pz,q.yaw): s.box((.34,.17,.015),(0,0,.045),M('plain','23282d'),.004); digits(s,n,.105,M('plain','f1e9d2'),(0,0,.054))
                px,pz=q.at(t,.42); on=any(rect(*r).buffer(.05).contains(Point(px,pz)) for r in p['porch']); top=F if on else .115
                if not on: qx,qz=q.at(t,.36); s.box((o['w']+.35,.115,.72),(qx,.0575,qz),C,.02,q.yaw); s.solid((qx,.0575,qz),(o['w']+.35,.115,.72),q.yaw)
                with near_(h): s.box((.86,.016,.52),(px,top+.008,pz),FAB('5d4630'),.004,q.yaw); s.box((.74,.004,.40),(px,top+.018,pz),FAB('7a6146'),0,q.yaw)
    # along the walls: machines at the sides and the back, flowers in front
    todo=[('ac',1.25,1.05),('meter',.5,.16),('bins',1.45,.80),('hose',.9,.30),('dryer',.35,.10)]
    for q in sorted([q for q in W if q.floor==0 and q.side!='front'],key=lambda q:(q.side=='back',-q.L)):
        for a,b in q.free(0,1.9,.25,.35,1.1):
            t=a
            while todo and b-t>todo[0][1]+.1:
                what,w,d=todo.pop(0); px,pz=q.at(t+w/2,{'ac':.62,'bins':.42}.get(what,.0)); t+=w+.15
                with s.at(px,0,pz,q.yaw):
                    if what=='ac':
                        with YARD(h,px,pz), s.thing('ac_unit'): ac(s)
                    elif what=='bins':
                        for j,c in enumerate(('3a4a40','2f5f86')):
                            with YARD(h,px,pz), s.at(-.34+j*.68,0,0,(seed*7+j*9)%11-5), s.thing('trash_can'): wheelie(s,c)
                    else:
                        with near_(h): dict(meter=meter_box,hose=hose,dryer=dryer)[what](s)
                h.busy.append(affinity.translate(affinity.rotate(rect(-w/2,-d/2,w/2,d/2),-q.yaw,origin=(0,0)),*q.at(t-w/2-.15,d/2)))
    for q in W:
        if q.floor==0 and (q.side=='front' or (q.side in('left','right') and seed%2)):
            for a,b in q.free(0,.5,.35,.30,.75):
                if b-a>1.0:
                    px,pz=q.at((a+b)/2,.03)
                    with near_(h), s.at(px,0,pz,q.yaw): flowers(s,b-a,seed*7+int(a*5))
    # a roof over the front steps, where no balcony is above
    for x0,z0,x1,z1 in p['porch']:
        g=rect(x0,z0,x1,z1)
        if any(d.intersection(g).area>.2 for d in decks): continue
        door=[q for q in W if q.floor==0 and q.side=='front' and abs(q.a[1]-z0)<.05 and any(o['kind']=='door' and x0-.1<q.at(t)[0]<x1+.1 for t,o in q.holes())]
        if not door: continue
        w,d=x1-x0,z1-z0; cx=(x0+x1)/2; y=F+2.62; an=math.atan2(.34,d+.30); L=math.hypot(d+.42,.34); m=M('shingles',h.look['roof'])
        for x in (x0+.12,x1-.12): s.box((.13,y-F-.10,.13),(x,(y+F-.10)/2,z1-.14),TRIM,.012,solid='wood'); s.box((.19,.10,.19),(x,F+.05,z1-.14),TRIM,.008); s.box((.19,.08,.19),(x,y-.16,z1-.14),TRIM,.008)
        s.box((w-.02,.16,.11),(cx,y-.10,z1-.14),TRIM,.01); zc=z0+TW/2+(d+.18)/2; s.box((w+.36,.05,L),(cx,y+.19,zc),m,.006,pitch=math.degrees(an),solid='wood'); s.box((w+.36,.03,L-.02),(cx,y+.150,zc),TRIM,.004,pitch=math.degrees(an)); s.box((w+.38,.13,.03),(cx,y+.03,zc+math.cos(an)*L/2),TRIM,.006)
        for x in (x0-.16,x1+.16): s.poly([(-(d+.20)/2,-.02),((d+.20)/2,-.02),(-(d+.20)/2,.36)],.03,h.look.get('gable') or h.look['out'],(x+(.10 if x<cx else -.10),y,zc),yaw=-90)
    for x0,z0,x1,z1,axis,floor,rise in p['roofs']: roof_things(h,x0,z0,x1,z1,axis,floor,rise,up if floor else area(p),decks)
def store_front(h):
    """what makes the corner store one: its name, striped awnings, and what stands in front of it"""
    s,p=h.s,h.p; front=area(p).bounds[3]+TW/2; C=['b5342b','2f6f9f'][h.team or 0]; W=M('paint','f3ead8')
    w=5.2; hh=w*94/400; y=2.64+hh/2
    s.box((w+.22,hh+.20,.12),(0,y,front+.06),M('wood','4a3a2c'),.02); s.sign('mill_market',w,(0,y,front+.125))
    with near_(h):
        for x in (-1.7,0,1.7): s.tube([(x,y+hh/2+.10,front+.05),(x,y+hh/2+.34,front+.22),(x,y+hh/2+.30,front+.52)],.014,BLACK,5); s.lathe([(.10,-.07),(.05,.0),(.018,.03)],(x,y+hh/2+.27,front+.54),BLACK,9)
    s.box((20.5,.16,.10),(0,3.03,front+.05),W,.01) if False else None
    for x,ww in p['win']['front']:
        x0,x1=x-ww/2-.10,x+ww/2+.10; awning(s,(x0+x1)/2,2.70,front+.01,x1-x0,1.0,.36,C,'f3ead8')
    for q in [d for d in p['doors'] if d[3]=='S' and abs(d[1]-area(p).bounds[3])<.1]:
        with near_(h): s.box((1.9,.02,1.1),(q[0],.016,front+.75),FAB('3f4448'),0,faces='xXYzZ'); s.sign('hours',.34,(q[0]+1.24,1.62,front+.012)); s.sign('open',.42,(q[0]-1.24,1.95,front+.02),glow=.5,back=BLACK)
    yard_=lambda x,z,kind,f: _at(h,x,z,0 if kind!='chair' else 180,kind,f)
    yard_(-1.6,front+.55,'bench',lambda s: bench(s,1.7)); yard_(1.35,front+.55,'news_box',lambda s: news_box(s,'c9a02e')); yard_(1.95,front+.55,'news_box',lambda s: news_box(s,'3f6f9f')); yard_(2.75,front+.50,'trash_can',trash_can)
    yard_(9.35,front+.52,'vending',lambda s: vending(s,'2f6f9f' if h.team==0 else 'b5262a')); yard_(8.2,front+.52,'crate',lambda s: crate(s,.55)); yard_(-9.1,front+.70,'produce',lambda s: produce(s,1.5,h.i))
def _at(h,x,z,yaw,kind,f):
    s=h.s
    with YARD(h,x,z), s.at(x,0,z,yaw), s.thing(kind): f(s)
def shop_walls(h,floor,room,S,y):
    """the sales room of the corner store: signs over the shelves, a stand with fruit, boxes"""
    s=h.s; names_=['fresh','dairy','snacks']; n=0
    for L,j,a,b in sorted([(b-a,j,a,b) for j,q in enumerate(S) for a,b in q.free(2.05,2.6,.2)[:2]],reverse=True):
        for t in ([a+L*.25,a+L*.75] if L>9 else [(a+b)/2]):
            if L>2.4 and n<5: w=min(L-.4,2.3); fix(s,S[j],t,y,lambda s,nm=names_[n%3],w=w: (s.box((w+.10,w*90/420+.08,.03),(0,2.34,.015),M('wood','4a3a2c'),.006),s.sign(nm,w,(0,2.34,.034))),w+.2,2.05,2.6); n+=1
    k=0
    for q in S:
        for a,b in q.free(0,1.5,.35,.9):
            t=a+1.1
            while t<b-1.0 and k<4:
                x,z=q.at(t,.55); f=(lambda s,k=k: produce(s,1.6,k)) if k%2==0 else (lambda s,k=k: boxes(s,k)); k+=put(h,floor,room,x,z,q.yaw,1.65 if k%2==0 else 1.2,1.0 if k%2==0 else .7,.9,'produce' if k%2==0 else 'boxes',f); t+=2.6
def roof_things(h,x0,z0,x1,z1,axis,floor,rise,mine,decks):
    """gutters with downpipes, a chimney and vents"""
    s,p=h.s,h.p; W,D=(x1-x0,z1-z0) if axis=='x' else (z1-z0,x1-x0); ov=.5; y=(RY,RY2)[floor]; drop=ov*rise/(D/2); q=D/2+ov; e=W/2+ov-.12; ground=area(p); cx,cz=(x0+x1)/2,(z0+z1)/2; T=TRIM
    turn=lambda x,z: (cx+x,cz+z) if axis=='x' else (cx+z,cz-x)
    with s.at(cx,0,cz,0 if axis=='x' else 90):
        for sg in (-1,1):
          with near_(h):
            gy=y-drop+.02; s.box((2*e,.018,.12),(0,gy-.06,sg*(q+.075)),T,0); s.box((2*e,.11,.014),(0,gy-.01,sg*(q+.135)),T,0); [s.box((.014,.10,.12),(x*e,gy-.015,sg*(q+.075)),T,0) for x in (-1,1)]
            for x in (-W/2+.10,W/2-.10):
                gx,gz=turn(x,sg*(D/2+TW/2+.06)); bottom=.12
                if ground.buffer(.02).contains(Point(gx,gz)) or any(d.buffer(.1).contains(Point(gx,gz)) for d in decks) or any(rect(*a).buffer(.05).contains(Point(gx,gz)) for a in p['porch']): continue
                m=T.but(tint=T.tint*.93); s.tube([(x,gy-.06,sg*(q+.07)),(x,gy-.16,sg*(q+.04)),(x,gy-.42,sg*(D/2+TW/2+.055)),(x,bottom+.12,sg*(D/2+TW/2+.055)),(x,bottom,sg*(D/2+TW/2+.20))],.036,m,6); [s.box((.10,.03,.09),(x,yy,sg*(D/2+TW/2+.045)),m,0) for yy in np.arange(.9,gy-.6,1.5)]
        if floor==(1 if p['up'] else 0) and W>7:
            x=W*.27*(1 if h.i%2 else -1); z=-D*.14; ry=y+rise*(1-abs(z)/(D/2)); top=y+rise+.62; m=M('brick_red','d8c8bc') if h.i%3 else M('brick_tan'); s.box((.78,top-ry+.6,.62),(x,(top+ry-.6)/2,z),m,.01,solid='concrete'); s.box((.90,.10,.74),(x,top+.02,z),M('concrete','a9a398'),.015); s.box((.92,.02,.76),(x,ry+.32,z),M('metal','8f979b'),0); [s.cyl(.10,.26,(x+u*.19,top+.06,z),M('plain','a35a3c'),10) for u in (-1,1)]
            with near_(h):
              for u,v in ((.02,.30),(-.18,-.34)): vx,vz=u*W,v*D; vy=y+rise*(1-abs(vz)/(D/2)); s.cyl(.055,.42,(vx,vy-.05,vz),M('plain','d8d4ca'),8); s.lathe([(.14,-.03),(.06,.05)],(vx,vy+.05,vz),M('plain','5a5650'),8)
# ================================================================= yards. y = 0 is the lawn
def wheelie(s,c='3a4a40'):
    """a bin on wheels"""
    m=M('plain',c,gloss=.25); s.poly([(-.25,.10),(.25,.10),(.29,.98),(-.29,.98)],.52,m,(0,0,0),yaw=90); s.box((.60,.05,.66),(0,1.01,.0),m.but(tint=m.tint*.85),.015,pitch=-3); s.box((.50,.04,.06),(0,1.0,-.35),m,.01); [s.cyl(.10,.05,(x*.25,.10,-.22),BLACK,10,roll=90) for x in (-1,1)]; s.solid((0,.52,0),(.54,1.04,.58),surf='metal')
def garden_chair(s,c='f1eee6'):
    m=M('plain',c,gloss=.35); s.box((.50,.035,.46),(0,.42,0),m,.012); [s.box((.085,.46,.022),(x*.145,.66,-.245),m,0,pitch=-10,faces='xXzZ') for x in (-1,0,1)]; s.box((.50,.07,.03),(0,.88,-.285),m,0,pitch=-10); [(s.box((.05,.035,.46),(x*.26,.62,-.02),m,0,faces='xXYyZ'),[s.box((.042,.62 if z>0 else .42,.042),(x*.25,.31 if z>0 else .21,z*.20),m,0,faces='xXzZ') for z in (-1,1)]) for x in (-1,1)]; s.solid((0,.23,0),(.50,.46,.50),surf='wood'); s.solid((0,.66,-.25),(.48,.46,.07),surf='wood')
def lounger(s,c='4d86a8'):
    m=M('wood','c9a878'); [s.box((.06,.05,1.9),(x*.31,.30,0),m,0) for x in (-1,1)]; [s.box((.05,.30,.05),(x*.31,.15,z),m,0,faces='xXzZ') for x in (-1,1) for z in (-.8,.8)]; s.box((.58,.09,1.25),(0,.37,.32),FAB(c),.035); s.box((.58,.09,.72),(0,.56,-.60),FAB(c),.035,pitch=34); s.box((.40,.08,.16),(0,.76,-.80),FAB('f0ebe0'),.03,pitch=34); s.solid((0,.22,.2),(.66,.44,1.5),surf='wood'); s.solid((0,.50,-.62),(.62,.30,.62),surf='wood')
def fire_pit(s,k=0):
    """a ring of stones with a few logs, for the evening"""
    g=np.random.default_rng(k); s.lathe([(0,.02),(.40,.05)][::-1],(0,0,0),M('dirt','4a4440'),12,False); [s.box((.25,.25+g.uniform(-.03,.03),.17),(.47*math.cos(a),.12,.47*math.sin(a)),M('concrete',['b5ada0','a59d90','c2baac','8f897e'][i%4]),.02,yaw=90-math.degrees(a)+g.uniform(-5,5)) for i,a in enumerate(np.arange(12)*np.pi/6)]
    [s.tube([(math.cos(a)*.30,.09,math.sin(a)*.30),(-math.cos(a+.3)*.12,.27,-math.sin(a+.3)*.12)],.052,M('bark',c),7) for a,c in ((.3,'8a7560'),(2.4,'4a4038'),(4.5,'7a6650'))]; s.hull([(.56*math.cos(a),y,.56*math.sin(a)) for y in (0,.26) for a in np.arange(8)*np.pi/4],surf='concrete')
def laundry(s,k=0):
    """washing on a line between two posts"""
    g=np.random.default_rng(k); W=3.6
    for x in (-1,1): s.box((.09,2.05,.09),(x*W/2,1.02,0),WDD,.01); s.box((.07,.07,1.1),(x*W/2,1.98,0),WDD,.008); s.solid((x*W/2,1.02,0),(.12,2.05,.12),surf='wood')
    for z in (-.42,.42):
        s.tube([(-W/2,2.0,z),(0,1.93,z),(W/2,2.0,z)],.006,BLACK,4,False); x=-W/2+.22
        while x<W/2-.55:
            w=g.uniform(.45,1.25); w=min(w,W/2-.2-x); h=g.uniform(.9,1.35) if w>.8 else g.uniform(.55,.8); c=FAB(['f1eee6','8fa9b8','d9c7a8','c97a6a','a9b88f','e6d59a'][g.integers(6)]); n=max(2,int(w/.14)); P=[(x+w*i/n,.028*math.sin(i*1.9+k)) for i in range(n+1)]
            for i in range(n):
                (x0,a),(x1,b)=P[i],P[i+1]; s.quad([(x0,1.95-h,z+a*2.2),(x1,1.95-h,z+b*2.2),(x1,1.95,z+a*.0),(x0,1.95,z+b*.0)],c,two=True)
            s.solid((x+w/2,1.95-h/2,z),(w,h,.05),layer=kit.PART,surf='soft'); [s.box((.012,.07,.02),(x+w*q,1.96,z),WD,0) for q in (.08,.92)]; x+=w+g.uniform(.10,.25)
    s.solid((0,1.2,0),(W-.2,1.5,.95),layer=BUSH)
def doghouse(s,c='a8483a'): s.box((1.0,.72,1.15),(0,.42,0),M('siding','d9d2bf'),.015); s.box((1.1,.06,1.25),(0,.05,0),WDD,.008); s.poly([(-.23,0),(.23,0),(.23,.36),(.15,.48),(-.15,.48),(-.23,.36)],.02,M('plain','1c1a18'),(0,.08,.578)); [s.box((.72,.045,1.34),(x*.27,.96,0),M('shingles',c),.008,roll=-x*40) for x in (-1,1)]; s.poly([(-.5,0),(.5,0),(0,.42)],1.13,M('siding','d9d2bf'),(0,.78,0)); s.lathe([(0,0),(.13,0),(.15,.07),(.13,.07),(.11,.02),(0,.02)],(.78,0,.62),M('plain','4d86a8',gloss=.5),12); s.solid((0,.55,0),(1.0,1.10,1.15),surf='wood')
def birdbath(s): m=M('concrete','c9c3b6'); s.lathe([(0,0),(.22,0),(.22,.05),(.12,.10),(.075,.30),(.09,.62),(.16,.70),(.36,.76),(.38,.84),(.35,.84),(.20,.77),(0,.765)],(0,0,0),m,16); s.lathe([(.33,.815),(0,.815)],(0,0,0),M('plain','6fa3ad',gloss=1),16,False); s.solid((0,.40,0),(.34,.80,.34),surf='concrete')
def gnome(s,c='c23a2a'): s.lathe([(0,0),(.09,0),(.10,.12),(.06,.24),(0,.24)],(0,0,0),M('plain','3f6a9a'),10); s.ball(.055,(0,.27,0),M('plain','e2b08a'),10,7); s.lathe([(0,.0),(.055,.06),(.03,.13),(0,.14)],(0,.14,.045),M('plain','f4f0e6'),8); s.lathe([(.07,0),(.05,.08),(0,.20)],(0,.30,0),M('plain',c),10); [s.box((.06,.04,.09),(x*.045,.02,.05),BLACK,.012) for x in (-1,1)]
def barrow(s): m=M('metal','4a7a52',gloss=.3); s.poly([(-.42,.52),(.40,.52),(.26,.24),(-.18,.24)],.52,m,(0,0,0),yaw=90); s.box((.46,.10,.52),(0,.53,.02),M('dirt','7d6248'),.03); [s.tube([(x*.24,.22,.42),(x*.24,.34,-.2),(x*.29,.62,-.86)],.018,WD,6) for x in (-1,1)]; [s.tube([(x*.20,.24,-.22),(x*.22,0,-.30)],.014,IRON,5) for x in (-1,1)]; s.cyl(.18,.08,(.04,.18,.56),BLACK,14,roll=90); s.solid((0,.40,-.05),(.56,.42,1.15),surf='metal')
def toys(s,k=0):
    g=np.random.default_rng(k); s.ball(.13,(.5,.13,.2),M('plain',['c9402f','e3a52c','4d86a8'][k%3],gloss=.5),10,6); s.lathe([(0,0),(.09,0),(.12,.20),(.11,.20),(.08,.02),(0,.02)],(-.35,0,.35),M('plain','e3a52c'),12); s.box((.05,.02,.22),(-.05,.02,.5),M('plain','c9402f'),.006,yaw=30)
    with s.at(-.25,0,-.35,40): s.box((.30,.13,.62),(0,.18,0),M('plain','c9402f',gloss=.4),.04); [s.cyl(.09,.05,(x*.17,.09,z*.20),BLACK,10,roll=90) for x in (-1,1) for z in (-1,1)]; s.tube([(0,.2,.30),(0,.32,.62),(0,.34,.62)],.012,IRON,5)
def hammock(s,c='c98f2e'):
    for x in (-1,1): s.tube([(x*1.75,0,0),(x*1.55,1.25,0)],.05,WDD,8); s.box((.5,.07,.9),(x*1.72,.035,0),WDD,.01); s.solid((x*1.65,.62,0),(.16,1.25,.16),surf='wood')
    s.tube([(-1.75,.05,0),(1.75,.05,0)],.035,WDD,6); m=FAB(c); n=10; Q=lambda i,z:(-1.25+2.5*i/n,.95-.52*(1-(2*i/n-1)**2)+abs(z)*.18,z*.42*(1-(2*i/n-1)**2*.55)); [s.quad([Q(i,1),Q(i+1,1),Q(i+1,-1),Q(i,-1)],m if i%2 else FAB('efe3cc'),two=True) for i in range(n)]; [s.tube([(x*1.55,1.22,0),(x*1.25,.95+.18,z*.19)],.008,WD,4,False) for x in (-1,1) for z in (-1,1)]; s.box((.34,.09,.44),(-.95,.80,0),FAB('f0ebe0'),.035,roll=-32); s.solid((0,.62,0),(2.3,.45,.6),surf='soft')
def woodpile(s,k=0):
    g=np.random.default_rng(k); b=M('bark','a08a70'); q=[(-.55+i*.22+j*.11,.10+j*.18) for j in range(4) for i in range(6-j)]
    for n,(x,y) in enumerate(q):
        r=g.uniform(.092,.108); a=g.uniform(0,1); s.tube([(x,y,-.475),(x,y,.475)],r,b,6,False)
        for sg in (1,-1): c=[(x+r*math.cos(a+t*math.pi/3),y+r*math.sin(a+t*math.pi/3),sg*.476) for t in range(6)]; w=M('wood',['d9bd92','c9a878'][n%2]); s.tris(c,[(0,0,sg)]*6,[(p[0]/w.m,-p[1]/w.m) for p in c],[(0,1,2),(0,2,3),(0,3,4),(0,4,5)] if sg>0 else [(0,2,1),(0,3,2),(0,4,3),(0,5,4)],w)
    s.solid((0,.36,0),(1.25,.72,.95),surf='wood')
def compost(s):
    m=M('wood','8f7a5f'); [s.box((1.05,.13,.03),(0,.10+i*.19,z*.52),m,0,faces='yYzZ',cell=1.2) for i in range(5) for z in (-1,1)]; [s.box((.03,.13,1.05),(x*.52,.10+i*.19,0),m,0,faces='xXyY',cell=1.2) for i in range(5) for x in (-1,1)]; [s.box((.08,1.0,.08),(x*.50,.5,z*.50),m,0,faces='xXYzZ') for x in (-1,1) for z in (-1,1)]; s.box((.98,.66,.98),(0,.33,0),M('dirt','6f5a44'),.05,faces='xXYzZ'); g=np.random.default_rng(4)
    [s.card((g.uniform(-.4,.4),.70,g.uniform(-.4,.4)),.30,g.random()*6.3,-1.3,M('plain','b9a85a'),.1,(0,.3,0),g.random()*3) for _ in range(8)]; s.solid((0,.48,0),(1.08,.96,1.08),surf='wood')
def mower(s,c='c9402f'): m=M('plain',c,gloss=.5); s.box((.50,.16,.68),(0,.20,0),m,.04); s.lathe([(0,0),(.15,0),(.15,.14),(.10,.20),(0,.20)],(0,.27,.02),BLACK,12); [s.cyl(.10 if z<0 else .085,.05,(x*.28-.025,.10,z*.28),BLACK,10,roll=-90) for x in (-1,1) for z in (-1,1)]; s.tube([(-.20,.24,-.30),(-.22,.98,-.98),(.22,.98,-.98),(.20,.24,-.30)],.013,IRON,6); s.box((.36,.30,.34),(0,.36,-.52),FAB('3a4147'),.04); s.solid((0,.30,-.1),(.5,.6,1.0),surf='metal')
def fine_shed(s,c='9a7a5c',roof='5d5a55',door='e8dcc6'):
    """2.5 x 2.1, with a real door, a window and a workbench side"""
    w=M('siding',c); [s.face(o,u,(0,1,0),L,1.93,w) for o,u,L in (((-1.25,.12,1.05),(1,0,0),2.5),((1.25,.12,-1.05),(-1,0,0),2.5),((1.25,.12,1.05),(0,0,-1),2.1),((-1.25,.12,-1.05),(0,0,1),2.1))]; s.solid((0,1.025,0),(2.5,2.05,2.1),surf='wood'); s.box((2.62,.14,2.22),(0,.07,0),M('concrete','a9a398'),.015); gable(s,-1.25,-1.05,1.25,1.05,'x',2.02,2.0,.62,M('shingles',roof),w,.22)
    [s.box((.09,1.95,.09),(x*1.235,1.075,z*1.035),TRIM,.008) for x in (-1,1) for z in (-1,1)]; d=M('wood',door)
    for x in (-1,1): s.box((.52,1.72,.04),(x*.27,1.0,1.06),d,.008); [s.box((.46,.09,.02),(x*.27,y,1.088),TRIM,.004) for y in (.24,1.0,1.76)]; s.box((.07,1.72,.018),(x*.27,1.0,1.086),TRIM,.003,roll=x*16); s.box((.10,.03,.02),(x*.50,1.5,1.09),IRON,.003); s.box((.10,.03,.02),(x*.50,.4,1.09),IRON,.003)
    [s.box((.08,1.84,.03),(x*.58,1.02,1.065),TRIM,.006) for x in (-1,1)]; s.box((1.24,.10,.04),(0,1.93,1.07),TRIM,.006); s.box((.10,.05,.05),(0,1.05,1.11),IRON,.01)
    with s.at(1.25,1.25,.0,90): s.box((.72,.60,.03),(0,0,.012),TRIM,.008); s.box((.60,.48,.02),(0,0,.022),GLASSD,0); s.box((.60,.03,.03),(0,0,.026),TRIM,0); s.box((.03,.48,.03),(0,0,.026),TRIM,0); window_box(s,.66,3) if False else None
    with s.at(-1.25,0,.1,-90): [s.tube([(x,.12,.10),(x*.9,1.55,.04)],.014,WD,6) for x in (-.5,-.25,.05)]; s.box((.24,.30,.02),(-.5,.18,.11),IRON,.006); s.box((.30,.05,.03),(-.25,.14,.11),IRON,.006); [s.box((.012,.12,.012),(-.36+i*.044,.07,.12),IRON,0) for i in range(6)]
def tomatoes(s,k=0):
    """for one of the beds: cages with red dots"""
    for x in (-.75,0,.75):
        s.tube([(x+.17*math.cos(a),.38+.42*0+(.9*i/18),.17*math.sin(a)) for i,a in enumerate(np.linspace(0,18.8,19))],.006,IRON,3,False); g=np.random.default_rng(int(k*10+x*4+50)); [s.card((x+g.uniform(-.10,.10),g.uniform(.55,1.15),g.uniform(-.10,.10)),.34,g.random()*6.3,g.uniform(-.5,.5),M('plain','b8d48a').but(tint=lin(hexc('b8d48a'))*g.uniform(.65,1)),.2,(x,.5,0),g.random()*3) for _ in range(7)]; [s.ball(.035,(x+g.uniform(-.18,.18),g.uniform(.6,1.1),g.uniform(-.18,.18)),M('plain',['c9302a','e0702c','8fae4a'][int(g.integers(3))],gloss=.5),7,5) for _ in range(6)]
def cone(s): s.box((.34,.03,.34),(0,.015,0),M('plain','23272b'),.008); s.lathe([(.125,.03),(.095,.22)],(0,0,0),M('plain','e0562a'),12); s.lathe([(.095,.22),(.066,.38)],(0,0,0),M('plain','f4f2ec'),12); s.lathe([(.066,.38),(.030,.60),(0,.60)],(0,0,0),M('plain','e0562a'),12); s.solid((0,.30,0),(.24,.60,.24),surf='soft')
def tuft(s,seed=0,n=9,r=.16,hh=.26):
    """grass that the mower didn't get"""
    g=np.random.default_rng(seed)
    for i in range(n):
        a,q=g.uniform(0,6.283),r*math.sqrt(g.random()); h=hh*g.uniform(.6,1.25); u=g.uniform(0,3.14); d=np.array([math.cos(u),0,math.sin(u)])*g.uniform(.010,.017); o=np.array([q*math.cos(a),-.02,q*math.sin(a)]); b=np.array([math.cos(a),0,math.sin(a)])*g.uniform(.02,.14); m=M('plain',['6f9a3e','84ab4a','5f8a38','93b45a'][int(g.integers(4))]); f=np.array([-math.sin(u),1.2,math.cos(u)]); P=[o-d,o+d,o+b+np.array([0,h,0])]
        for sg in (1,-1): s.tris(P,[f*np.array([sg,1,sg])]*3,[(0,0),(.1,0),(.05,1)],[(0,1,2) if sg>0 else (0,2,1)],m,tint=m.tint*np.array([.42,.42,1.05])[:,None])
def ring(s,r=.85,k=0):
    """stones and flowers around a tree"""
    n=int(r*2*math.pi/.34); g=np.random.default_rng(k); s.lathe([(r-.05,.0),(r*.5,.05),(.2,.06)],(0,0,0),M('dirt','7d6248'),n,False)
    for i in range(n): a=i*2*math.pi/n; s.box((.30,.13,.15),(r*math.cos(a),.05,r*math.sin(a)),M('concrete',['b5ada0','a59d90','c2baac','9a9488'][int(g.integers(4))]),.03,yaw=90-math.degrees(a)+g.uniform(-6,6))
    for i in range(int(r*14)): a,q=g.uniform(0,6.283),r*g.uniform(.45,.82); x,z=q*math.cos(a),q*math.sin(a); s.card((x,.17,z),g.uniform(.24,.34),g.random()*6.3,g.uniform(-.5,.5),M('plain','cfe6b4').but(tint=lin(hexc('cfe6b4'))*g.uniform(.7,1)),.2,(x*.7,-.2,z*.7),g.random()*3); s.ball(.028,(x+g.uniform(-.1,.1),g.uniform(.24,.34),z+g.uniform(-.1,.1)),M('plain',['e8564a','f2c14a','f4f0e6','c86ab0'][int(g.integers(4))]),4,2)
def leaves(s,L,y0,y1,d,seed=0,tint='c4dcae',step=.36,size=(.58,.80)):
    """covers a block of L x d from y0 to y1 with leaves, on every side"""
    g=np.random.default_rng(seed); nx,ny,nz=max(1,round(L/step)),max(1,round((y1-y0)/step)),max(1,round(d/step))
    def one(x,y,z,yaw,pitch): p=(x+g.uniform(-.10,.10),y+g.uniform(-.10,.10),z); s.card(p,g.uniform(*size),yaw+g.uniform(-.45,.45),pitch+g.uniform(-.40,.40),M('plain',tint).but(tint=lin(hexc(tint))*g.uniform(.60,1.02)*(1-.22*(1-(y-y0)/(y1-y0+.01)))),.15,(p[0]*.96,y-.6,0),g.random()*3)
    for i in range(nx):
        x=-L/2+L*(i+.5)/nx
        for j in range(ny): y=y0+(y1-y0)*(j+.5)/ny; [one(x,y,sg*d/2,0 if sg>0 else math.pi,-.05) for sg in (-1,1)]
        [one(x,y1,-d/2+d*(k+.5)/nz,0,-1.3) for k in range(nz)]
    for sg in (-1,1): [one(sg*L/2,y0+(y1-y0)*(j+.5)/ny,-d/2+d*(k+.5)/nz,sg*math.pi/2,-.05) for j in range(ny) for k in range(nz)]
def fine_wall(s,L,h=2.0,c='b9ab93',seed=0):
    """a garden wall with pillars and ivy"""
    g=np.random.default_rng(seed); m=M('brick_tan',c); [s.face((-L/2,0,z*.13) if z>0 else (L/2,0,-.13),(z,0,0),(0,1,0),L,h,m) for z in (1,-1)]; s.solid((0,h/2,0),(L,h,.30),surf='concrete'); s.box((L-.3,.08,.40),(0,h+.04,0),STONE,.012); s.box((L-.3,.16,.36),(0,.08,0),m.but(tint=m.tint*.85),.01)
    for x in ((-1,0,1) if L>6 else (-1,1)): px=x*(L/2-.16); s.box((.42,h+.12,.46),(px,(h+.12)/2,0),m,.012); s.box((.52,.09,.56),(px,h+.165,0),STONE,.012); s.lathe([(.18,0),(.08,.05),(.05,.10),(.12,.16),(.14,.25),(.09,.35),(0,.39)],(px,h+.21,0),STONE,12)
    for z in (-1,1):
        for q in range(1 if L<6 else 2):
            u=g.uniform(-L/2+.8,L/2-.8); top=g.uniform(1.3,h+.05)
            for i in range(int(top*30)): y=top*g.random()**.8; x=u+g.normal()*(.16+.34*y/h); s.card((x,y,z*.20),g.uniform(.22,.36),(0 if z>0 else math.pi)+g.uniform(-.3,.3),g.uniform(-.3,.2),M('plain','a9c78a').but(tint=lin(hexc('a9c78a'))*g.uniform(.55,.95)),.1,(x,y-.3,z*-.2),g.random()*3)
# ================================================================= the street. y = 0 is the road
def manhole(s): m=M('metal','4a4d50'); s.lathe([(.36,.0),(.36,.006),(.31,.006),(.31,.002)],(0,0,0),M('concrete','8d8a84'),20,False); s.lathe([(.305,.004),(0,.004)],(0,0,0),m,20,False); [s.box((.42 if abs(i)<2 else .28,.004,.022),(0,.006,i*.075),m.but(tint=m.tint*1.35),0) for i in range(-3,4)]
def drain(s): s.box((.95,.012,.36),(0,.004,.0),M('plain','15171a'),0); [s.box((.022,.02,.36),(-.44+i*.055,.006,0),IRON,0) for i in range(17)]; [s.box((.98,.022,.03),(0,.006,z*.18),IRON,0) for z in (-1,1)]
def speed_sign(s,name='speed',w=.62): pole_sign(s,name,w,2.45)
def yard_sign(s,name): [s.box((.03,.75,.03),(x*.30,.37,0),WHITE,.004) for x in (-1,1)]; s.sign(name,.86,(0,.72,.012),back=WHITE); s.sign(name,.86,(0,.72,-.012),yaw=180); s.solid((0,.60,0),(.86,.52,.05),layer=kit.PART,surf='wood')
def names(s,a,b): s.cyl(.035,2.50,(0,0,0),GREEN,8); [s.box((.05,.05,.05),(0,y,0),GREEN,.008) for y in (2.505,2.74)]; s.sign(a,1.05,(0,2.86,0),back=GREEN); s.sign(a,1.05,(0,2.86,0),yaw=180); s.sign(b,1.05,(0,2.62,0),yaw=90,back=GREEN); s.sign(b,1.05,(0,2.62,0),yaw=-90); s.solid((0,1.5,0),(.1,3,.1),surf='metal')
def pole(s,h=7.6):
    """for the power lines; the cross-arm goes along x"""
    m=M('bark','c9b8a4'); s.cyl(.15,h,(0,0,0),m,10,r2=.11); [s.box((2.2,.12,.10),(0,h-q,.12),M('bark','b9a894'),.01) for q in (.55,)]; [s.tube([(x*.75,h-.60,.12),(0,h-1.15,.10)],.018,IRON,5) for x in (-1,1)]; [s.lathe([(.03,0),(.05,.03),(.03,.07),(.045,.10),(.02,.14)],(x,h-.49,.12),M('plain','6f8f86',gloss=.7),8) for x in (-1,-.5,.5,1)]; s.cyl(.24,.75,(.36,h-1.95,.0),M('metal','8f979b'),14); s.lathe([(.25,0),(.06,.06),(0,.06)],(.36,h-1.20,0),M('metal','8f979b'),14); [s.box((.05,.03,.16),(x*.13,1.9+i*.42,0),IRON,0) for i,x in enumerate((1,-1,1,-1,1,-1,1))]; s.box((.20,.26,.012),(0,1.62,.150),M('plain','e3c23a'),.002); s.solid((0,h/2,0),(.28,h,.28),surf='wood')
