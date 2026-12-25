from cars import *
import build,sys
s=Scene(); G=.12
TRIM=M('paint','f3efe6'); BASEB=(.11,.018,M('paint','f1ede3'))
# ================================================================= helpers for buildings (front faces +z, z runs from -D to 0)
class Shell:
    def __init__(b,W,D,H,out,name,t=.26): b.W,b.D,b.H,b.out,b.name,b.t=W,D,H,out,name,t
    def side(b,which,inn,ops=(),y0=0,y1=None,out=None,**k):
        W,D=b.W/2,b.D; A={'back':((-W,-D),(W,-D),lambda q:q+W),'right':((W,-D),(W,0),lambda q:q+D),'front':((W,0),(-W,0),lambda q:W-q),'left':((-W,0),(-W,-D),lambda q:-q)}[which]
        o=[dict(q,at=A[2](q['x'])) for q in ops]
        if isinstance(inn,list): inn=sorted([(min(A[2](p),A[2](q)),max(A[2](p),A[2](q)),m) for p,q,m in inn],key=lambda q:q[0])
        return wall(s,A[0],A[1],y0,b.H if y1 is None else y1,b.t,out or b.out,inn,o,inner=b.name+'_in',**k)
def inner(name): return s.into(name+'_in')
def part(a,b,y1,m1,m2,ops=(),name=None,t=.13,y0=0,base=True,trim=None):
    """inside wall; m1 is on the left walking a->b"""
    L=math.hypot(b[0]-a[0],b[1]-a[1])
    with s.into(name+'_in'): wall(s,a,b,y0,y1,t,m1,m2,ops,surf='wood',ext=(0,0),inx=(0,0),trim=trim or TRIM,base=BASEB if base else None,base_in=BASEB if base else None)
def room(name,x0,z0,x1,z1,y,fl,H,ce=M('paint','f4f1ea'),holes=(),choles=()):
    with inner(name): s.floor(x0,z0,x1,z1,y+.005,fl,holes); s.ceil(x0,z0,x1,z1,y+H,ce,choles)
def slab(x0,z0,x1,z1,top,th=.3,holes=(),surf='wood'):
    if not holes: s.solid(((x0+x1)/2,top-th/2,(z0+z1)/2),(x1-x0,th,z1-z0),surf=surf); return
    a,b,c,d=holes[0]
    for p in ((x0,z0,x1,b),(x0,d,x1,z1),(x0,b,a,d),(c,b,x1,d)):
        if p[2]-p[0]>.02 and p[3]-p[1]>.02: s.solid(((p[0]+p[2])/2,top-th/2,(p[1]+p[3])/2),(p[2]-p[0],th,p[3]-p[1]),surf=surf)
def put(f,x,z,yaw=0,y=0,*a,**k):
    with s.at(x,y,z,yaw): f(s,*a,**k)
def noclimb(x0,z0,x1,z1,y0,y1=14): s.solid(((x0+x1)/2,(y0+y1)/2,(z0+z1)/2),(x1-x0,y1-y0,z1-z0),layer=CLIP)
def attic(x0,x1,yc,ry,rise,D,ov,ends=(-1,1),n=12):
    """makes a gable roof solid all the way through, with the same shape as the roof you see. x0..x1 = along the ridge, yc = the ceiling below, ry = where the slopes start"""
    cx=(x0+x1)/2; W=x1-x0; h=rise/n; q=D/2+ov; an=math.atan2(rise,D/2); drop=ov*rise/(D/2); th=.20; l=x0-(ov-.12 if -1 in ends else 0); r=x1+(ov-.12 if 1 in ends else 0)
    s.solid((cx,(yc+ry)/2,-D/2),(W,ry-yc,D+.24),surf='wood')
    for j in range(n-1): s.solid((cx,ry+h*(j+.5),-D/2),(W,h,D*(1-(j+1)/n)),surf='wood')
    for sg in (1,-1): s.solid(((l+r)/2,ry+.07+(rise-drop)/2-math.cos(an)*th/2,-D/2+sg*(q/2-math.sin(an)*th/2)),(r-l,th,math.hypot(q,rise+drop)),pitch=sg*math.degrees(an),surf='wood')
def shopfront_trim(W,y,col,h=.34): s.box((W+.06,h,.10),(0,y+h/2,.17),col,.012); s.box((W+.12,.06,.18),(0,y+h+.03,.18),TRIM,.012); s.box((W+.10,.04,.14),(0,y-.02,.17),TRIM,.01)
def pipes(x,z,h,yaw=0): 
    with s.at(x,0,z,yaw): s.tube([(0,.1,.09),(0,h,.09)],.05,M('metal','8d9295'),8); [s.box((.14,.03,.10),(0,y,.06),IRON,.004) for y in np.arange(.6,h,1.6)]; s.tube([(0,.14,.09),(0,.06,.14),(0,.05,.30)],.05,M('metal','8d9295'),8)
def roof_stuff(W,D,y,seed):
    g=np.random.default_rng(seed)
    with s.ghost(): put(ac_unit,-W*.25,-D*.45,0,y,True); put(ac_unit,W*.22,-D*.6,90,y); put(vent,W*.05,-D*.3,0,y); put(vent,W*.12,-D*.75,0,y,1.1); put(vent,-W*.35,-D*.8,0,y,.5)
# ================================================================= the diner
def diner():
    n='diner'; W,D,H=22,15.5,3.25; b=Shell(W,D,4.55,M('brick_cream') if False else M('stucco','f0e3c8'),n); red='b5342b'; CK=M('checker'); wl=M('paint','ecdcb8'); wk=M('subway_tile'); wt=M('subway_tile','dfe9e6'); fr=M('metal','c4c9cc'); low=M('brick_red')
    SF=lambda x,w,**k: dict(x=x,w=w,y=0,h=2.75,kind='shop',nx=max(2,round(w/1.9)),low=.60,top=.50,frame=fr,panel=low,trim=False,jamb=fr,**k)
    b.side('front',[(-W/2,W/2,wl)],[SF(-7.6,5.8),SF(-1.4,5.2),dict(x=3.6,w=1.9,h=2.75,dh=2.2,kind='door',style='glass',double=True,color='c4c9cc',trim=False,frame=fr,jamb=fr),SF(8.0,4.8)],base_in=None)
    b.side('right',[(-9.2,0,wl),(-D,-9.2,wt)],[dict(x=-4.4,w=1.25,h=2.15,kind='door',style='front',color=red),dict(x=-1.6,w=1.8,h=1.6,y=.9,kind='window',nx=2,ny=1),dict(x=-7.2,w=1.8,h=1.6,y=.9,kind='window',nx=2,ny=1),dict(x=-13.6,w=.9,h=.55,y=2.1,kind='window',nx=1,ny=1)])
    b.side('left',[(-9.2,0,wl),(-D,-9.2,wk)],[dict(x=-3.0,w=2.6,h=1.6,y=.9,kind='window',nx=3,ny=1),dict(x=-7.2,w=1.6,h=1.6,y=.9,kind='window',nx=2,ny=1),dict(x=-12.2,w=1.25,h=2.15,kind='door',style='metal',color='7a8085')])
    b.side('back',[(-W/2,5,wk),(5,7,wl),(7,W/2,wt)],[dict(x=6.0,w=1.25,h=2.15,kind='door',style='metal',color='7a8085'),dict(x=-7.5,w=1.6,h=.7,y=1.95,kind='window',nx=2,ny=1),dict(x=-2.5,w=1.6,h=.7,y=1.95,kind='window',nx=2,ny=1)])
    room(n,-W/2,-9.2,W/2,0,0,CK,H,M('ceiling_tile')); room(n,-W/2,-D,5,-9.2,0,M('tile_grey'),H,M('ceiling_tile')); room(n,5,-D,7,-9.2,0,CK,H); room(n,7,-D,W/2,-9.2,0,M('tile_beige'),H)
    part((-W/2,-9.2),(5,-9.2),H,wk,wl,[dict(at=1.6,w=1.25,h=2.15,kind='door',style='swing',color='c9cdd0'),dict(at=6.6,w=3.4,y=1.08,h=1.0,kind='hatch'),dict(at=14.6,w=1.25,h=2.15,kind='door',style='swing',color='c9cdd0')],n)
    part((5,-9.2),(W/2,-9.2),H,[(0,2,wl),(2,6,wt)],wl,[dict(at=1.0,w=1.5,h=2.3,kind='open')],n)
    part((5,-9.2),(5,-D),H,wk,wl,[dict(at=4.0,w=1.25,h=2.15,kind='door',style='swing',color='c9cdd0')],n)
    part((7,-9.2),(7,-D),H,wl,wt,[dict(at=2.6,w=1.2,h=2.1,kind='door',style='wood',color='7c4a35')],n)
    slab(-W/2,-D,W/2,0,0,.4,surf='tile'); flat_roof(s,-W/2,-D,W/2,0,4.55-1.05,M('roof_gravel'),b.out,M('concrete'),0); 
    for a,c in (((-W/2,-D),(W/2,-D)),((W/2,-D),(W/2,0)),((W/2,0),(-W/2,0)),((-W/2,0),(-W/2,-D))): wall(s,a,c,3.5,4.55,b.t,None,M('stucco','d9cdb4'),density=5)
    for cx,cz,w,d in ((0,-D,W+.4,.4),(0,0,W+.4,.4),(-W/2,-D/2,.4,D-.4),(W/2,-D/2,.4,D-.4)): s.box((w,.10,d),(cx,4.60,cz),M('metal','b8bdc0'),.02)
    noclimb(-W/2-.2,-D-.2,W/2+.2,.2,4.6); roof_stuff(W,D,3.5,1)
    # front: chrome bands, neon, big sign
    for y,m,h in ((2.86,M('plain',red,gloss=.4),.16),(3.02,CHROME,.05),(2.80,CHROME,.05),(3.62,M('plain','ff6a4a',glow=.7),.035)): s.box((W+.10,h,.09),(0,y+h/2,.17),m,.008)
    s.box((9.6,1.15,.22),(-3.4,4.35,.18),M('plain',red,gloss=.4),.05); s.box((9.8,.05,.26),(-3.4,4.95,.18),CHROME,.01); s.box((9.8,.05,.26),(-3.4,3.75,.18),CHROME,.01); letters(s,'Sunny Side Diner','lobster',1.02,.09,M('plain','fff1cf'),M('plain','f0b13a'),(-3.4,4.33,.33),glow=.45)
    s.lathe([(0,0),(.62,0),(.62,.12),(0,.12)],(3.6,4.42,.16),M('plain','f2b84b',glow=.35),28,pitch=90); [s.box((.10,.36,.08),(3.6+.88*math.cos(a),4.42+.88*math.sin(a),.22),M('plain','f2b84b',glow=.35),.02,roll=math.degrees(a)-90) for a in np.arange(12)*np.pi/6]
    for x,w in ((-7.6,5.9),(-1.4,5.3),(8.0,4.9)): awning(s,x,3.0,.22,w,1.15,.55,red,'f6ecd8')
    s.sign('open',.62,(5.2,1.9,.10),glow=.8,back=BLACK); s.sign('hours',.36,(2.3,1.55,.17),back=WHITE); pipes(-W/2-.0+.4,-D,4.4,180); 
    with s.at(-W/2,0,-9.9,-90): wall_ac(s) if False else s.box((.9,.6,.25),(0,2.7,.24),M('metal','a9aeb0'),.02)
    # inside: booths by the windows
    with inner(n):
        for x in (-10.0,-7.95,-5.9,-3.85,-1.8):
            if x<-3: put(diner_table,x+.98,-1.25,90,0,1.35,.62); put(condiments,x+.98,-.75)
            if x in(-7.95,-5.9): put(booth_seat,x,-1.25,90,0,1.35,red,'f0e6d2',True)
            elif x==-10.0: put(booth_seat,x,-1.25,90,0,1.35,red)
            elif x==-3.85: put(booth_seat,x,-1.25,-90,0,1.35,red)
        for x in (-9.02,-6.97,-4.92): pendant(s_at(x,-1.25),H,1.35,red,9.0)
        plate(s,-6.9,.765,-1.05,1); mug(s,-6.75,.765,-1.5); plate(s,-7.05,.765,-1.55,2); plate(s,-4.85,.765,-1.5,2); mug(s,-4.95,.765,-1.0)
        put(diner_table,-.9,-1.25,90,0,1.35,.62); put(booth_seat,-1.85,-1.25,90,0,1.35,red); put(booth_seat,.05,-1.25,-90,0,1.35,red); put(condiments,-.9,-.75); pendant(s_at(-.9,-1.25),H,1.35,red,9.0)
        for z in (-1.5,-3.55):  # right corner
            put(diner_table,10.0,z,0,0,1.35,.62)
        put(booth_seat,10.0,-.55,180,0,1.35,red); put(booth_seat,10.0,-2.52,0,0,1.35,red,'f0e6d2',True); put(booth_seat,10.0,-4.5,0,0,1.35,red) if False else None; pendant(s_at(10.0,-1.5),H,1.35,red,9.0); put(condiments,10.4,-1.5); plate(s,9.8,.765,-3.5,1)
        # counter with stools
        for x0,x1 in ((-8.4,-3.6),(-3.6,1.6)): put(counter,(x0+x1)/2,-7.35,0,0,x1-x0,.62,1.02,M('panelling',red))
        put(counter,1.9,-8.1,90,0,1.5,.62,1.02,M('panelling',red)); [put(stool,x,-6.55,0,0,red) for x in np.arange(-8.0,1.3,.93)]
        put(register,.9,-7.4,180,1.045); put(condiments,-6.3,-7.3,0,1.045); put(condiments,-2.6,-7.3,0,1.045); plate(s,-7.2,1.045,-7.2,2); mug(s,-6.9,1.045,-7.2); plate(s,-4.4,1.045,-7.2,1); mug(s,-1.5,1.045,-7.25)
        put(pastry_case,-.6,-7.38,0,1.04,1.0,.55) if False else [s.lathe([(0,0),(.13,0),(.13,.01),(.015,.02),(.015,.14),(.12,.15),(.12,.16),(0,.16)],(-.5+i*.34,1.045,-7.36),CHROME,14) for i in range(2)]; [s.lathe([(0,0),(.11,0),(.10,.06),(0,.07)],(-.5+i*.34,1.205,-7.36),M('plain',c),12) for i,c in enumerate(('c98a42','7a3f22'))]
        for x in np.arange(-7.4,1.6,1.8): pendant(s_at(x,-7.3),H,.95,'2f6f78',8.0)
        # behind the counter
        for x in (-7.6,-6.4): put(cabinet,x,-8.85,0,0,1.2,'dfe3e3',STEEL,.9,.5)
        for x in (-1.6,-.4,.8): put(cabinet,x,-8.85,0,0,1.2,'dfe3e3',STEEL,.9,.5)
        espresso(s_at(-7.0,-8.85),.93); [mug(s,-1.9+i*.13,.94,-8.75) for i in range(6)]; [s.lathe([(0,0),(.07,0),(.075,.16),(.05,.22),(0,.22)],(-.6+i*.3,.94,-8.85),M('plain','3a2a20',gloss=.8),12) for i in range(3)]
        s.sign('menu_board',3.6,(-4.4,2.72,-9.10),glow=.35,back=BLACK); wall_clock(s,.42,(-.6,2.55,-9.12)); s.sign('restroom',.6,(9.0,2.5,-9.12),back=WHITE); s.sign('exit',.42,(6.0,2.55,-9.12),glow=.8,back=WHITE)
        put(jukebox,8.6,-8.78); put(arcade_cab,10.3,-8.65); put(vending,6.0,-10.0,0) if False else None; put(plant,2.30,-.55,0,0,1.2); put(plant,10.55,-5.2,0,0,1.3) ; put(bin_,2.6,-8.9)
        for x,nm,yw,z,w in ((10.86,'poster_sun',-90,-5.9,.72),(10.86,'art_sunset',-90,-3.05,.8),(-10.86,'poster_music',90,-5.2,.72)):
            with s.at(x,0,z,yw): frame_pic(s,nm,w,1.75)
        # middle tables
        for x in (-7.8,-4.4,-1.0,6.2):
            put(table,x,-4.15,0,0,1.1,.75,.75,M('metal','c4c9cc'),M('marble')); [put(chair,x+q,-4.15+w,0 if w<0 else 180,0,WDD,VIN(red)) for q in ((0,)) for w in (-.62,.62)]; put(condiments,x+.35,-4.15,0,-.012)
        for x in (-7.8,-3.0,2.6,7.6): ceiling_panel(s,x,H,-4.3,1.2,.6,7.5)
        ceiling_panel(s,9.0,H,-7.4,1.2,.6,6.0)
        # kitchen
        put(grill,-5.6,-D+.52,0); put(fryer,-4.55,-D+.52); put(stove,-7.0,-D+.46); put(stove,-7.62,-D+.46); hood(s_at(-6.0,-D+.56),3.9); put(steel_table,-4.6,-12.1,0,0,2.4,.8); put(steel_table,-1.6,-12.1,0,0,1.8,.8); put(steel_table,-4.0,-9.75,0,0,1.8,.6); put(steel_table,-1.0,-9.75,0,0,1.6,.6)
        put(fridge,-10.45,-14.6,90,0,'c9ced1',2.05); put(fridge,-10.45,-13.75,90,0,'c9ced1',2.05); put(wire_shelf,1.6,-D+.38); put(wire_shelf,3.0,-D+.38); put(wire_shelf,4.62,-14.0,-90) if False else None; put(steel_table,-1.6,-D+.45,0,0,2.6,.62); sink(s_at(-1.9,-D+.42),.905); sink(s_at(-1.1,-D+.42),.905)
        [plate(s,-4.9+i*.33,.91,-12.0,i%3) for i in range(5)]; [s.lathe([(0,0),(.10,0),(.12,.09),(.115,.09),(.095,.01),(0,.01)],(-1.9+i*.3,.91,-12.15),WHITE,12) for i in range(4)]; put(boxes,4.25,-14.95,0,0,2); put(bin_,-10.4,-9.9,0,0,'5b6166',.7); [s.lathe([(0,0),(.11,0),(.11,.13),(.0,.13)],(-7.0+i*.62,.905,-D+.5),M('metal','8d9397'),12) for i in range(2)]
        for x in (-8.6,-4.6,-.6,2.8): ceiling_panel(s,x,H,-12.2,1.2,.6,8.0,'f4f8ff')
        # back hall and restroom
        ceiling_panel(s,6.0,H,-12.4,.9,.3,6.0); put(boxes,6.65,-9.9,0,0,0) if False else None; s.sign('employees',.5,(5.08,1.7,-12.1),yaw=90,back=WHITE)
        put(toilet,10.35,-14.6,-90); put(toilet,10.35,-13.0,-90); s.box((1.5,1.75,.04),(10.2,1.05,-13.8),M('paint','4f7f86'),.006,solid='metal'); put(vanity,8.2,-9.55,180,0,.9); put(vanity,9.4,-9.55,180,0,.9); ceiling_panel(s,9.0,H,-12.4,1.2,.3,7.0)
    s.spot('HealthPacks',-8.9,0,-11.0)
class s_at:
    """lets lamps and small things be placed at x,z with one call"""
    def __new__(cls,x,z):
        m=np.eye(4); m[:3,3]=(x,0,z); q=Scene.__new__(Scene); q.__dict__=dict(s.__dict__); q.T=s.T+[s.T[-1]@m]; return q
# ================================================================= a team's house
def house(team,sid,roofc,door,cur):
    """the home in the middle: two floors on the left side, the garage and a bedroom under a lower roof on the right"""
    n=['redhouse','bluehouse'][team]; W,D,H=16,13,2.75; F=.18; ry=F+H+.1; b=Shell(W,D,ry,M('siding',sid),n,.24); w1=M('paint',['efe7da','dbe4e8'][team]); w2=M('wallpaper',['f1e8d8','e0e8ea'][team]); wk=M('subway_tile'); wb=M('paint',['cfd8c6','e2d8c6'][team]); wg=M('paint','cfccc4'); WF=M('wood_floor'); T=dict(team=1-team)
    F2=F+H+.3; H2=H; ry2=F2+H2+.1; XR=3.055; hole=(1.45,-5.30,XR-.12,-1.55); SD=M('siding',sid); FB=F2-.06   # upstairs: floor, height, top of the walls, right end, stairwell; FB: the balcony
    win=lambda x,w=1.5,h=1.35,y=.85,**k: dict(x=x,w=w,h=h,y=F+y,kind='window',curtain=cur,**T,**k); dr=lambda x,w=1.25,**k: dict(x=x,w=w,h=2.13,y=F,kind='door',style='front',color=door,**T,**k)
    b.side('front',[(-8,3,w1),(3,8,wg)],[win(-5.2,2.6,nx=3),win(-1.9,1.1),dr(.9),dict(x=5.5,w=3.2,h=2.35,y=F-.0,kind='open',**T)],y0=0,trim=TRIM)
    b.side('back',[(-8,-.5,wk),(-.5,1.2,w1),(1.2,8,wb)],[win(-5.8,1.8,1.3,1.0,ny=1),win(-2.4,1.2,1.3,1.0,ny=1),dr(.35),win(3.6,1.5),win(6.4,1.2)])
    b.side('left',[(-6.5,0,w1),(-D,-6.5,wk)],[win(-3.4,1.8),dr(-8.2),win(-11.0,1.2,1.3,1.0,ny=1)])
    b.side('right',[(-6.5,0,wg),(-9.2,-6.5,wk),(-D,-9.2,wb)],[win(-3.2,1.2,.8,1.4,ny=1),win(-7.8,.8,.7,1.5,nx=1,ny=1),win(-11.2,1.5)])
    room(n,-8,-6.5,3,0,F,WF,H,choles=[hole]); room(n,-8,-D,-.5,-6.5,F,M('tile_beige'),H); room(n,-.5,-D,1.2,-6.5,F,WF,H); room(n,1.2,-9.2,4.4,-6.5,F,M('tile_grey'),H); room(n,4.4,-9.2,8,-6.5,F,M('tile_beige'),H); room(n,1.2,-D,8,-9.2,F,M('carpet','b9a88c'),H); room(n,3,-6.5,8,0,F,M('concrete'),H)
    y1=F+H; d8=lambda at,w=1.2,k='door',h=2.1: dict(at=at,w=w,h=h,y=0,kind=k,style='wood',color='f1ece0')
    def P(a,c,m1,m2,ops=(),y=F,top=y1): part(a,c,top,m1,m2,ops,n,y0=y)      # m1 is on the left walking a->c: behind a wall that runs to the right, to the right of one that comes forward
    P((-8,-6.5),(3,-6.5),[(0,7.5,wk),(7.5,9.2,w1),(9.2,11,wk)],w1,[d8(4.2,2.6,'open',2.3),d8(8.35,1.4,'open',2.3)]); P((3,-6.5),(8,-6.5),wk,wg,[d8(3.2)]); P((3,-6.5),(3,0),wg,w1,[d8(5.5)])
    P((-.5,-6.5),(-.5,-D),wk,w1,[d8(3.9,1.4,'open',2.3)]); P((1.2,-6.5),(1.2,-D),w1,[(0,2.7,wk),(2.7,6.5,wb)],[d8(1.25),d8(4.6)]); P((1.2,-9.2),(8,-9.2),wb,wk,[d8(5.0)]); P((4.4,-9.2),(4.4,-6.5),wk,wk)
    slab(-8,-D,8,0,F,.4); s.face((-8.12,0,.13),(1,0,0),(0,1,0),.01,.01,TRIM)
    # upstairs: outside walls, rooms, inside walls
    wL=M('paint',['c4b49a','aebfc6'][team]); wK=M('paint',['d9cda6','c8d5c2'][team]); wO=M('paint',['b9c2b0','d3c7b2'][team])
    up=lambda x,w=1.5,h=1.35,y=.85,**k: dict(dict(x=x,w=w,h=h,y=F2+y-ry,kind='window',curtain=cur,**T),**k)
    def upper(a,c,inn,at,ops=()): wall(s,a,c,ry,ry2,.24,SD,inn,[dict(o,at=at(o['x'])) for o in ops],inner=n+'_in',trim=TRIM)
    upper((XR,0),(-8,0),[(0,XR+.2,w1),(XR+.2,XR+3.9,wL),(XR+3.9,XR+8,w2)],lambda q:XR-q,[up(-5.95,1.8),up(-2.05,1.5),dict(x=.62,w=1.25,h=2.13,y=F2-ry,kind='door',style='front',color=door,**T),up(2.20,.8,1.15,1.05,nx=1)])
    upper((-8,0),(-8,-D),[(0,6.4,w2),(6.4,D,wK)],lambda q:-q,[up(-3.2,1.5),up(-9.8,1.5)])
    upper((-8,-D),(XR,-D),[(0,4.1,wK),(4.1,7.8,wO),(7.8,XR+8,wk)],lambda q:q+8,[up(-5.95,1.6),up(-2.05,1.5),up(1.35,.8,.7,1.4,nx=1,ny=1,curtain=None)])
    upper((XR,-D),(XR,0),[(0,5.1,wk),(5.1,D,w1)],lambda q:q+D)
    WU=M('wood_floor'); C1=M('carpet',['b3a184','93a1a8'][team]); C2=M('carpet',['98a596','a99a86'][team])
    U=lambda x0,z0,x1,z1,fl,**k: room(n,x0,z0,x1,z1,F2,fl,H2,**k)
    U(-8,-6.4,-3.9,0,C1); U(-3.9,-6.4,-.2,0,WU); U(-.2,-7.9,XR,0,WU,holes=[hole]); U(-3.9,-7.9,-.2,-6.4,WU); U(-8,-D,-3.9,-6.4,C2); U(-3.9,-D,-.2,-7.9,WU); U(-.2,-D,XR,-7.9,M('tile_grey'))
    Q=lambda a,c,m1,m2,ops=(): P(a,c,m1,m2,ops,F2,F2+H2)
    Q((-8,-6.4),(-.2,-6.4),[(0,4.1,wK),(4.1,7.8,w1)],[(0,4.1,w2),(4.1,7.8,wL)],[d8(6.95,1.15)]); Q((-3.9,-6.4),(-3.9,0),wL,w2,[d8(4.4)]); Q((-.2,-6.4),(-.2,0),w1,wL,[d8(3.1,1.9,'open',2.25)])
    Q((-3.9,-D),(-3.9,-6.4),[(0,5.1,wO),(5.1,6.6,w1)],wK,[d8(5.85,1.1)]); Q((-3.9,-7.9),(XR,-7.9),[(0,3.7,wO),(3.7,XR+3.9,wk)],w1,[d8(1.75),d8(5.1)]); Q((-.2,-D),(-.2,-7.9),wk,wO)
    slab(-8,-D,XR,0,F2,.3,[hole])
    with inner(n):   # the stairwell and the stairs
        for a,c in (((hole[0],hole[1]),(hole[2],hole[1])),((hole[0],hole[3]),(hole[0],hole[1])),((hole[2],hole[3]),(hole[0],hole[3]))): L=math.hypot(c[0]-a[0],c[1]-a[1]); e=np.array([(c[0]-a[0])/L,0,(c[1]-a[1])/L]); s.face(np.array([a[0],y1,a[1]]),e,(0,1,0),L,.305,TRIM)
        s.face((hole[2],y1-.01,hole[1]),(0,0,1),(0,1,0),hole[3]-hole[1],.12,w1)
        stairs(s,2.20,F,-5.25,1.42,F2-F,3.70,180,WDD,M('paint','efe9dc'),rail=(WDD,(1,))); rail(s,[(1.45,-1.55),(1.45,-5.30),(XR-.12,-5.30)],F2,WDD,.95)
    # two gable roofs, the lower one runs into the wall of the taller part
    ov=.55; RM=M('shingles',roofc); q=D/2+ov; SO=M('paint','e8e2d4'); rise=2.7; sl=math.hypot(q,rise*q/(D/2)); an=math.atan2(rise,D/2); drop=ov*rise/(D/2)
    def roof(xa,xb,ry,ends):
        l=xa-(ov-.12 if -1 in ends else 0); r=xb+(ov-.12 if 1 in ends else 0); L=r-l; cx=(l+r)/2
        for sg in (1,-1):
            o=np.array([l if sg>0 else r,ry-drop+.07,-D/2+sg*q]); v=(0,math.sin(an),-sg*math.cos(an)); s.face(o,(sg,0,0),v,L,sl,RM,density=6); s.face(o+np.array([L*sg,-.19,0]),(-sg,0,0),v,L,sl,SO,density=5)
            s.box((L,.21,.03),(cx,ry-drop-.03,-D/2+sg*q),TRIM,.006); s.tube([(a,ry-drop+.05,-D/2+sg*(q+.07)) for a in np.linspace(l,r,max(2,int(L/1.5)))],.055,M('metal','e4e1d8'),8)
        for sg in ends:
            x=xb if sg>0 else xa; edge=r if sg>0 else l; k=8; pts=[(x,ry+rise*(1-abs(1-2*i/k))*j/3,-D*i/k) for i in range(k+1) for j in range(4)]; tr=[]
            for i in range(k):
                for j in range(3): a=i*4+j; q4=(a,a+4,a+5,a+1); tr+=[(q4[0],q4[1],q4[2]),(q4[0],q4[2],q4[3])] if sg>0 else [(q4[0],q4[2],q4[1]),(q4[0],q4[3],q4[2])]
            s.tris(pts,[(sg,0,0)]*len(pts),[(-p[2]*sg/SD.m,-p[1]/SD.m) for p in pts],tr,SD)
            for a in (1,-1): L2=math.hypot(D/2+ov,(D/2+ov)*rise/(D/2)); s.box((.05,.28,L2),(edge+sg*.015,ry+rise-(rise+drop)/2,-D/2+a*(D/2+ov)/2),TRIM,.006,pitch=a*math.degrees(an))
            s.box((.05,.6,.9),(x+sg*.02,ry+1.15,-D/2),TRIM,.01); [s.box((.03,.04,.78),(x+sg*.05,ry+.92+i*.09,-D/2),M('paint','cfc8b8'),.002) for i in range(6)]
    XO=XR+.12; roof(XO,8.12,ry,(1,)); roof(-8.12,XO,ry2,(-1,1))
    for a in (1,-1):   # flashing where the low roof meets the wall, and its open end under the eaves
        L2=math.hypot(D/2,rise); s.box((.05,.13,L2+.1),(XO+.018,ry+rise/2+.12,-D/2+a*D/4),M('metal','8d9295'),.004,pitch=a*math.degrees(an)); s.box((.03,.21,.46),(XO+.012,ry-drop/2-.02,-D/2+a*(D/2+.12+(ov-.12)/2)),TRIM,.004,pitch=a*math.degrees(an))
    s.box((.9,1.5,.9),(-5.5,ry2+rise-.1,-D/2-1.2),M('brick_red'),.01,solid='concrete'); s.box((1.05,.12,1.05),(-5.5,ry2+rise+.68,-D/2-1.2),M('concrete'),.01)
    attic(XO,8.12,y1,ry,rise,D,ov,(1,)); attic(-8.12,XO,F2+H2,ry2,rise,D,ov); noclimb(XO+.2,-D-.6,8.6,.6,ry+.2,ry+9); noclimb(-8.6,-D-.6,XO+.5,.6,ry2+.2,ry2+7)
    # boards between the floors and on the corners, shutters, downpipes
    xm=(XO-8.12)/2; wm=XO+8.12
    for z in (.135,-D-.135): s.box((wm,.20,.035),(xm,3.05,z),TRIM,.006)
    s.box((.035,.20,D+.27),(-8.135,3.05,-D/2),TRIM,.006)
    for z,g in ((.12,1),(-D-.12,-1)):
        for x,y0,h in ((-8.12+.055,.02,ry2-.05),(8.12-.055,.02,ry-.05),(XO-.055,ry+.12,ry2-ry-.15)): s.box((.14,h,.14),(x,y0+h/2,z-g*.055),TRIM,.008)
    SH=M('paint',roofc); [s.box((.40,1.45,.05),(x+g*(w/2+.33),F2+.85+.675,.15),SH,.008) for x,w in ((-5.95,1.8),(-2.05,1.5)) for g in (-1,1)]; [s.box((.40,1.45,.05),(-5.2+g*(1.3+.33),F+.85+.675,.15),SH,.008) for g in (-1,1)]
    for z,g in ((.155,1),(-D-.155,-1)): s.tube([(-7.86,ry2-drop,z+g*.40),(-7.86,ry2-drop-.10,z+g*.36),*[(-7.86,y,z+g*.02) for y in np.linspace(ry2-.45,.25,8)],(-7.86,.12,z+g*.18)],.04,M('metal','e4e1d8'),8)
    # porch, with the balcony on top
    s.box((6.4,.18,2.1),(-.2,.09,1.17),M('wood','b9a184'),.012); s.solid((-.2,.09,1.17),(6.4,.18,2.1),surf='wood'); s.box((1.7,.09,.34),(.9,.045,2.38),M('concrete'),.01,solid='concrete')
    s.box((7.04,.15,2.56),(-.2,FB-.08,1.38),TRIM,.0); s.floor(-3.72,.12,3.32,2.66,FB,M('wood','b9a184')); s.solid((-.2,FB-.08,1.30),(7.04,.16,2.72),surf='wood')
    s.box((7.12,.26,.04),(-.2,FB-.12,2.67),TRIM,.008); [s.box((.04,.26,2.56),(-.2+g*3.54,FB-.12,1.40),TRIM,.008) for g in (-1,1)]; s.box((6.3,.16,.14),(-.2,FB-.23,2.08),TRIM,.01)
    for x in (-3.2,-.35,2.8): s.box((.14,2.66,.14),(x,1.51,2.08),TRIM,.01); s.box((.22,.12,.22),(x,.26,2.08),TRIM,.01); s.box((.22,.10,.22),(x,2.80,2.08),TRIM,.01); s.solid((x,1.5,2.08),(.16,2.7,.16),surf='wood')
    rail(s,[(-3.2,2.08),(-.35,2.08)],.18,TRIM,.85); rail(s,[(-3.2,.2),(-3.2,2.08)],.18,TRIM,.85); put(bench,-1.9,.55,0,.18,1.5); put(plant,2.35,1.6,0,.18,.9)
    rail(s,[(-3.66,.15),(-3.66,2.60),(3.26,2.60),(3.26,.15)],FB,TRIM,.95,post=.05); put(cafe_chair,-2.95,1.05,65,FB); put(planter,2.55,.42,0,FB,1.1,.36,.36,'a98a68',True,7+team)
    for x,y in ((1.85,F+1.95),(-.32,F2+1.95)): s.box((.20,.30,.14),(x,y,.20),IRON,.02); s.box((.12,.18,.10),(x,y-.02,.22),M('plain','ffe7b8',glow=.5),.01)
    s.box((.5,.02,.8),(.9,.192,.75),M('carpet','7a5a3a'),.004,yaw=90)
    # inside, downstairs
    with inner(n):
        cs=['7f8f6a','8a4b3a'][team]; CB=['f0ebe0','dfe6e8'][team]; put(rug,-4.6,-3.6,0,F,3.2,2.3); put(sofa,-4.6,-2.05,180,F,2.2,['a5493a','3f6480'][team],['e3b84a','e9dcc0'][team])
        put(coffee_table,-4.6,-3.55,0,F); put(armchair,-6.9,-3.4,70,F,cs); put(bookcase,-1.42,-6.28,0,F,1.0,5,WDD,.3); put(floor_lamp,-7.5,-1.0,0,F); put(plant,-7.5,-5.9,0,F,1.3)
        with s.at(-3.18,F,-.14,180): frame_pic(s,'art_leaves',.55,1.6)
        with s.at(-7.86,F,-4.9,90): frame_pic(s,'art_sunset',.9,1.65)
        with s.at(XR-.14,F,-4.45,-90): frame_pic(s,'art_shapes',.55,2.05)
        put(table,2.68,-2.95,90,F,.9,.36,.80,WDD); table_lamp(s_at(2.70,-2.75),F+.80); s.lathe([(0,0),(.09,0),(.13,.06),(.12,.06),(0,.02)],(2.68,F+.80,-3.2),PLASTIC('5a7d86'),14)
        # kitchen and dining
        for x,k in ((-7.4,None),(-6.6,None),(-5.8,'sink'),(-5.0,None)):
            put(cabinet,x,-D+.44,0,F,.8,CB,'granite',.88,.62); k and sink(s_at(x,-D+.44),F+.90)
        put(stove,-4.28,-D+.44,0,F); put(cabinet,-3.58,-D+.44,0,F,.8,CB,'granite',.88,.62); put(fridge,-1.0,-D+.46,0,F,'e4e0d2' if team==0 else 'cfd4d6'); put(cabinet,-7.56,-12.0,90,F,.8,CB,'granite',.88,.62)
        [put(wall_cabinet,x,-D+.30,0,F,.8,CB) for x in (-7.3,-3.75)]; put(cabinet,-4.9,-10.6,0,F,1.7,['8a5c3c','4a6070'][team],'marble',.90,.8); [put(stool,x,-9.85,0,F,'8a5c3c',.66) for x in (-5.4,-4.5)]
        put(table,-2.4,-8.3,0,F,1.5,.9,.75,WDD); [put(chair,-2.4+x,-8.3+z,0 if z<0 else 180,F,WDD) for x in (-.38,.38) for z in (-.68,.68)]; s.lathe([(0,0),(.10,0),(.15,.07),(.14,.07),(0,.02)],(-2.4,F+.75,-8.3),PLASTIC('4d7f86'),16); [s.ball(.04,(-2.4+a,F+.80,-8.3+c),M('plain',q,gloss=.3),8,6) for a,c,q in ((.03,.02,'c8362b'),(-.04,.03,'7fae3f'),(.0,-.05,'e8a02e'))]
        plate(s,-5.3,F+.92,-10.5,2); mug(s,-4.4,F+.92,-10.5); put(bin_,-7.6,-7.0,0,F); mug(s,-7.2,F+.91,-D+.45)
        # bedroom
        put(bed,6.0,-11.62,-90,F,1.5,['a5493a','4f7391'][team]); put(nightstand,7.7,-12.72,-90,F); put(dresser,2.6,-D+.38,0,F,1.2); put(rug,4.0,-11.0,90,F,2.2,1.5)
        with s.at(7.86,F,-9.85,-90): frame_pic(s,'poster_hills',.55,1.6)
        # bath, laundry
        put(bathtub,2.8,-8.75,0,F); put(toilet,2.2,-6.98,180,F); put(vanity,3.7,-6.85,180,F,.75); put(washer,7.55,-7.25,-90,F); put(washer,7.55,-8.0,-90,F,'e3e5e6','4a3d33'); s.box((1.6,.04,.35),(7.7,F+1.5,-7.6),WDW,.006,yaw=90); [s.box((.14,.24,.10),(7.72,F+1.64,-7.2-i*.2),M('plain',c),.02) for i,c in enumerate(('2c62a8','d98e24','f1eee6','47a05a'))]
        # garage
        put(workbench,7.6,-3.2,-90,F,1.8); put(bike,3.75,-5.0,14,F); put(boxes,7.30,-1.65,-90,F,1); put(wire_shelf,7.42,-6.1,0,F,.9); put(crate,7.5,-.75,10,F,.5); s.box((3.2,.35,.35),(5.5,F+2.52,-.35),M('metal','d9d8d0'),.05); [s.tube([(5.5+x*1.62,F+2.45,-.2),(5.5+x*1.62,F+2.55,-3.4)],.015,IRON,6) for x in (-1,1)]
        for x,z,p in ((-5.0,-3.3,13),(.2,-3.3,11),(-5.6,-9.4,14),(-2.4,-8.3,10),(.35,-9.8,9),(2.8,-7.7,9),(6.2,-7.9,9),(4.6,-11.1,13)): round_lamp(s,x,F+H,z,.19,p)
        ceiling_panel(s,5.5,F+H,-3.2,1.3,.3,8.0,'f4f8ff')
    # inside, upstairs
    V=lambda f,x,z,yaw=0,*a,**k: put(f,x,z,yaw,F2,*a,**k)
    def pic(x,z,yaw,*a):
        with s.at(x,F2,z,yaw): frame_pic(s,*a)
    with inner(n):
        # the big bedroom, front left
        V(bed,-5.95,-5.25,0,1.6,['7a8a6a','c08a4a'][team]); V(nightstand,-7.15,-6.05); V(nightstand,-4.75,-6.05,0,False); V(rug,-5.95,-3.55,0,2.6,1.7); V(wardrobe,-7.52,-1.15,90,1.3); V(dresser,-4.22,-3.95,-90,1.2); V(plant,-4.35,-.55,0,1.2); pic(-5.95,-6.32,0,'art_sunset',.8,1.75)
        # the den next to it, with the sofa and the TV
        V(tv_stand,-2.75,-6.06); V(rug,-2.75,-4.45,0,2.2,1.6); V(coffee_table,-2.75,-4.55); V(sofa,-2.75,-3.05,180,2.0,['5c6470','7a8a6a'][team],['e8d2a0','e3b84a'][team]); V(arcade_cab,-.62,-1.45,-90,['3b3f8f','8f3b3b'][team]); V(bookcase,-3.62,-.72,90,.9,5,WDD,.55); pic(-3.82,-3.4,90,'art_shapes',.55,1.6)
        # hall
        V(rug,.62,-3.4,90,2.6,.8); V(plant,2.66,-.40,0,1.0); V(bookcase,2.70,-6.75,-90,1.0,5,WDD,.15); pic(XR-.14,-2.35,-90,'poster_hills',.55,1.45)
        # two beds, back left
        V(bed,-6.82,-8.05,90,.95,'4a9a8a'); V(bed,-6.82,-11.85,90,.95,'e0b23f'); V(nightstand,-7.62,-10.75,90); V(rug,-5.55,-9.95,0,1.9,1.9); V(desk,-4.36,-10.6,-90,1.2); V(office_chair,-5.05,-10.5,100,'3f5a72'); V(wardrobe,-4.56,-12.57,0,1.0); pic(-7.86,-8.05,90,'poster_music',.5,1.7); pic(-7.86,-11.85,90,'poster_sun',.5,1.7)
        # office
        V(desk,-3.45,-10.3,90,1.4); V(office_chair,-2.78,-10.25,-95,'2e3338'); V(bookcase,-.55,-9.1,-90,1.0,5,WDD,.7); V(bookcase,-.55,-10.2,-90,1.0,5,WDD,.35); V(rug,-1.9,-10.3,0,1.6,2.0); V(boxes,-.85,-12.35,-20,0); V(plant,-3.45,-12.35,0,1.2)
        # bathroom
        V(bathtub,1.35,-12.42,0); V(toilet,2.55,-10.4,-90); V(vanity,.12,-9.9,90,1.1); V(rug,1.2,-11.35,0,1.1,.7); V(bin_,2.6,-8.4,0,'d9d8d0',.45); V(plant,2.5,-11.55,0,.7)
        for x,z,p in ((-5.95,-3.2,14),(-2.05,-3.3,12),(.62,-1.3,10),(.62,-5.6,11),(-2.6,-7.15,7),(-5.95,-9.8,13),(-2.05,-10.4,12),(1.35,-10.4,11)): round_lamp(s,x,F2+H2,z,.19,p)
    # nobody across the street, on the other balcony or anywhere on Main Street can look at these places. Everybody faces the closest way out
    for x,z,tx,tz in ((-.6,-2.0,.9,0),(.3,-4.6,.9,0),(-1.1,-4.0,.9,0),(-3.2,-4.2,.9,0),(-6.4,-8.3,-8,-8.2),(-2.1,-10.6,-.5,-10.4),(3.6,-10.0,1.2,-11.1),(5.6,-7.6,6.2,-6.5)): s.spot(['RedSpawns','BlueSpawns'][team],x,F+.02,z,math.degrees(math.atan2(x-tx,z-tz)))
def yard(team):
    """grass, path, fences and the neighbours; same frame as the house (front at z=0)"""
    s.solid((0,-.25,-8.0),(60,.5,22.0),surf='grass'); GR=M('grass'); C=M('concrete','d2ccc0')
    c=s.floor(-30,-16,30,3,0,GR,[(-8,-13,8,0),(14.9,-11,25.9,-1),(-25.9,-11,-14.9,-1)],density=8); [s.decal(c,30+min(x*17.3,x*18.8),0,30+max(x*17.3,x*18.8),2.75,C) for x in (-1,1)]; s.decal(c,29.9+0,0,32.0,3-2.55+.3,C); s.decal(c,33.7,0,37.3,3.0,C); s.decal(c,29.9-9.2,6.0,29.9-7.9+.0,16.2,C) if False else None
    # driveway car, mailbox, bushes, trees
    put(car,5.5,8.0 if False else -40,0) if False else None
    for x in (-6.9,-5.3,-3.9): put(bush,x,.55 if x<-3.5 else .5,0,0,1.0,.75,.8,14,int(x*10)%97)
    put(hedge,-8.9,1.4,0,0,1.6,.9,.6,5); put(tree,-10.4,-2.2,0,0,6.2,2.1,11+team,False); put(bush,8.9,-.6,0,0,1.1,.9,.9,16,33); put(bbq,-3.2,-14.5,20); put(umbrella_table,-5.4,-14.6,0,0,['b5342b','2f6f9f'][team]); [put(cafe_chair,-5.4+math.cos(a)*.85,-14.6+math.sin(a)*.85,90-math.degrees(a)+180) for a in (.4,2.5,4.4)]; put(tree,3.0,-14.8,0,0,5.6,1.8,21+team,False); put(planter,8.55,-9.5,90,0,1.6,.45,.4,'a98a68',True,3)
    # low fence by the sidewalk, tall fences round the back
    for x0,x1 in ((-9.6,-.6),(2.4,3.2)): put(picket,(x0+x1)/2,2.75,0,0,x1-x0)
    for x in (-10.8,10.8):
        for z0,z1 in ((-16,-10.2),(-6.4,-.4)) if True else (): put(fence,x,(z0+z1)/2,90,0,z1-z0)
    put(fence,0,-15.9,0,0,60.0)
    for sg,k in ((-1,0),(1,1)):  # neighbours
        with s.at(sg*20.4,0,-1.0),s.into(SIDE[k+team*2]): neighbour(k+team*2)
        put(tree,sg*13.6,1.2,0,0,5.8,1.9,31+k+team*2,False); put(tree,sg*27.6,.6,0,0,6.4,2.0,41+k+team*2,False); put(hedge,sg*15.7,1.9,0,0,2.2,.8,.6,50+k)
        put(picket,sg*20.4 if False else sg*24.4,2.75,0,0,9.0)
    s.lathe([(0,0),(.05,0),(.05,1.05)],(2.0 if False else 2.75,0,2.6),TRIM,8) if False else None; s.box((.07,1.05,.07),(3.05 if False else -.95,.52,2.6),TRIM,.006); s.box((.20,.22,.42),(-.95,1.12,2.6),M('plain',['b5342b','2f6f9f'][team],gloss=.4),.04)
    for x in (-19.35,19.35): s.box((.07,1.05,.07),(x,.52,2.35),TRIM,.006); s.box((.20,.22,.42),(x,1.12,2.35),M('plain',['b5342b','2f6f9f'][team],gloss=.4),.04)
SIDE=['redleft','redright','blueleft','blueright']
def neighbour(k):
    """the smaller house next door; the team can start here too. One plan and its mirror image: kitchen and side door always face the home in the middle"""
    team=k//2; n=SIDE[k]; m=1 if k%2 else -1; W,D,H=11,10,2.75; F=.18; ry=F+H+.1; T=dict(team=1-team); y1=F+H
    c=['e6dcc4','b9c7b4','d8c3a5','c9d0d6'][k]; rc=['6b5a50','55606a','7a4f42','5d5a55'][k]; out=[M('siding',c),M('brick_tan'),M('stucco',c),M('siding',c)][k]; tc=['a8483a','5d7f9e'][team]; cur=['efe3c8','dfe6ea'][team]; b=Shell(W,D,ry,out,n,.24)
    w1=M('paint',['ebe2cf','dfe6da','eadfd0','dde5ea'][k]); w2=M('wallpaper',['efe6d6','e3ebe4','f0e6dc','e2e8ec'][k]); wk=M('subway_tile') if k in (0,3) else M('paint','e4e6de'); wb=M('subway_tile',['ffffff','dfe9e6','f2ece2','e3ebf0'][k]); w3=M('paint',['d5dbc9','dccfc0','cfd9d8','dcd6c4'][k])
    KF=M('tile_beige') if k in (0,3) else M('checker'); CP=[M('carpet','a8a08c'),M('carpet','8d9a94'),M('carpet','a3937f'),M('carpet','8b97a3')][k]; CB=['f0ebe0','d9e2d6','efe6da','dfe6e8'][k]
    win=lambda x,w=1.5,h=1.35,y=.85,**q: dict(x=x,w=w,h=h,y=F+y,kind='window',**{'curtain':cur,**q},**T); dr=lambda x,w=1.25,**q: dict(x=x,w=w,h=2.13,y=F,kind='door',style='front',color=['efe7d8','6a4636','e9e2d4','55606a'][k],**T,**q)
    X=lambda ops: [dict(q,x=m*q['x']) for q in ops]; L_=lambda l: [(m*a,m*q,mt) for a,q,mt in l]; near,far=('left','right') if m>0 else ('right','left')
    b.side('front',L_([(-5.5,1.1,w1),(1.1,5.5,w2)]),X([win(-4.35,1.5),dr(-2.35),win(-.35,1.4),win(3.3,1.8,nx=2)]),y0=0,trim=TRIM)
    b.side('back',L_([(-5.5,-.4,wk),(-.4,1.1,w1),(1.1,5.5,w3)]),X([win(-2.78,1.7,1.2,1.05,ny=1),dr(.35),win(3.2,1.6)]))
    b.side(near,[(-5.4,0,w1),(-D,-5.4,wk)],[win(-2.6,1.6),dr(-7.0),win(-8.9,1.1,1.2,1.05,ny=1)])
    b.side(far,[(-5.4,0,w2),(-7.4,-5.4,wb),(-D,-7.4,w3)],[win(-3.0,1.5),win(-6.4,.8,.65,1.55,nx=1,ny=1,curtain=None),win(-8.8,1.3)])
    R=lambda x0,z0,x1,z1,fl: room(n,min(m*x0,m*x1),z0,max(m*x0,m*x1),z1,F,fl,H)
    WF=M('wood_floor'); R(-5.5,-5.4,1.1,0,WF); R(-5.5,-D,-.4,-5.4,KF); R(-.4,-D,1.1,-5.4,WF); R(1.1,-5.4,5.5,0,CP); R(1.1,-7.4,5.5,-5.4,M('tile_grey')); R(1.1,-D,5.5,-7.4,CP)
    d8=lambda at,w=1.2,kd='door',h=2.1: dict(at=at,w=w,h=h,y=0,kind=kd,style='wood',color='f1ece0')
    def P(a,q,m1,m2,ops=()):
        L=math.hypot(q[0]-a[0],q[1]-a[1])
        if m<0: a,q=(-q[0],q[1]),(-a[0],a[1]); ops=[dict(o,at=L-o['at']) for o in ops][::-1]; m1,m2=[[(L-e,L-f,mt) for f,e,mt in l][::-1] if isinstance(l,list) else l for l in (m1,m2)]
        if a[0]==q[0]: m1,m2=m2,m1      # walls that run front to back have the left room's paint first in the list below
        part(a,q,y1,m1,m2,list(ops),n,y0=F)
    P((-5.5,-5.4),(1.1,-5.4),[(0,5.1,wk),(5.1,6.6,w1)],w1,[d8(2.9,2.2,'open',2.3),d8(5.85,1.25,'open',2.3)]); P((1.1,-5.4),(5.5,-5.4),wb,w2); P((1.1,-5.4),(1.1,0),w1,w2,[d8(1.0)])
    P((-.4,-5.4),(-.4,-D),w1,wk,[d8(1.9,1.4,'open',2.3)]); P((1.1,-5.4),(1.1,-D),[(0,2.0,wb),(2.0,4.6,w3)],w1,[d8(1.0,1.15),d8(3.45)]); P((1.1,-7.4),(5.5,-7.4),w3,wb)
    slab(-W/2,-D,W/2,0,F,.4)
    # the roof
    ov=.5; rise=2.4; q=D/2+ov; sl=math.hypot(q,rise*q/(D/2)); an=math.atan2(rise,D/2); dp=ov*rise/(D/2); RM=M('shingles',rc)
    for sg in (1,-1): o=np.array([(-W/2-ov)*sg,ry-dp+.07,-D/2+sg*q]); s.face(o,(sg,0,0),(0,math.sin(an),-sg*math.cos(an)),W+2*ov,sl,RM,density=5); s.box((W+2*ov,.21,.03),(0,ry-dp-.03,-D/2+sg*q),TRIM,.006); s.face(o+np.array([(W+2*ov)*sg,-.18,0]),(-sg,0,0),(0,math.sin(an),-sg*math.cos(an)),W+2*ov,sl,TRIM,density=3); [s.box((.05,.26,sl),(g*(W/2+ov+.015),ry+rise-(rise+dp)/2,-D/2+sg*q/2),TRIM,.006,pitch=sg*math.degrees(an)) for g in (1,-1)]
    for sg in (1,-1): x=sg*(W/2+.12); s.tris([(x,ry,0),(x,ry,-D),(x,ry+rise,-D/2),(x,ry,-D/2)],[(sg,0,0)]*4,[(0,0),(D/out.m,0),(D/2/out.m,-rise/out.m),(D/2/out.m,0)],[(0,3,2),(3,1,2)] if sg>0 else [(0,2,3),(3,2,1)],out)
    attic(-W/2-.12,W/2+.12,y1,ry,rise,D,ov); noclimb(-W/2-.6,-D-.6,W/2+.6,.6,ry+.2,ry+9)
    # shutters in the team's color, the little porch, steps and lamps
    for x,w in ((-4.35,1.5),(-.35,1.4),(3.3,1.8)): [s.box((.36,1.45,.05),(m*x+g*(w/2+.30),F+.85+.675,.15),M('paint',tc),.008) for g in (-1,1) if not (x==-.35 and g*m<0)]
    dx=-2.35*m; s.box((2.0,.18,1.25),(dx,.09,.745),M('concrete'),.01,solid='concrete'); s.box((2.46,.10,1.50),(dx,2.66,.82),TRIM,.01); s.quad([(dx-1.2,2.705,1.55),(dx+1.2,2.705,1.55),(dx+1.2,3.02,.12),(dx-1.2,3.02,.12)],M('paint',tc)); [s.tris([(dx+g*1.2,2.705,1.55),(dx+g*1.2,2.705,.12),(dx+g*1.2,3.02,.12)],[(g,0,0)]*3,[(0,0),(1,0),(1,1)],[(0,1,2) if g>0 else (0,2,1)],TRIM) for g in (-1,1)]
    for g in (-1,1): s.box((.10,2.44,.10),(dx+g*.92,.18+1.22,1.28),TRIM,.006); s.solid((dx+g*.92,1.4,1.28),(.11,2.5,.11),surf='wood')
    s.box((.16,.26,.12),(dx+m*.86,F+1.95,.19),IRON,.02); s.box((.09,.15,.09),(dx+m*.86,F+1.93,.21),M('plain','ffe7b8',glow=.5),.01); s.box((.5,.02,.8),(dx,.192,.62),M('carpet',tc),.004,yaw=90)
    sx=-5.5*m; s.box((1.0,.09,1.5),(sx-m*.62,.045,-7.0),M('concrete'),.01,solid='concrete'); s.box((1.5,.09,1.0),(.35*m,.045,-D-.62),M('concrete'),.01,solid='concrete'); s.box((.9,.06,1.6),(sx-m*.50,2.46,-7.0),TRIM,.01); s.box((1.6,.06,.9),(.35*m,2.46,-D-.50),TRIM,.01)
    s.box((.62,1.3,.62),(2.6*m,ry+rise-.15,-D/2-.9),M('brick_red'),.01,solid='concrete'); s.box((.74,.10,.74),(2.6*m,ry+rise+.55,-D/2-.9),M('concrete'),.01)
    # inside
    U=lambda f,x,z,yaw=0,*a,**q: put(f,m*x,z,m*yaw,F,*a,**q)
    with inner(n):
        fc=['7a8a6a','4d6f86','96523f','5c6470'][k]; sc=['e3b84a','e9dcc0','e8d2a0','b9c9d6'][k]
        U(rug,-3.75,-2.55,90,3.0,2.1); U(sofa,-4.86,-2.6,90,2.1,fc,sc); U(coffee_table,-3.6,-2.6,90); U(tv_stand,.72,-2.35,-90); U(bookcase,-.93,-5.17,0,.9,5,WDD,.2+k*.2); U(floor_lamp,-5.05,-.62); U(plant,-5.0,-4.85,0,1.25); U(armchair,-.1,-.95,-150,['8a4b3a','7f8f6a','4f6b7a','8a6a4a'][k]) if k in (0,3) else U(plant,.65,-.6,0,1.1)
        for nm,x,z,yw,w,y in ((['art_leaves','art_sunset','art_shapes','poster_hills'][k],-5.35,-4.35,90,.62,1.6),(['art_shapes','poster_hills','art_leaves','art_sunset'][k],.35,-9.99 if False else -5.4+.0,0,.0,1.6),(['poster_hills','art_leaves','art_sunset','art_shapes'][k],1.26,-1.6,90,.6,1.6)):
            if w:
                with s.at(m*x,F,z,m*yw): frame_pic(s,nm,w,y)
        # kitchen
        for x,q2 in ((-4.96,None),(-4.16,None),(-2.74,'sink'),(-1.94,None)):
            U(cabinet,x,-D+.44,0,.8,CB,'granite',.88,.62); q2 and sink(s_at(m*x,-D+.44),F+.90)
        U(stove,-3.45,-D+.44); U(fridge,-.96,-D+.46,0,['e4e0d2','cfd4d6','dfe2e3','c9ced1'][k]); U(wall_cabinet,-4.2 if False else -4.16,-D+.30,0,.8,CB); U(wall_cabinet,-1.56,-D+.30,0,.0 or .55,CB) if False else None
        U(table,-4.55,-5.92,0,.8,.62,.75,WDD); U(chair,-5.08,-5.92,90,WDD); U(chair,-4.02 if False else -4.55,-6.36 if False else -5.92,0,WDD) if False else None; mug(s,m*-4.4,F+.75,-5.85); plate(s,m*-4.65,F+.75,-5.95,k%3); U(bin_,-.62,-8.75); mug(s,m*-1.8,F+.91,-D+.45); U(rug,.35,-8.6,0,.9,1.6) if False else None
        # the bedroom at the front
        U(bed,3.5,-1.45,-90,1.5,['5b7f95','a5493a','7a8a6a','d0a04a'][k]); U(nightstand,5.16,-2.62,-90) if k in (0,3) else U(nightstand,5.16,-2.62,-90,False); U(dresser,3.9,-5.02,0,1.2); U(rug,2.9,-3.6,0,1.9,1.4); U(wardrobe,5.05,-4.45,-90,1.1) if False else None
        # bathroom
        U(bathtub,5.0,-6.4,-90); U(toilet,3.72,-5.9,180); U(vanity,2.6,-5.76,180,.8)
        # the small room at the back
        U(bed,3.5,-8.02,-90,.95,['c8553d','4a9a8a','e0b23f','7d6aa8'][k]); U(desk,2.55,-9.62,0,1.2) if False else U(desk,3.2,-9.60,0,1.2); U(office_chair,3.1,-8.98 if False else -9.05,170,['2e3338','8a3d34','3f5a72','5b6166'][k]) if False else None
        with s.at(m*5.36,F,-7.95 if False else -9.68,m*-90): frame_pic(s,['poster_music','poster_sun','poster_music','poster_sun'][k],.42,1.6) if False else None
        for x,z,p in ((-2.3,-2.8,13),(-2.9,-7.6,13),(.35,-7.6,8),(3.0,-3.0,12),(3.1,-6.4,8),(3.1,-8.75,10)): round_lamp(s,m*x,y1,z,.19,p)
    for x,z,yw in ((-2.3,-1.7,180),(-1.3,-3.2,180),(-2.6,-4.3,180),(-2.6,-7.2,90),(-1.5,-8.4,90),(.35,-8.7,0),(3.0,-4.15,90),(1.95,-8.9,90)): s.spot(['RedSpawns','BlueSpawns'][team]+'23'[k%2],m*x,F+.02,z,yw if yw in (0,180) else m*yw)
# ================================================================= the market
def market():
    n='market'; W,D,H=22,15.5,3.25; gr='2f7d4a'; b=Shell(W,D,4.55,M('brick_tan'),n); wl=M('paint','e9e4d6'); wk=M('paint','cfcdc4'); fr=M('metal','3f5a4a'); low=M('concrete','cfc9bc')
    SF=lambda x,w: dict(x=x,w=w,y=0,h=2.75,kind='shop',nx=max(2,round(w/1.7)),low=.55,top=.50,frame=fr,panel=low,trim=False,jamb=fr)
    b.side('front',[(-W/2,W/2,wl)],[SF(-8.0,4.8),dict(x=-3.6,w=1.9,h=2.75,dh=2.2,kind='door',style='glass',double=True,color='3f5a4a',trim=False,frame=fr,jamb=fr),SF(1.4,5.2),SF(7.6,5.8)])
    b.side('right',[(-11.5,0,wl),(-D,-11.5,wk)],[dict(x=-4.4,w=1.25,h=2.15,kind='door',style='front',color=gr),dict(x=-13.4,w=.9,h=.55,y=2.1,kind='window',nx=1,ny=1)])
    b.side('left',[(-11.5,0,wl),(-D,-11.5,wk)],[dict(x=-3.0,w=2.4,h=1.55,y=.9,kind='window',nx=3,ny=1),dict(x=-12.9,w=1.25,h=2.15,kind='door',style='metal',color='7a8085')])
    b.side('back',[(-W/2,W/2,wk)],[dict(x=6.0,w=1.25,h=2.15,kind='door',style='metal',color='7a8085'),dict(x=-7.5,w=1.6,h=.7,y=1.95,kind='window',nx=2,ny=1)])
    room(n,-W/2,-11.5,W/2,0,0,M('tile_beige','f4f0e6'),H,M('ceiling_tile')); room(n,-W/2,-D,W/2,-11.5,0,M('concrete'),H)
    part((-W/2,-11.5),(W/2,-11.5),H,wk,wl,[dict(at=2.0,w=1.7,h=2.2,kind='door',style='swing',double=True,color='c9cdd0'),dict(at=16.9,w=1.25,h=2.15,kind='door',style='swing',color='c9cdd0')],n)
    slab(-W/2,-D,W/2,0,0,.4,surf='tile'); flat_roof(s,-W/2,-D,W/2,0,3.5,M('roof_gravel'),b.out,M('concrete'),0)
    for a,c in (((-W/2,-D),(W/2,-D)),((W/2,-D),(W/2,0)),((W/2,0),(-W/2,0)),((-W/2,0),(-W/2,-D))): wall(s,a,c,3.5,4.55,b.t,None,M('brick_tan'),density=5)
    for cx,cz,w,d in ((0,-D,W+.42,.42),(0,0,W+.42,.42),(-W/2,-D/2,.42,D-.4),(W/2,-D/2,.42,D-.4)): s.box((w,.12,d),(cx,4.61,cz),M('concrete'),.02)
    noclimb(-W/2-.2,-D-.2,W/2+.2,.2,4.6); roof_stuff(W,D,3.5,2)
    s.box((W-1.0,.95,.16),(0,3.72,.20),M('plain',gr,gloss=.3),.02); s.box((W-.9,.05,.22),(0,4.22,.20),M('plain','f4efe0'),.006); s.box((W-.9,.05,.22),(0,3.22,.20),M('plain','f4efe0'),.006); letters(s,'FRESH MART','righteous',.80,.09,M('plain','fbf6e6'),M('plain','d9d2be'),(-3.0,3.70,.33),glow=.35); letters(s,'GROCERIES  ·  DELI  ·  COLD DRINKS','bebas-neue',.34,.04,M('plain','f2c14a'),M('plain','b98a2e'),(6.2,3.70,.31),glow=.2)
    awning(s,-8.0,3.12,.24,4.9,1.1,.5,gr,'f3efe0'); awning(s,4.5,3.12,.24,11.8,1.1,.5,gr,'f3efe0'); s.sign('sale',.8,(3.0,1.7,.09),back=WHITE); s.sign('open',.5,(-2.2,1.9,.10),glow=.8,back=BLACK); pipes(W/2-.4,-D,4.4,180)
    put(produce,-9.3,.75,0,0,1.7,0); put(produce,-7.3,.75,0,0,1.7,1); put(vending,9.8,.62); put(vending,8.8,.62,0,0,'2c62a8')
    with inner(n):
        for i,x in enumerate((-6.4,-3.1,.2,3.5)): 
            for j,z in enumerate((-5.6,-8.05)): put(gondola,x,z,90,0,2.4,1.55,'goods',.17*i+.31*j,True,None)
            s.sign(['snacks','fresh','snacks','dairy'][i],1.5,(x,2.55,-6.8),back=WHITE); s.sign(['snacks','fresh','snacks','dairy'][i],1.5,(x,2.55,-6.8),yaw=180)
        put(gondola,-W/2+.42,-7.4,90,0,4.8,1.9,'goods',.4,False); put(cooler,-4.6,-11.05,0,0,4,.1); put(cooler,-1.4 if False else -1.35,-11.05,0,0,4,.6); put(cooler,1.9,-11.05,0,0,4,.3); put(cooler,W/2-.42,-8.6,-90,0,3,.8,'3f8a5a'); put(gondola,W/2-.42,-1.9,-90,0,2.4,1.55,'books',.2,False)
        put(produce,-8.4,-2.2,0,0,1.8,2); put(produce,-6.2,-2.2,0,0,1.8,0); put(checkout,2.6,-2.3); put(checkout,5.4,-2.3); put(register,2.55,-3.0,90,.89); put(register,5.35,-3.0,90,.89); put(gondola,4.0,-1.25,0,0,1.0,1.1,'goods',.7); put(bin_,8.2,-.7); put(plant,-10.4,-.7,0,0,1.2)
        for x in (-8.4,-4.75,-1.45,1.85,5.4,8.6): 
            for z in (-2.6,-6.0,-9.4): ceiling_panel(s,x,H,z,.3,1.3,7.0,'f6f8ff')
        # storage
        for x in (-9.6,-3.6,-2.2,2.4): put(wire_shelf,x if x!=-9.6 else -4.98,-D+.4)
        put(pallet,-1.0,-13.0,8); put(boxes,-1.2,-12.9,0,.14,2); put(pallet,3.9,-12.6,-6); put(boxes,3.8,-12.7,0,.14,0); put(boxes,9.6,-12.3,0,0,1); put(crate,9.9,-14.7,8); put(crate,9.3,-14.8,-12); put(crate,9.6,-14.7,20,.5); put(steel_table,-8.4,-14.9,0,0,2.0,.62); put(fridge,-10.5,-14.4,90,0,'c9ced1',2.05); put(office_chair,-7.2,-13.6,150)
        for x in (-8.0,-2.0,4.0,9.0): ceiling_panel(s,x,H,-13.4,1.3,.3,6.5,'f4f8ff')
    s.spot('HealthPacks',8.0,0,-13.6)
# ================================================================= two floors: books below a flat / records below an office
def twostory(k):
    n=['books','records'][k]; W,D=12,15.5; H1,H2=3.2,2.8; F2=H1+.3; T=F2+H2+.2; out=[M('brick_red'),M('brick_dark')][k]; b=Shell(W,D,T+.9,out,n); w1=M('paint',['e2d6bd','7d8d96'][k]); w2=M('paint',['f0efe2','e3dfd3'][k]); col=['4b3557','c9772e'][k]; fr=M('paint',['3f2f4a','23282c'][k]); ST=M('concrete','d9d1c0')
    up=lambda x,w=1.5: dict(x=x,w=w,h=1.65,y=F2+.75,kind='window',trim=True,curtain=['a5493a',None][k],blinds=[0,.4][k],nx=2,ny=2)
    shop=[dict(x=-1.9,w=6.6,y=0,h=2.7,kind='shop',nx=4,low=.6,top=.5,frame=fr,panel=fr,trim=False,jamb=fr),dict(x=3.6,w=1.35,h=2.7,dh=2.15,y=0,kind='door',style='glass',color=['3f2f4a','23282c'][k],trim=False,frame=fr,jamb=fr)]
    b.side('front',None,shop+[up(-3.6),up(0),up(3.6)]); b.side('back',None,[dict(x=-2.6,w=1.25,h=2.15,y=0,kind='door',style='metal',color='6b6f73'),dict(x=-4.4,w=1.2,h=2.1,y=F2,kind='door',style='metal',color='6b6f73',right=True),up(1.2,1.2)]); b.side('left',None,[up(-3.2),up(-11.6,1.2)]); b.side('right',None,[up(-3.2),dict(x=-3.4,w=2.2,h=1.5,y=.9,kind='window',nx=2,ny=1,frame=fr)])
    # the walls again from the inside, floor by floor
    with inner(n):
        W2=W/2; t=b.t
        def ins(y0,y1,m,ops):
            for which,o in ops.items():
                A={'back':((-W2,-D),(W2,-D),lambda q:q+W2),'right':((W2,-D),(W2,0),lambda q:q+D),'front':((W2,0),(-W2,0),lambda q:W2-q),'left':((-W2,0),(-W2,-D),lambda q:-q)}[which]; L=math.hypot(A[1][0]-A[0][0],A[1][1]-A[0][1]); e=np.array([(A[1][0]-A[0][0])/L,0,(A[1][1]-A[0][1])/L]); nn=np.cross([0,1,0],e); O=np.array([A[0][0],0,A[0][1]]); R=[(A[2](q['x'])-q['w']/2-t/2,max(q['y']-y0,0),A[2](q['x'])+q['w']/2-t/2,q['y']+q['h']-y0) for q in o]
                s.face(O+e*t/2-nn*t/2+np.array([0,y0,0]),e,(0,1,0),L-t,y1-y0,m,R); x=0
                for c0,c1 in sorted([(r[0]-.08,r[2]+.08) for r in R if r[1]<.05])+[(L-t,L-t)]:
                    if c0-x>.05: s.box((c0-x,.11,.018),tuple(O+e*(t/2+(x+c0)/2)+np.array([0,y0+.055,0])-nn*(t/2+.009)),BASEB[2],.006,math.degrees(math.atan2(-e[2],e[0])))
                    x=max(x,c1)
        ins(0,H1,w1,dict(front=shop,back=[dict(x=-2.6,w=1.25,h=2.15,y=0)],left=[],right=[dict(x=-3.4,w=2.2,h=1.5,y=.9)])); ins(F2,F2+H2,w2,dict(front=[up(-3.6),up(0),up(3.6)],back=[dict(x=-4.4,w=1.2,h=2.1,y=F2),up(1.2,1.2)],left=[up(-3.2),up(-11.6,1.2)],right=[up(-3.2)]))
    hole=(4.35,-13.3,5.87,-8.55); fl=[M('wood_floor_dark'),M('concrete','9a958c')][k]
    with inner(n):
        s.floor(-W2,-D,W2,0,.005,fl); s.ceil(-W2,-D,W2,0,H1,M('paint','ece8dc'),[hole]); s.floor(-W2,-D,W2,0,F2+.005,[M('wood_floor'),M('carpet','7f8c8f')][k],[hole]); s.ceil(-W2,-D,W2,0,F2+H2,M('paint','f1ede2'))
        for a,c in (((hole[0],hole[1]),(hole[2],hole[1])),((hole[0],hole[3]),(hole[0],hole[1])),((hole[2],hole[3]),(hole[0],hole[3]))): L=math.hypot(c[0]-a[0],c[1]-a[1]); e=np.array([(c[0]-a[0])/L,0,(c[1]-a[1])/L]); s.face(np.array([a[0],H1,a[1]]),e,(0,1,0),L,.305,TRIM)
        s.face((hole[2],H1-.01,hole[1]),(0,0,1),(0,1,0),hole[3]-hole[1],.32,w1) # the outside wall between the two floors, next to the stairs
        stairs(s,5.11,0,-8.55,1.42,F2,4.75,0,[WDD,M('metal','6d7276')][k],[M('paint','efe9dc'),M('metal','55595d')][k],rail=([WDD,IRON][k],(-1,))); rail(s,[(4.35,-13.3),(4.35,-8.55),(5.87,-8.55)],F2,[WDD,IRON][k],.95)
        part((4.35,-8.5),(4.35,-13.2),2.4 if False else 1.2,w1,w1,(),n,.10) if False else None
    slab(-W2,-D,W2,0,0,.4,surf='wood'); slab(-W2,-D,W2,0,F2,.3,[hole]); flat_roof(s,-W2,-D,W2,0,T,M('roof_gravel'),out,ST,0)
    for a,c in (((-W2,-D),(W2,-D)),((W2,-D),(W2,0)),((W2,0),(-W2,0)),((-W2,0),(-W2,-D))): wall(s,a,c,T,T+.9,b.t,None,out,density=5)
    for cx,cz,w,d in ((0,-D,W+.42,.42),(-W2,-D/2,.42,D-.4),(W2,-D/2,.42,D-.4)): s.box((w,.12,d),(cx,T+.96,cz),ST,.02)
    cornice(s,(W2,0),(-W2,0),T+.38,ST); noclimb(-W2-.2,-D-.2,W2+.2,.2,T+.9); roof_stuff(W,D,T,3+k); s.box((W+.10,.16,.10),(0,F2-.05,.17),ST,.012)
    shopfront_trim(W,2.74,M('paint',col),.52); letters(s,['PAGE TURNER BOOKS','SECOND SPIN RECORDS'][k],['alfa-slab-one','righteous'][k],.40 if k==0 else .46,.06,M('plain','f7ecd0'),M('plain','b9ab86'),(-.6 if k==0 else -.2,3.0,.26),glow=.2)
    # outside stairs at the back
    with s.at(0,0,-D-.13):
        m=IRON; s.box((1.7,.06,1.25),(-4.4,F2-.03,-.66),M('metal','5b6166'),.004); s.solid((-4.4,F2-.06,-.66),(1.7,.12,1.25),surf='metal'); stairs(s,.75+.05,0,-.68,1.15,F2,4.35,90,M('metal','5b6166'),M('metal','4a4f54'),rail=(m,(-1,1)),solid='metal',wall_side=(-1,)); rail(s,[(-5.25,-1.27),(-3.55,-1.27)],F2,m,.95) ; rail(s,[(-5.25,-.05),(-5.25,-1.27)],F2,m,.95); [s.box((.07,F2-.05,.07),(x,(F2-.05)/2,-1.22),m,.004) for x in (-5.2,-3.6)]
    pipes(W2-.5,-D,T,180); s.box((.5,.7,.2),(4.2,1.4,-D-.23),M('metal','8d9295'),.01)
    with inner(n):
        if k==0:
            for x in (-5.65,): [put(bookcase,x,z,90,0,1.2,6,WDD,.13*i) for i,z in enumerate((-2.6,-3.85,-5.1,-6.35,-7.6,-8.85))]
            for i,x in enumerate((-3.4,-1.4 if False else -.7)): [put(bookcase,x,z,90,0,1.3,4,WDD,.21*i+.1*j,.55,True) for j,z in enumerate((-6.3,-7.65,-9.0))]
            [put(bookcase,x,-D+.30,0,0,1.2,6,WDD,.3+x) for x in (.4,1.65,2.9)]; put(bookcase,2.0,-6.4,90,0,1.2,3,WDD,.5,.5,True) if False else None
            put(counter,3.6,-5.2,90,0,1.9,.65,1.0,M('wood','8a5c3c'),WDD,False); put(register,3.55,-5.5,90,1.03); put(stool,4.55,-5.2,0,0,'4b3557')
            put(table,-3.2,-3.0,0,0,1.5,.8,.72,WDD); put(table,.4,-3.0,0,0,1.3,.8,.72,WDD); g=np.random.default_rng(5); [s.box((.17,.03+.012*(i%3),.24),(cx+(i%4-1.5)*.27,.74+.02,-3.0+(i//4-.5)*.34),M('plain',['7c2f2a','2f4a6b','3d5a3f','c2a878','a14b2e','4b3557'][i%6],gloss=.3),.003,yaw=g.uniform(-14,14)) for cx in (-3.2,.4) for i in range(8)]; s.sign('new_books',1.3,(-3.2,2.35,-.9),back=WHITE); s.sign('new_books',1.3,(-3.2,2.35,-.9),yaw=180)
            put(armchair,1.7 if False else 2.3,-10.6,-40,0,'6d7f52'); put(armchair,.8,-11.9,25,0,'8a4b3a'); put(floor_lamp,2.9,-11.7); put(rug,1.5,-11.2,0,0,2.4,1.8); put(plant,-5.4,-.8,0,0,1.3); put(plant,5.3,-.7,0,0,1.1)
            # flat above
            put(sofa,-2.8,-4.9,0,F2,1.9,'6b7f5e','d98e4a') if False else put(sofa,-3.2,-1.0,180,F2,1.9,'6b7f5e','d98e4a'); put(coffee_table,-3.2,-2.5,0,F2); put(tv_stand,-3.2,-4.75,0,F2); put(rug,-3.2,-2.6,0,F2,2.8,1.9); put(floor_lamp,-5.4,-.8,0,F2); put(bookcase,-5.62,-5.9,90,F2,1.0,5,WDD,.6); put(round_table,1.6,-1.7,0,F2,.50,.75); [put(chair,1.6+math.cos(a)*.75,-1.7+math.sin(a)*.75,-math.degrees(a)-90,F2,WDD) for a in (.2,2.3,4.3)]
            for x in (4.6,3.8,3.0): put(cabinet,x,-5.35 if False else -7.95,180 if False else 0,F2,.8,'e6e0d0','granite',.88,.6) if False else None
            [put(cabinet,5.55,z,-90,F2,.8,'dfe3d6','granite',.88,.62) for z in (-5.0,-5.8)]; put(stove,5.55,-6.5,-90,F2); put(fridge,5.5,-7.3,-90,F2,'e4e0d2'); sink(s_at(5.55,-5.4),F2+.9) if False else None
            put(bed,-4.6 if False else -4.0,-10.4,90,F2,1.5,'a87b4a'); put(nightstand,-5.6,-9.1,90,F2); put(wardrobe,-.4,-D+.45,0,F2,1.3); put(desk,2.9,-D+.5,0,F2,1.2); put(office_chair,2.8,-14.3,170,F2); put(plant,3.7,-.8,0,F2,1.1); put(dresser,.55,-9.6,-90,F2,1.1); put(rug,-3.2,-10.6,0,F2,2.4,2.6); put(armchair,-.9,-2.4,-70,F2,'8a4b3a'); put(plant,-5.45,-6.9,0,F2,1.2)
            put(counter,2.6,-5.4,90,F2,1.9,.62,.92,M('paint','dfe3d6'),M('granite'),False); [put(stool,1.75,z,0,F2,'b5342b',.62) for z in (-4.8,-5.9)]; plate(s_at(2.6,-4.9),F2+.94) if False else None
            with s.at(0,F2,0): part((-W/2+.13,-7.45),(1.35,-7.45),H2,w2,w2,[dict(at=4.6,w=1.25,h=2.1,kind='open')],n,.12); s.box((.022,H2,.135),(1.357,H2/2,-7.45),TRIM,0)
            with s.at(-3.2,F2,-7.45+.075): frame_pic(s,'art_shapes',.9,1.5,'2b2622')
        else:
            [put(record_bin,x,z,90 if False else 0,0,1.6) for x in (-4.0,-1.6) for z in (-3.2,-5.2,-7.2,-9.2)]; [put(gondola,-W2+.42,z,90,0,2.3,1.95,'books',.2+z,False) for z in (-12.4,)]; put(counter,3.7,-5.3,90,0,2.2,.65,1.0,M('panelling','c9772e'),M('wood','3c2f28'),False); put(register,3.65,-5.8,90,1.03); s.lathe([(0,0),(.17,0),(.17,.012),(0,.014)],(3.7,1.075,-4.8),BLACK,20); s.box((.44,.05,.36),(3.7,1.05,-4.8),WDK,.01,yaw=90); s.lathe([(0,0),(.05,0),(.05,.002),(0,.002)],(3.7,1.09,-4.8),M('plain','d6402f'),12)
            for i,nm in enumerate(('poster_music','art_shapes','poster_sun','poster_hills')):
                with s.at(-W2+.14,0,-2.0-i*2.2,90): frame_pic(s,nm,.8,1.95,'1c1e21')
            s.sign('records',1.9,(-2.8,2.6,-4.2),back=BLACK); s.sign('records',1.9,(-2.8,2.6,-4.2),yaw=180); put(arcade_cab,-5.3,-14.6 if False else -10.7,90,0); put(arcade_cab,1.0,-D+.52,0,0,'a03a5f'); put(sofa,2.2 if False else 1.4,-11.6,-90,0,1.7,'8a3f3a','e3b84a'); put(rug,.2,-11.6,90,0,2.2,1.5); put(plant,5.3,-.7,0,0,1.2); put(jukebox,2.6,-D+.45); put(boxes,-4.6,-14.6,0,0,1) if False else None
            [put(desk,x,z,yw,F2,1.4) for x,z,yw in ((-4.2,-2.0,0),(-1.6,-2.0,0),(-4.2,-5.2,0),(-1.6,-5.2,0))]; [put(office_chair,x,z,170,F2) for x,z in ((-4.3,-1.2),(-1.5,-1.2),(-4.1,-4.4),(-1.7,-4.4))]; put(table,-3.0,-10.6,0,F2,2.6,1.2,.74,WDD); [put(office_chair,-3.0+x,-10.6+z,180 if z>0 else 0,F2,'3f5a72') for x in (-.75,.2) for z in (-1.0,1.0)]; put(wire_shelf,2.6,-D+.4,0,F2); put(cabinet,5.5,-2.4,-90,F2,1.2,'d9d6cc','marble'); put(vending,5.4,-4.6,-90,F2); put(plant,2.6,-.8,0,F2,1.2); put(plant,-5.4,-8.2,0,F2,1.3); put(bookcase,-5.62,-6.9,90,F2,1.1,4,WDD,.4) if False else None
            with s.at(-W2+.14,F2,-10.6,90): s.box((2.0,1.1,.03),(0,1.55,.02),WHITE,.01); [s.box((.5+.2*(i%3),.015,.005),(-.5+.1*i,1.85-i*.12,.04),M('plain',['2f5f9e','c0322b','2f7d4a'][i%3]),0) for i in range(5)]
        for x in (-4.0,-1.2,2.0): 
            for z in (-3.0,-8.0,-12.6): ceiling_panel(s,x,H1,z,1.0,.3,[7.0,6.0][k],['fff0d8','fff2e0'][k])
        for x,z in ((-3.2,-2.8),(1.8,-1.9),(-3.6,-10.6),(2.0,-13.4),(3.4,-6.0),(0.2,-5.2)): round_lamp(s,x,F2+H2,z,.2,34) if k==0 else ceiling_panel(s,x,F2+H2,z,1.2,.6,10.0,'f4f8ff')
    s.spot('HealthPacks',-1.2 if k==0 else 1.4,F2,-8.0 if k==0 else -8.6)
# ================================================================= corner shops
def smallshop(k):
    n=['laundry','coffee'][k]; W,D,H=14,15.5,3.2; out=[M('stucco','bfd4d2'),M('brick_white')][k]; b=Shell(W,D,4.3,out,n); wl=[M('subway_tile','dff0ee'),M('panelling','d8c7a8')][k]; wk=M('paint','d8d4c8'); fr=[M('metal','c4c9cc'),M('paint','2f3a36')][k]; low=[M('subway_tile','5fa3ad'),M('paint','2f3a36')][k]; col=['2b8ca3','2f3a36'][k]
    SF=lambda x,w: dict(x=x,w=w,y=0,h=2.7,kind='shop',nx=max(2,round(w/1.7)),low=.55,top=.5,frame=fr,panel=low,trim=False,jamb=fr)
    b.side('front',[(-W/2,W/2,wl)],[SF(-3.2,6.4),dict(x=2.0,w=1.35,h=2.7,dh=2.15,kind='door',style='glass',color=['c4c9cc','2f3a36'][k],trim=False,frame=fr,jamb=fr),SF(4.8,3.0)])
    b.side('right',[(-11,0,wl),(-D,-11,wk)],[SF(-2.8,3.6),dict(x=-8.0,w=1.25,h=2.15,kind='door',style='front',color=col)]); b.side('left',[(-11,0,wl),(-D,-11,wk)],[dict(x=-13.2,w=1.25,h=2.15,kind='door',style='metal',color='7a8085')]); b.side('back',[(-W/2,W/2,wk)],[dict(x=4.0,w=1.25,h=2.15,kind='door',style='metal',color='7a8085'),dict(x=-3.0,w=1.6,h=.7,y=1.95,kind='window',nx=2,ny=1)])
    room(n,-W/2,-11,W/2,0,0,[M('checker','bfe0e4'),M('wood_floor')][k],H,M('ceiling_tile') if k==0 else M('paint','ece6d8')); room(n,-W/2,-D,W/2,-11,0,M('concrete'),H)
    part((-W/2,-11),(W/2,-11),H,wk,wl,[dict(at=2.4,w=1.25,h=2.1,kind='door',style='wood',color=['5fa3ad','6b4a35'][k]),dict(at=11.6,w=1.25,h=2.1,kind='door',style='wood',color=['5fa3ad','6b4a35'][k])],n)
    slab(-W/2,-D,W/2,0,0,.4,surf='tile' if k==0 else 'wood'); flat_roof(s,-W/2,-D,W/2,0,3.45,M('roof_gravel'),out,M('concrete'),0)
    for a,c in (((-W/2,-D),(W/2,-D)),((W/2,-D),(W/2,0)),((W/2,0),(-W/2,0)),((-W/2,0),(-W/2,-D))): wall(s,a,c,3.45,4.3,b.t,None,out,density=5)
    for cx,cz,w,d in ((0,-D,W+.42,.42),(0,0,W+.42,.42),(-W/2,-D/2,.42,D-.4),(W/2,-D/2,.42,D-.4)): s.box((w,.12,d),(cx,4.36,cz),M('concrete'),.02)
    noclimb(-W/2-.2,-D-.2,W/2+.2,.2,4.35); roof_stuff(W,D,3.45,7+k); shopfront_trim(W,2.80,M('plain',col,gloss=.3),.62)
    if k==0: letters(s,'SPIN CYCLE','righteous',.52,.07,M('plain','fdfbf0'),M('plain','bcd9dc'),(-2.6,3.12,.27),glow=.4); s.sign('wash',2.4,(4.6,3.10,.24)); [s.tube([(-6.1+.30*math.cos(a),3.12+.30*math.sin(a),.25) for a in np.linspace(0,6.283,21)],.035,M('plain','8fe0ee',glow=.7),7,False)]
    else: letters(s,'Daily Grind','pacifico',.62,.06,M('plain','f6e6c8'),M('plain','a88d5f'),(-3.2,3.14,.27),glow=.25); letters(s,'COFFEE','bebas-neue',.46,.05,M('plain','e0a24a'),M('plain','8a5f22'),(4.6,3.12,.27),glow=.25)
    awning(s,-3.2,2.74 if False else 2.78,.24,6.5,1.05,.45,['2b8ca3','2f3a36'][k],'f3efe0'); s.sign('open',.45,(2.95,1.95,.09),glow=.8,back=BLACK); pipes(-W/2+.4,-D,4.2,180)
    with inner(n):
        if k==0:
            [put(washer,-W/2+.50,z,90) for z in np.arange(-10.3,-2.2,.74)]; [put(dryers,x,-10.6) for x in np.arange(-2.6,2.0,.74)]; [put(washer,x,-6.2+q*.36,0 if q>0 else 180) for x in np.arange(-3.2,1.1,.74) for q in (-1,1)]; s.box((5.0,.04,1.5),(-1.0,1.02,-6.2),WHITE,.01); put(table,3.9,-6.0,90,0,2.2,.9,.85,WHITE); [s.box((.34,.05+.02*(i%2),.26),(3.8+(i%2)*.2,.88+.03*(i//2),-6.6+(i%3)*.42),M('fabric',['c8553f','5b7f95','e9dcc0','7f8f6a'][i%4]),.02) for i in range(6)]
            put(bench,-1.2,-1.0,180,0,2.2) ; put(bench,-4.2,-1.0,180,0,1.6); put(vending,6.45,-4.95 if False else -5.9,-90) if False else None; put(vending,6.4,-9.9,-90); put(plant,.7,-.7,0,0,1.2); put(bin_,3.3,-.7); s.sign('wash',2.4,(-1.0,2.5,-10.9),glow=.25); wall_clock(s,.45,(3.0,2.4,-10.9)); [s.lathe([(.22,.0),(.30,.38),(.28,.38),(.20,.03),(0,.03)],(x,0,z),M('plain',c),14) for x,z,c in ((2.6,-4.0,'e8e2d0'),(-4.6,-3.9,'4f8fa8'))]
        else:
            put(counter,-2.4,-8.2,0,0,5.0,.70,1.05,M('panelling','2f4a44'),WDD,False); espresso(s_at(-3.8,-8.2),1.075); put(pastry_case,-1.2,-8.05,0,0,1.5,1.25) if False else None; put(register,-1.6,-8.2,180,1.075); put(pastry_case,1.0,-8.2,0,0,1.5); [put(cabinet,x,-10.68,0,0,1.2,'6b4a35','marble',.9,.55) for x in (-4.4 if False else -3.4,-2.2,-1.0,.2,1.4)]; s.sign('coffee_menu',1.0,(-2.9,2.30,-10.91),glow=.2,back=WDK,h=1.25); s.sign('coffee_menu',1.0,(-1.6,2.30,-10.91),glow=.2,back=WDK,h=1.25); [mug(s,-3.2+i*.14,.93,-10.6,'e0a24a' if i%3==0 else 'f1eee6') for i in range(9)]; [s.box((2.4,.03,.22),(1.0,y,-10.8),WDD,.004) for y in (1.55,1.95)]; [s.lathe([(0,0),(.045,0),(.045,.16),(.03,.19),(0,.19)],(-.1+i*.17,1.565+.40*(i%2),-10.8),M('plain',['7a3f22','c98a42','3f6f5a'][i%3],gloss=.6),10) for i in range(13)]
            for x,z in ((-5.4,-1.7),(-3.0,-1.7),(-.6,-1.7),(-5.4,-4.4),(-2.6,-4.6)): put(round_table,x,z,0,0,.40,.74,WDD); [put(cafe_chair,x+math.cos(a)*.72,z+math.sin(a)*.72,-math.degrees(a)-90) for a in (.5+x,.5+x+3.14)]; mug(s,x+.12,.745,z+.05)
            put(sofa,5.9,-5.0 if False else -5.6,-90,0,1.8,'7f5a3f','c98a42'); put(coffee_table,4.6,-5.6,90); put(armchair,3.4 if False else 4.4,-3.9 if False else -3.6,190 if False else 170,0,'4f6b5a'); put(rug,4.8,-5.4,90,0,2.8,2.0); put(bookcase,6.70,-9.7 if False else -10.0,-90,0,1.2,5,WDD,.4) if False else None; put(floor_lamp,6.3,-4.3 if False else -7.0); put(plant,.6,-.7,0,0,1.3); put(plant,6.3,-.8,0,0,1.0)
            for i,nm in enumerate(('art_leaves','art_sunset')):
                with s.at(-W/2+.14,0,-3.0-i*3.0,90): frame_pic(s,nm,1.1,1.75)
            [pendant(s_at(x,-8.2),H,.85,'e0a24a',9.0) for x in (-4.0,-2.4,-.8,.8)]
        for x in (-4.6,-.6,3.6): 
            for z in ((-3.0,-8.0) if k==0 else (-2.6,-5.6)): ceiling_panel(s,x,H,z,1.2,.6,8.0,'f2f8ff') if k==0 else round_lamp(s,x,H,z,.22,12)
        put(wire_shelf,-1.6,-D+.4); put(wire_shelf,0,-D+.4); put(boxes,6.0,-14.7,0,0,1); put(boxes,1.9,-12.0,0,0,0); put(crate,6.4,-11.8); put(steel_table,-5.4 if False else -4.6,-14.95,0,0,1.8,.62)
        for x in (-4.0,2.0): ceiling_panel(s,x,H,-13.2,1.2,.3,7.0,'f4f8ff')
    s.spot('HealthPacks',-3.4,0,-13.2)
    if k==1: [(put(umbrella_table,x,1.45,0,0,'2f5a4a'),[put(cafe_chair,x+math.cos(a)*.8,1.45+math.sin(a)*.8,-math.degrees(a)-90) for a in (.3,3.0)]) for x in (-5.2,-1.6)]
    else: put(news_box,.6,.55); put(bench,-3.4,.75,0,0,1.8)
# ================================================================= streets
CARC=['8a2f2b','2f5f86','3c4a42','c9c6bc','23282d','b9782e','5a6b74','7a8f6a','d8d4c8','4b3557']
def street_half(k):
    AS=M('asphalt'); SW=M('sidewalk'); CU=M('concrete','c9c4b8'); Y=M('plain','d9a82e'); W_=M('plain','e4e1d8'); AL=M('concrete','a8a49b'); LA=M('asphalt','e8e4dc'); s.density=12
    with s.into('road%d'%k):
        a=s.face((-37,0,30),(1,0,0),(0,0,-1),7,60,AS); r=s.floor(-30,-4.5,30,0,0,AS)
        s.decal(r,2.2,.07,57.8,.17,Y)
        for z in list(np.arange(-29,-9.5,3.0))+list(np.arange(9.5,28,3.0)): s.decal(a,3.44,30-z-1.6,3.56,30-z,Y)
        for i in range(5): s.decal(r,2.6,.35+i*.9,5.0,.80+i*.9,W_)   # crossing over Main Street
        for i in range(4): s.decal(r,31.6+0,.35+i*1.05,34.4,.85+i*1.05,W_)
        for i in range(8): s.decal(a,.25+i*.85,36.2,.70+i*.85,38.6,W_); s.decal(a,.25+i*.85,21.4,.70+i*.85,23.8,W_)
        s.decal(r,5.5,.3,5.8,4.3,W_); s.decal(a,3.7,20.6,6.8,20.9,W_); s.decal(a,.2,39.1,3.3,39.4,W_)
        for x in np.arange(-24.5,26,5.6):
            if not (-1<x<6): s.decal(r,x+30,2.3,x+30.10,4.45,W_)
        g=np.random.default_rng(60+k)
        for i in range(7): x=g.uniform(3,55); z=g.uniform(.4,3); s.decal(r,x,z,x+g.uniform(1.2,3.4),z+g.uniform(.7,1.5),M('asphalt','9a9a9a'),.004)
        for i in range(6): x=g.uniform(.5,5); z=g.uniform(3,55); s.decal(a,x,z,x+g.uniform(.8,2.0),z+g.uniform(1.2,3.5),M('asphalt','9a9a9a'),.004)
        for x,z in ((-14,-1.4),(12,-2.2),(-33.6,-14),(-34.4,12)): s.cyl(.34,.012,(x,0,z),M('metal','55585a'),18,bevel=.004); [s.box((.5,.006,.03),(x,.013,z+q),M('metal','3b3e40'),.001) for q in (-.16,-.08,0,.08,.16)]
        for x,z in ((-26.5,-4.35),(26.5,-4.35)): s.box((.7,.02,.28),(x,.004,z),M('metal','3b3e40'),.004); [s.box((.03,.012,.26),(x-.3+i*.075,.012,z),M('plain','141517'),.001) for i in range(9)]
        s.floor(-28,-7.5,28,-4.5,G,SW,uvo=(0,0)); s.floor(-39,-30,-37,30,G,SW); s.floor(-30,-30,-28,-4.5,G,SW); s.floor(-30,4.5,-28,30,G,SW)
        s.face((-30,0,-4.5),(1,0,0),(0,1,0),58+2,G,CU,uvo=(0,0)); s.face((-37,0,30),(0,0,-1),(0,1,0),60,G,CU); s.face((-30,0,-30),(0,0,1),(0,1,0),25.5,G,CU); s.face((-30,0,4.5),(0,0,1),(0,1,0),25.5,G,CU); s.face((-28,0,4.5),(-1,0,0),(0,1,0),2,G,CU)
        for x0,z0,x1,z1 in ((-30,-4.66,30,-4.5),(-37.16,-30,-37,30),(-30,-30,-29.84,-4.66),(-30,4.5,-29.84,30)): s.quad([(x0,G+.004,z1),(x1,G+.004,z1),(x1,G+.004,z0),(x0,G+.004,z0)],CU) if False else None
        s.floor(-16,-23,-12,-7.5,G,AL); s.floor(10,-23,14,-7.5,G,AL); s.floor(-28,-30.4,28,-23,G,LA)
        for x in (-14.05,12.0): s.box((.26,.012,15),(x,G+.002,-15.2),M('concrete','8f8b82'),.002,cell=2)
    s.solid((0,G/2,-17.25),(60,G,25.5)); s.solid((-38,G/2,0),(2,G,60)); 
    # ---- things on Main Street's pavement
    with s.into('street%d'%k), s.at(0,G,0):
        for x in (-20.5,-5.2,7.6,18.2): put(street_lamp,x,-4.95)
        for i,x in enumerate((-25.2,-12.8,11.6,24.6)): put(tree,x,-5.45,0,0,6.0+.4*(i%2),1.75,70+i+10*k)
        for x in (-22.6,-17.4,-9.6,1.3 if False else -7.0,9.3,16.0,21.6): put(meter,x,-4.82)
        put(hydrant,-10.8,-4.95); put(mailbox,13.1,-5.3,180); put(news_box,14.2,-5.25,180); put(news_box,14.75,-5.25,180,0,'b5262a'); put(trash_can,6.3,-5.1); put(trash_can,-15.4,-5.2); put(bench,-3.0,-5.35,180); put(bench,20.0,-5.35,180); put(planter,-8.7,-6.95,0,0,2.6,.5,.45,'a99f90',True,k); put(planter,-2.4,-6.95,0,0,2.4,.5,.45,'a99f90',True,k+5) if k==0 else None
        put(planter,26.6,-6.4,90,0,1.6,.5,.45,'a99f90',True,k+9); put(street_names,-28.6,-5.0,0,0,'st_main',['st_west','st_east'][k]); put(street_names,-28.6,5.0,180,0,'st_main',['st_west','st_east'][k]); put(traffic_light,-29.55,-5.6,-90); put(traffic_light,-37.6,5.6,90); put(pole_sign,-27.2,-4.9,0,0,'no_parking',.36)
        if k==1: put(bus_shelter,-10.2 if False else -17.6,-6.55,0) if False else None; put(pole_sign,-11.4,-4.85,90,0,'bus_stop',.4)
    with s.into('cars%d'%k):
        if k==0: put(parcel_truck,-16.8,-3.15,-90); [put(boxes,-12.7,-3.0,20,0,1)]; put(car,-8.6,-3.35,-90,0,'sedan','8a2f2b'); put(car,8.6,-3.35,-90,0,'suv','3c4a42',False,1); put(car,22.4,-3.35,-90,0,'sedan','f0b429',True,2)
        else: put(bus,-18.2,-3.05,-90); put(car,-6.6,-3.35,-90,0,'hatch','2f6f8f',False,1); put(car,9.2,-3.35,-90,0,'pickup','b9782e',False,2); put(car,20.4,-3.35,-90,0,'hatch','c9c6bc',False,0)
        for i,(x,z,yw,kd) in enumerate(((-35.95,-22,0,'sedan'),(-35.95,-15.4,0,'hatch'),(-35.95,15.8,0,'suv'),(-35.95,23.4,0,'pickup'),(-31.05,-25.4,180,'hatch'),(-31.05,-13.4,180,'sedan'),(-31.05,12.8,180,'sedan'),(-31.05,21.0,180,'suv'))): put(car,x,z,yw,0,kd,CARC[(i*3+k*5)%10],False,i)
        with s.at(0,G,0): put(car,-22.8,-28.55,88,0,'pickup',CARC[(k*4+2)%10],False,1); put(car,17.6,-28.6,-92,0,'hatch',CARC[(k*3+6)%10],False,2)
        put(car,-46.2 if False else -44.9,-5.5,88,G,'suv' if k else 'sedan',['5a6b74','7a3a34'][k],False,0) if False else None
    # ---- avenue pavement
    with s.into('avenue%d'%k), s.at(0,G,0):
        for i,z in enumerate((-26.5,-9.6,10.6,26.0)): put(tree,-29.62,z,0,0,6.2,1.7,90+i+7*k)
        for z in (-19.5,17.5): put(street_lamp,-29.35,z,-90)
        for z in (-12.6,1.6 if False else 8.8,24.5): put(street_lamp,-37.4,z,90)
        for z in (-17.2,14.2): put(meter,-29.25,z,-90)
        put(hydrant,-37.4,-10.6 if False else 12.2,90); put(trash_can,-28.45,-8.6 if False else -7.9); put(bench,-28.5,12.4,-90); put(mailbox,-28.45,7.4,-90); put(stop_sign,-29.6,-8.8 if False else 8.2,180); put(planter,-28.35,-14.5 if False else 18.6,90,0,2.2,.45,.45,'a99f90',True,k+20)
    # ---- alleys and the lane behind
    with s.into('back%d'%k), s.at(0,G,0):
        put(dumpster,-15.25,-18.4,90); put(boxes,-12.7,-12.0,100,0,0); put(pallet,-13.1,-22.2,86); put(crate,-13.0,-22.2,15,.14); put(trash_can,-15.55,-9.2); put(ac_unit,-15.45,-13.6,90); s.box((.06,.5,.06),(-12.1,3.2,-15.0),IRON,.01) ; put(wall_ac,-15.98,-11.0,90,2.6) if False else None
        put(dumpster,13.3,-18.3,-90,0,'4a5f77'); put(crate,10.65,-13.4,8); put(crate,10.7,-13.9,-14); put(crate,10.7,-13.6,30,.5); put(boxes,13.3,-9.8,-70,0,2); put(ac_unit,13.4,-15.4,-90); put(bin_,10.5,-10.6,0,0,'5b6166',.7)
        for x in (-24.6,-.6,23.8): put(power_pole,x,-29.55)
        for dx in (-1,-.5,.5,1):
            for a,c in ((-24.6,-.6),(-.6,23.8)): wire(s,(a+dx*.98,7.6,-29.43),(c+dx*.98,7.6,-29.43),.55)
        put(dumpster,2.0,-24.0,0); put(dumpster,-9.4,-24.0,0,0,'4a5f77'); put(pallet,8.6,-24.0,5); put(pallet,8.6,-24.0,-3,.14); put(boxes,8.5,-24.0,20,.28,1); put(crate,11.4,-23.9,12); put(trash_can,26.4,-24.2); put(ac_unit,15.6,-23.8); put(ac_unit,-26.6,-23.9) ; put(boxes,18.7,-23.8,10,0,0); put(bush,-27.0,-29.0,0,0,1.4,1.1,1.2,18,k); put(bush,27.0,-29.0,0,0,1.4,1.1,1.2,18,k+3); put(bin_,-11.2,-23.7,0,0,'5b6166',.7)
        # a hoop on the wall behind
        s.box((1.8,1.1,.05),(9.0,3.45,-29.5),WHITE,.01); s.box((.6,.45,.012),(9.0,3.25,-29.47),M('plain','c9402f'),.002); s.box((.5,.36,.014),(9.0,3.25,-29.468),WHITE,.002); s.tube([(9.0+.23*math.cos(a),3.05,-29.15+.23*math.sin(a)) for a in np.linspace(0,6.283,19)],.012,M('plain','d6562f'),6,False); s.box((.12,1.4,.7),(9.0,3.4,-29.85),IRON,.01)
        # strings of lights across the alleys
        for z in (-9.5,-12.5,-15.5):
            for x0,x1 in ((-16,-12),(10,14)): wire(s,(x0,3.7,z),(x1,3.7,z),.28,.008); [s.ball(.045,(x0+(x1-x0)*t,3.7-.28*4*t*(1-t)-.06,z),GLOW('ffdf9e',1.0),7,5) for t in (.15,.35,.5,.65,.85)]
# ================================================================= everything you can see but not reach
def backdrop(k):
    s.density=5; tex=['facade_red','facade_tan','facade_grey','facade_cream']; g=np.random.default_rng(80+k); x=-60.0; i=k
    with s.into('far%d'%k), s.ghost():
        while x<60:
            w=float(g.choice([11,12,14,15,17])); h=float(g.choice([9.2,12.2,12.2,15.2])); t=tex[i%4]; x1=min(x+w,60); z=-30.35; m=M(t); gm=M(['brick_red','brick_tan','concrete','stucco'][i%4],'d9d2c4' if i%4>1 else 'ffffff'); L=x1-x
            s.face((x,0,z),(1,0,0),(0,1,0),L,3.4,gm); s.face((x,3.4,z),(1,0,0),(0,1,0),L,h-3.0,m); s.face((x1,3.4,z),(0,0,-1),(0,1,0),8,h-3.0,m); s.face((x,3.4,z-8),(0,0,1),(0,1,0),8,h-3.0,m); s.box((L+.1,.30,.22),((x+x1)/2,3.42,z+.05),M('concrete'),.02); s.box((L+.3,.5,.45),((x+x1)/2,h+.45,z+.05),M('concrete','d8d0c0'),.04)
            q=x+1.6
            while q<x1-2.2:
                t2=g.integers(3)
                if t2==0: s.box((2.7,2.5,.06),(q+1.0,1.25,z+.03),M('siding',['8d9295','6b4a3a','4f6d5a'][g.integers(3)]),.01); s.box((2.95,.14,.12),(q+1.0,2.57,z+.05),TRIM,.01); q+=3.6
                elif t2==1: s.box((1.0,2.1,.06),(q+.4,1.05,z+.03),M('metal',['7a4a3a','3f5a72','5b6166'][g.integers(3)]),.01); s.box((1.2,.12,.12),(q+.4,2.18,z+.05),TRIM,.01); q+=1.9
                else: s.box((1.5,1.2,.05),(q+.7,1.9,z+.02),GLASSD,.006); s.box((1.7,.10,.14),(q+.7,1.25,z+.06),TRIM,.01); [s.box((.03,1.2,.05),(q+.1+j*.2,1.9,z+.09),IRON,.002) for j in range(7)]; q+=2.4
            if g.random()<.6:
                cx=(x+x1)/2+g.uniform(-2.5,2.5); s.lathe([(0,0),(1.25,0),(1.3,.1),(1.3,2.4),(1.25,2.5)],(cx,h+2.4,z-3.6),M('siding','8a6a4a'),16); s.lathe([(0,0),(1.5,0),(0,.95)],(cx,h+4.85,z-3.6),M('shingles','6b5a50'),16); [s.tube([(cx+a*.95,h+.3,z-3.6+b*.95),(cx+a*.85,h+2.4,z-3.6+b*.85)],.07,IRON,6) for a in (-1,1) for b in (-1,1)]
            x=x1; i+=1
        # behind the back gardens
        for j in range(7): z=-27+j*9+g.uniform(-1.5,1.5); put(tree,-61.0-g.uniform(0,3),z,0,G,g.uniform(7.5,9.5),g.uniform(2.6,3.2),200+j+k*20,False,'d8ecc4',70)
        z=-34.0; j=0
        while z<34: w=float(g.choice([10,12,14])); h=float(g.choice([9.2,12.2,15.2,18.2])); m=M(tex[(j+2+k)%4]); s.face((-70,0,z+w),(0,0,-1),(0,1,0),w,h,m); s.face((-78,0,z),(1,0,0),(0,1,0),8,h,m) if False else None; s.face((-70,0,z+w),(-1,0,0),(0,1,0),8,h,m) if False else None; s.box((.4,.5,w+.2),(-69.95,h+.2,z+w/2),M('concrete','d8d0c0'),.04); z+=w; j+=1
        # far skyline
        for j in range(9): x=-95+j*24+g.uniform(-5,5); h=g.uniform(24,46); w=g.uniform(12,20); m=M(tex[j%4],scale=1.0).but(tint=lin(hexc('b9c4cf'))); z=-78-g.uniform(0,34); s.face((x,0,z),(1,0,0),(0,1,0),w,h,m,density=.5); s.face((x+w,0,z),(0,0,-1),(0,1,0),14,h,m,density=.5); s.face((x,0,z-14),(0,0,1),(0,1,0),14,h,m,density=.5)
        for j in range(4): z=-40+j*24+g.uniform(-5,5); h=g.uniform(24,40); w=g.uniform(12,18); m=M(tex[(j+1)%4]).but(tint=lin(hexc('b9c4cf'))); s.face((-104-g.uniform(0,20),0,z+w),(0,0,-1),(0,1,0),w,h,m,density=.5)
        s.quad([(-140,-.3,-32),(140,-.3,-32),(140,-.3,-140),(-140,-.3,-140)],M('asphalt')); s.quad([(-140,-.3,60),(-59,-.3,60),(-59,-.3,-60),(-140,-.3,-60)],M('grass'))
        if k==0: s.box((9.0,3.4,.2),(-20,14.6 if False else 17.2,-33.5),IRON,.02); s.sign('billboard',8.6,(-20,17.2,-33.38)); [s.box((.18,4,.18),(-20+q,14.2,-33.7),IRON,.01) for q in (-3,3)]
def bounds():
    for sg in (-1,1): s.solid((0,10,sg*30.5),(130,24,1.0),layer=CLIP); s.solid((sg*58.3,10,0),(1.0,24,62),layer=CLIP)
    s.solid((0,-.5,0),(130,1.0,70)); s.solid((0,2,-30.8),(130,4,1.0)); s.solid((0,2,30.8),(130,4,1.0)); s.solid((0,19.5,0),(130,1,70),layer=CLIP)
def place(fn,x,k,*a,name=None):
    """stand a building on the north side of Main Street, seen in its own half of the map"""
    with s.at(0,0,0,180*k), s.at(x,G,-7.5), s.into(name): fn(*a)
def main(q='draft'):
    s.density={'draft':8,'final':16}[q]; D=s.density
    for k in (0,1):
        with s.at(0,0,0,180*k):
            street_half(k); s.density=D
            with s.at(-42,G,0,90): 
                with s.into(['redhouse','bluehouse'][k]): house(k,['a8483a','5d7f9e'][k],['5a4a44','4a525c'][k],['f1ece0','f1ece0'][k],['efe3c8','dfe6ea'][k])
                with s.into(['redyard','blueyard'][k]): yard(k)
            backdrop(k); s.density=D
        place([diner,market][k],-1,k,name=['diner','market'][k]); place(twostory,-22,k,k,name=['books','records'][k]); place(smallshop,21,k,k,name=['laundry','coffee'][k])
    bounds()
    return s
from kit import tidy as kit_tidy
if __name__=='__main__':
    q=sys.argv[1] if len(sys.argv)>1 else 'draft'; main(q); kit_tidy(s)
    import collections; c=collections.Counter()
    for n,ch in s.chunks.items():
        for kd,b in ch.items(): c[n]+=sum(len(i) for i in b.idx)
    print(dict(c))
    W,H,spp={'draft':(2048,2048,64),'final':(4096,4096,324)}[q]; build.build(s,'city',W,H,spp=spp,passes=2 if q=='draft' else 4,bounds=(-59,-31,59,31,8.0))
