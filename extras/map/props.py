"""Everything that stands around in the city. Each prop is built at the origin, facing +z, on the floor."""
from parts import *
WHITE=M('plain','f1eee6',gloss=.2); OFF=M('plain','ddd6c6'); BLACK=M('plain','1c1e21',gloss=.25); DARK=M('plain','33373c'); CHROME=M('metal','eef1f3',gloss=.85); STEEL=M('metal','c4c9cc'); IRON=M('metal','474c52',gloss=.3); GREEN=M('metal','2f4a3c',gloss=.25)
WD=M('wood','ffffff'); WDD=M('wood','9a6a48'); WDK=M('wood','5d3c28'); WDW=M('wood','f4ece0'); PLASTIC=lambda c:M('plain',c,gloss=.35); PAINT=lambda c:M('plain',c,gloss=.5)
VIN=lambda c:M('vinyl',c); FAB=lambda c:M('fabric',c); GLASSD=M('plain','141b20',gloss=1.0); GLOW=lambda c,g=1.0:M('plain',c,glow=g)
def legs(s,w,d,h,t,m,inset=.0,taper=False): [s.box((t,h,t),(x*(w/2-t/2-inset),h/2,z*(d/2-t/2-inset)),m,.006) for x in (-1,1) for z in (-1,1)]
def pillow(s,c,size,m,b=.05,yaw=0,pitch=0): s.box(size,c,m,b,yaw,pitch)
# ---------------------------------------------------------------- seats and tables
def chair(s,m=WD,seat=None,solid=True):
    legs(s,.42,.42,.44,.038,m); s.box((.44,.035,.44),(0,.455,0),m,.012)
    if seat: s.box((.40,.05,.40),(0,.49,0),seat,.02)
    [s.box((.038,.46,.034),(x,.69,-.195),m,.008,pitch=-6) for x in (-.19,.19)]; [s.box((.36,.065,.02),(0,y,-.2-(y-.5)*.1),m,.006) for y in (.66,.78,.90)]
    if solid: s.solid((0,.23,0),(.42,.46,.42),surf='wood')
def cafe_chair(s,c='3a3f45'):
    m=M('metal',c); [s.tube([(x*.17,.45,z*.16),(x*.21,0,z*.21)],.012,m,6) for x in (-1,1) for z in (-1,1)]; s.cyl(.20,.025,(0,.445,0),WDD,16); s.tube([(-.18,.45,-.14),(-.19,.82,-.21),(0,.88,-.235),(.19,.82,-.21),(.18,.45,-.14)],.011,m,6); s.box((.30,.10,.015),(0,.74,-.205),WDD,.006,pitch=-8); s.solid((0,.23,0),(.38,.46,.38),surf='wood')
def table(s,w=1.4,d=.8,h=.75,m=WD,top=None):
    s.box((w,.04,d),(0,h-.02,0),top or m,.012); s.box((w-.12,.07,d-.12),(0,h-.075,0),m,.006); legs(s,w,d,h-.04,.06,m,.03); s.solid((0,h-.05,0),(w,.10,d),surf='wood'); s.solid((0,h/2-.05,0),(w-.1,h-.1,d-.1),layer=CLIP)
def round_table(s,r=.38,h=.74,top=WD,leg=IRON):
    s.cyl(r,.03,(0,h-.03,0),top,24); s.cyl(.03,h-.05,(0,.02,0),leg,10); s.lathe([(0,.0),(.24,0),(.24,.015),(.06,.045),(0,.05)],(0,0,0),leg,16); s.solid((0,h-.02,0),(r*1.7,.05,r*1.7),surf='wood'); s.solid((0,h/2,0),(r*1.4,h,r*1.4),layer=CLIP)
def stool(s,c='b5342b',h=.74):
    s.lathe([(0,0),(.20,0),(.20,.012),(.05,.05),(.032,.07),(.032,h-.1),(.06,h-.08)],(0,0,0),CHROME,14); s.tube([(.17*math.cos(a),.26,.17*math.sin(a)) for a in np.linspace(0,6.283,15)],.010,CHROME,6,False); s.lathe([(0,h-.09),(.17,h-.09),(.185,h-.07),(.185,h-.02),(.16,h+.01),(0,h+.018)],(0,0,0),VIN(c),16); s.lathe([(.188,h-.075),(.194,h-.055),(.188,h-.035)],(0,0,0),CHROME,16); s.solid((0,h/2,0),(.34,h,.34),surf='soft')
def booth_seat(s,w=1.25,c='b5342b',c2='f0e6d2',both=False):
    """seat facing +z"""
    for f in ((1,-1) if both else (1,)):
        s.box((w,.32,.46),(0,.16,.27*f),WDK,.01); s.box((w,.13,.50),(0,.385,.28*f),VIN(c),.05); n=max(3,int(w/.21))
        for i in range(n): s.box((w/n-.004,.56,.10),(-w/2+w*(i+.5)/n,.74,.075*f),VIN(c if i%2==0 or not c2 else c2),.035,pitch=-7*f)
    s.box((w+.03,1.02,.06),(0,.51,0),WDK,.012); s.box((w+.05,.04,.17 if not both else .26),(0,1.04,0 if both else .04),WDD,.012)
    s.solid((0,.225,.27 if not both else 0),(w,.45,.50 if not both else 1.04),surf='soft'); s.solid((0,.53,.03 if not both else 0),(w,1.06,.16),surf='wood')
def diner_table(s,w=1.15,d=.70):
    s.box((w,.035,d),(0,.745,0),M('marble',gloss=.5),.012); s.box((w+.012,.028,d+.012),(0,.745,0),CHROME,.006); s.cyl(.035,.70,(0,.02,0),CHROME,10); s.lathe([(0,0),(.25,0),(.25,.012),(.05,.05),(0,.05)],(0,0,0),CHROME,14); s.solid((0,.745,0),(w,.05,d),surf='metal'); s.solid((0,.36,0),(.5,.72,.4),layer=CLIP)
def condiments(s,x=0,z=0,y=.764):
    with s.at(x,y,z): s.box((.10,.12,.13),(0,.06,0),CHROME,.008); s.lathe([(0,0),(.026,0),(.026,.12),(.010,.15),(.008,.18),(0,.18)],(.11,0,.02),PLASTIC('c0261d'),8); s.lathe([(0,0),(.026,0),(.026,.12),(.010,.15),(.008,.18),(0,.18)],(.11,0,-.045),PLASTIC('e8b524'),8); s.cyl(.019,.07,(-.09,0,.03),WHITE,8); s.cyl(.019,.07,(-.09,0,-.03),DARK,8)
def plate(s,x,y,z,food=0):
    s.lathe([(0,.008),(.075,.008),(.115,.022),(.118,.026),(.07,.016),(0,.014)],(x,y,z),WHITE,16)
    if food==1: s.lathe([(0,0),(.05,0),(.055,.02),(.05,.03),(0,.03)],(x,y+.015,z),M('plain','8a4a22'),10); s.lathe([(0,.0),(.056,.0),(.05,.035),(.02,.05),(0,.052)],(x,y+.045,z),M('plain','d08a3e'),10); [s.box((.012,.012,.07),(x+.07+i*.006,y+.03+i*.004,z-.03+i*.016),M('plain','e8b94a'),.002,yaw=i*40) for i in range(5)]
    if food==2: [s.cyl(.062-.003*i,.013,(x+.004*(i%2),y+.016+i*.013,z),M('plain','c98a42'),12) for i in range(4)]; s.box((.022,.012,.022),(x,y+.072,z),M('plain','f3dc7a'),.003)
def mug(s,x,y,z,c='f1eee6'): s.lathe([(0,0),(.036,0),(.04,.01),(.04,.09),(.034,.09),(.033,.02),(0,.02)],(x,y,z),PLASTIC(c),12); s.tube([(x+.038,y+.075,z),(x+.066,y+.065,z),(x+.066,y+.03,z),(x+.038,y+.02,z)],.006,PLASTIC(c),5)
# ---------------------------------------------------------------- living room
def sofa(s,w=2.1,c='4f6b7a',cushion='d9a14a'):
    m=FAB(c); s.box((w,.26,.86),(0,.23,0),m,.04); s.box((w,.52,.24),(0,.58,-.33),m,.08,pitch=-6); [s.box((.22,.46,.88),(x*(w/2-.11),.36,.0),m,.07) for x in (-1,1)]; n=3 if w>1.8 else 2; iw=w-.46
    for i in range(n): s.box((iw/n-.012,.16,.62),(-iw/2+iw*(i+.5)/n,.44,.07),m,.055); s.box((iw/n-.012,.40,.17),(-iw/2+iw*(i+.5)/n,.68,-.17),m,.07,pitch=-10)
    [s.box((.06,.10,.06),(x*(w/2-.1),.05,z*.34),WDK,.006) for x in (-1,1) for z in (-1,1)]; pillow(s,(-w/2+.46,.66,-.02),(.38,.36,.12),FAB(cushion),.055,18,-18); pillow(s,(w/2-.48,.65,-.02),(.36,.34,.12),FAB(cushion),.055,-22,-18)
    s.solid((0,.26,0),(w,.52,.88),surf='soft'); s.solid((0,.6,-.34),(w,.60,.22),surf='soft'); [s.solid((x*(w/2-.11),.4,0),(.22,.42,.88),surf='soft') for x in (-1,1)]
def armchair(s,c='8a4b3a'): sofa_like=FAB(c); s.box((.84,.24,.80),(0,.24,0),sofa_like,.05); s.box((.80,.56,.22),(0,.62,-.30),sofa_like,.08,pitch=-8); [s.box((.17,.42,.80),(x*.335,.38,0),sofa_like,.06) for x in (-1,1)]; s.box((.49,.16,.58),(0,.43,.06),sofa_like,.06); [s.box((.05,.12,.05),(x*.33,.06,z*.3),WDK,.006) for x in (-1,1) for z in (-1,1)]; s.solid((0,.3,0),(.84,.6,.80),surf='soft'); s.solid((0,.6,-.3),(.8,.6,.22),surf='soft')
def coffee_table(s): table(s,1.15,.6,.42,WDD); s.box((1.0,.025,.46),(0,.14,0),WDD,.006); [s.box((.24,.03,.17),(-.25+.02*i,.435+i*.03,.02),M('plain',c),.004,yaw=8*i) for i,c in enumerate(('7c2f2a','2f4a6b','d8c9a8'))]; mug(s,.3,.42,.08,'d9a14a')
def tv_stand(s):
    s.box((1.7,.42,.42),(0,.27,0),WDD,.012); s.box((1.6,.06,.36),(0,.03,0),WDK,.004); [s.box((.50,.32,.012),(x,.27,.213),WDK,.006) for x in (-.55,0,.55)]; [s.ball(.012,(x+.2,.27,.226),CHROME,8,4) for x in (-.55,0,.55)]
    s.box((1.32,.77,.045),(0,.95,-.02),BLACK,.012); s.sign('tv',1.26,(0,.95,.004),glow=.75); s.box((.10,.10,.05),(0,.53,-.03),BLACK,.005); s.box((.5,.02,.22),(0,.49,-.02),BLACK,.006); s.solid((0,.24,0),(1.7,.48,.42),surf='wood'); s.solid((0,.95,-.02),(1.32,.8,.08),surf='glass')
def front(s,w,y,h,z,m,u,du,v0,v1):
    """a flat picture of things on a shelf, in a few pieces so the light can change across it"""
    nx=max(3,int(w/.28)); ny=3; X=[0,.5/nx]+[(i)/nx for i in range(1,nx)]+[1-.5/nx,1]; Y=[0,.22,.6,1]; nx=len(X)-1
    p=[(-w/2+w*a,y+h*b,z) for b in Y for a in X]; q=[(u+du*a,v0+(v1-v0)*b) for b in Y for a in X]; k=nx+1
    s.tris(p,[(0,0,1)]*len(p),q,[t for j in range(ny) for i in range(nx) for t in ((j*k+i,j*k+i+1,(j+1)*k+i+1),(j*k+i,(j+1)*k+i+1,(j+1)*k+i))],m)
def shelf_front(s,tex,w,rows,h0,rowh,z,u0=0.0,first=0):
    m=M(tex); me=METERS[LAYER[tex]]
    for r in range(rows): y=h0+r*rowh; k=(first+r)%4; front(s,w,y,me/4*.97,z,m,u0+r*.37,w/me,(k+1)/4,k/4+.008)
def bookcase(s,w=1.0,rows=5,m=WDD,u=0.0,d=.30,both=False):
    h=rows*.375+.12; [s.box((.03,h,d),(x*(w/2-.015),h/2,0),m,.004) for x in (-1,1)]; [s.box((w-.06,.025,d-.02),(0,.08+i*.375,0),m,.003) for i in range(rows)]; s.box((w+.02,.035,d+.02),(0,h,0),m,.006); s.box((w,.07,d-.02),(0,.035,0),m,.004)
    if not both: s.box((w-.02,h,.015),(0,h/2,-d/2+.008),m,.002); shelf_front(s,'books',w-.07,rows,.093,.375,d/2-.07,u,1)
    else:
        for f in (0,180):
            with s.at(yaw=f): shelf_front(s,'books',w-.07,rows,.093,.375,d/2-.06,u+f*.003,1)
        s.box((w-.05,h-.05,.014),(0,h/2,0),WDK,0) # a board down the middle, or you see right through above the books
    s.solid((0,h/2,0),(w,h,d),surf='wood')
def floor_lamp(s,c='f3e3c0'): s.lathe([(0,0),(.14,0),(.14,.015),(.02,.035),(.012,.05),(.012,1.42)],(0,0,0),IRON,12); s.lathe([(.20,1.35),(.13,1.66)],(0,0,0),M('fabric',c,glow=.55),16); s.lathe([(.128,1.66),(.198,1.35)],(0,0,0),M('fabric',c,glow=.9),16); s.lamp((0,1.36,0),(.24,.24),'ffd9a0',7.0,False); s.solid((0,.8,0),(.1,1.6,.1),surf='metal')
def table_lamp(s,y,c='e8c98a'): s.lathe([(0,0),(.06,0),(.075,.05),(.03,.16),(.012,.20),(.012,.26)],(0,y,0),PLASTIC('5a7d86'),12); s.lathe([(.14,.22),(.09,.40)],(0,y,0),M('fabric',c,glow=.6),14); s.lamp((0,y+.22,0),(.16,.16),'ffd9a0',5.0,False)
def rug(s,w,d,y=.004): s.quad([(-w/2,y+.008,d/2),(w/2,y+.008,d/2),(w/2,y+.008,-d/2),(-w/2,y+.008,-d/2)],M('rug'),uv=[(0,1),(1,1),(1,0),(0,0)]) if max(w,d)<1.2 else rug_grid(s,w,d,y)
def rug_grid(s,w,d,y,n=8):
    P=[(-w/2+w*i/n,y+.008,-d/2+d*j/n) for j in range(n+1) for i in range(n+1)]; UV=[(i/n,j/n) for j in range(n+1) for i in range(n+1)]; T=[]
    for j in range(n):
        for i in range(n): a=j*(n+1)+i; T+=[(a,a+n+1,a+n+2),(a,a+n+2,a+1)]
    s.tris(P,[(0,1,0)]*len(P),UV,T,M('rug'))
def plant(s,h=1.1,pot='b8613f'):
    s.lathe([(0,0),(.13,0),(.17,.28),(.18,.30),(.15,.30),(.15,.26),(0,.26)],(0,0,0),M('plain',pot),14); r=s.rng
    for i in range(26): a=r.random()*6.28; q=r.uniform(.03,.30)*h; s.card((math.cos(a)*q*.8,.30+h*r.uniform(.12,.66),math.sin(a)*q*.8),h*.36,r.random()*6.3,r.uniform(-.5,.5),M('plain','d8f0c4'),.25,(0,h*.35,0))
    [s.tube([(0,.26,0),(math.cos(a)*.10,.26+h*.35,math.sin(a)*.10)],.008,M('bark'),5) for a in (0,2,4)]; s.solid((0,.15,0),(.32,.3,.32),surf='soft')
def frame_pic(s,name,w,y,c='2b2622'): x,yy,sw,sh=s.sheet[name]; h=w*sh/sw; s.sign(name,w,(0,y,.022)); [s.box((w+.08,.04,.035),(0,y+q*(h/2+.02),.018),M('wood',c),.006) for q in (-1,1)]; [s.box((.04,h+.0,.035),(q*(w/2+.02),y,.018),M('wood',c),.006) for q in (-1,1)]
def wall_clock(s,w,c):
    """round, with a rim that sticks out of the wall"""
    x,y,sw,sh=s.sheet['clock']; S=META['sheet']; n=36; a=np.arange(n)*2*np.pi/n; r=w/2; q=.482
    s.bucket('sign').add(s.tp(np.concatenate([[[0,0,.022]],np.stack([np.cos(a)*r,np.sin(a)*r,np.full(n,.022)],1)])+np.array(c)),s.tn(np.tile([0,0,1.],(n+1,1))),[(((x+sw/2)/S,(y+sh/2)/S))]+[((x+sw/2+math.cos(k)*sw*q)/S,(y+sh/2-math.sin(k)*sh*q)/S) for k in a],(1,1,1),0,.15,0.0,[(0,i+1,(i+1)%n+1) for i in range(n)])
    s.lathe([(r+.022,-.012),(r+.026,.022),(r+.016,.034),(r-.002,.030),(r-.006,.010)],c,M('plain','23262b',gloss=.5),36,pitch=90)
# ---------------------------------------------------------------- bedroom, bath, desk
def bed(s,w=1.5,c='5b7f95',head=WDD):
    s.box((w+.08,.22,2.02),(0,.22,0),head,.015); s.box((w,.20,1.96),(0,.42,.0),WHITE,.06); s.box((w+.05,.13,1.42),(0,.50,.30),FAB(c),.05); s.box((w+.06,.05,.24),(0,.565,-.36),FAB('efe9dc'),.022); [s.box((w*.42,.13,.36),(x*w*.24,.58,-.74),WHITE,.06,pitch=8) for x in (-1,1)]; s.box((w+.12,.62,.06),(0,.62,-1.03),head,.015); s.solid((0,.3,0),(w+.06,.6,2.04),surf='soft'); s.solid((0,.6,-1.03),(w+.1,.7,.08),surf='wood')
def nightstand(s,lamp=True):
    s.box((.46,.46,.38),(0,.27,0),WDD,.01); [s.box((.40,.18,.012),(0,y,.193),WDD.but(tint=WDD.tint*.8),.004) for y in (.17,.38)]; [s.ball(.012,(0,y,.206),CHROME,8,4) for y in (.17,.38)]; s.solid((0,.25,0),(.46,.5,.38),surf='wood')
    if lamp: table_lamp(s,.50)
def dresser(s,w=1.2,mirror=True):
    s.box((w,.82,.46),(0,.45,0),WDD,.012); [s.box((w/2-.05,.21,.014),(x*w/4,.21+i*.245,.232),WDD.but(tint=WDD.tint*.82),.006) for x in (-1,1) for i in range(3)]; [s.ball(.014,(x*w/4,.21+i*.245,.246),CHROME,8,4) for x in (-1,1) for i in range(3)]; s.solid((0,.43,0),(w,.86,.46),surf='wood')
    if mirror: s.box((w*.72,.72,.03),(0,1.30,-.19),WDD,.01); s.box((w*.66,.66,.01),(0,1.30,-.172),M('plain','9fb4bd',gloss=1),.002)
def wardrobe(s,w=1.3,h=2.05): s.box((w,h,.58),(0,h/2,0),WDW,.012); [s.box((w/2-.015,h-.16,.016),(x*w/4,h/2+.03,.293),WDW,.006) for x in (-1,1)]; [s.box((.018,.18,.022),(x*.05,h*.5,.312),IRON,.004) for x in (-1,1)]; s.box((w+.05,.05,.62),(0,h,0),WDW,.012); s.solid((0,h/2,0),(w,h,.6),surf='wood')
def desk(s,w=1.3,pc=True,m=WD):
    s.box((w,.035,.65),(0,.735,0),m,.008); s.box((.42,.60,.56),(w/2-.23,.41,0),WHITE,.008); [s.box((.36,.16,.012),(w/2-.23,.24+i*.18,.284),OFF,.004) for i in range(3)]; [s.box((.05,.72,.05),(-w/2+.05,.36,z*.27),m,.006) for z in (-1,1)]; s.solid((0,.72,0),(w,.07,.65),surf='wood'); s.solid((w/2-.23,.36,0),(.42,.72,.56),surf='wood')
    if pc: s.box((.56,.35,.03),(0,1.05,-.14),BLACK,.008); s.box((.53,.32,.004),(0,1.05,-.123),M('plain','5b93b8',glow=.8),.001); s.box((.05,.14,.04),(0,.83,-.15),BLACK,.004); s.box((.22,.012,.17),(0,.758,-.14),BLACK,.004); s.sign('keyboard',.42,(0,.772,.13),pitch=-90,thick=.02,back=BLACK); s.box((.06,.025,.10),(.32,.765,.13),BLACK,.010); s.box((.20,.42,.44),(-w/2+.24,.21,0),BLACK,.01)
def office_chair(s,c='2e3338'): [s.tube([(0,.09,0),(.27*math.cos(a),.05,.27*math.sin(a))],.018,BLACK,6) for a in np.arange(5)*1.2566]; [s.ball(.028,(.27*math.cos(a),.028,.27*math.sin(a)),BLACK,8,5) for a in np.arange(5)*1.2566]; s.cyl(.025,.34,(0,.09,0),CHROME,8); s.box((.48,.09,.46),(0,.47,.02),FAB(c),.035); s.box((.44,.52,.07),(0,.82,-.22),FAB(c),.03,pitch=-8); s.box((.05,.3,.03),(0,.6,-.25),BLACK,.005); s.solid((0,.25,0),(.44,.5,.44),surf='soft')
def toilet(s): s.box((.38,.38,.17),(0,.58,-.24),WHITE,.03); s.box((.40,.035,.19),(0,.785,-.24),WHITE,.012); s.lathe([(0,0),(.13,0),(.12,.12),(.17,.30),(.20,.38),(.20,.40),(0,.40)],(0,0,.05),WHITE,18,squash=(1,1.25)); s.lathe([(0,0),(.20,0),(.205,.02),(0,.03)],(0,.40,.05),OFF,18,squash=(1,1.25)); s.box((.05,.015,.03),(-.12,.73,-.145),CHROME,.004); s.solid((0,.3,0),(.42,.6,.68),surf='tile')
def vanity(s,w=.8): s.box((w,.78,.48),(0,.41,0),WDW,.01); [s.box((w/2-.03,.56,.014),(x*w/4,.40,.243),WDW,.006) for x in (-1,1)]; [s.box((.012,.10,.018),(x*.04,.5,.258),IRON,.003) for x in (-1,1)]; s.box((w+.04,.05,.52),(0,.825,0),M('marble'),.012); s.lathe([(.17,0),(.205,.050),(.205,.06),(.186,.06),(.158,.012),(0,.008)],(0,.85,.02),WHITE,18); s.tube([(0,.85,-.19),(0,1.02,-.19),(0,1.04,-.14),(0,1.0,-.08)],.012,CHROME,8); s.solid((0,.42,0),(w,.85,.5),surf='tile'); s.box((w*.85,.72,.03),(0,1.5,-.235),CHROME,.008); s.box((w*.80,.67,.01),(0,1.5,-.217),M('plain','a9bcc4',gloss=1),.002)
def bathtub(s): 
    W,D,H=1.6,.75,.55
    s.box((W,H,.06),(0,H/2,D/2-.03),WHITE,.02); s.box((W,H,.06),(0,H/2,-D/2+.03),WHITE,.02); [s.box((.08,H,D),(x*(W/2-.04),H/2,0),WHITE,.02) for x in (-1,1)]; s.box((W-.17,.12,D-.13),(0,.10,0),WHITE,.01,cell=.3); s.tube([(W/2-.05,H,-.1),(W/2-.05,H+.12,-.1),(W/2-.16,H+.12,-.1)],.014,CHROME,8); s.solid((0,H/2,0),(W,H,D),surf='tile')
# ---------------------------------------------------------------- kitchens
def cabinet(s,w=.6,c='e9e4d8',top='granite',h=.86,d=.60,doors=None,drawers=False):
    m=M('paint',c); s.box((w,h-.10,d-.02),(0,(h+.06)/2,0),m,.004); s.box((w,.08,d-.10),(0,.04,-.02),DARK,0); n=doors or max(1,round(w/.5))
    for i in range(n):
        x=-w/2+w*(i+.5)/n; q=w/n-.016
        if drawers: [s.box((q,.22,.018),(x,.22+k*.245,d/2-.002),m,.006) for k in range(3)]; [s.box((.11,.012,.022),(x,.26+k*.245,d/2+.018),CHROME,.003) for k in range(3)]
        else: s.box((q,h-.20,.018),(x,(h+.06)/2,d/2-.002),m,.006); s.box((q-.13,h-.33,.008),(x,(h+.06)/2,d/2+.007),m,.003); s.box((.012,.11,.022),(x+(q/2-.04)*(1 if i%2==0 else -1),h-.20,d/2+.018),CHROME,.003)
    if top: s.box((w+.0,.04,d+.03),(0,h,.012),M(top) if isinstance(top,str) else top,.008)
    s.solid((0,h/2,0),(w,h+.02,d),surf='wood')
def wall_cabinet(s,w=.6,c='e9e4d8',y=1.45,h=.70,d=.33):
    m=M('paint',c); s.box((w,h,d),(0,y+h/2,0),m,.004); n=max(1,round(w/.45)); [s.box((w/n-.014,h-.02,.018),(-w/2+w*(i+.5)/n,y+h/2,d/2+.006),m,.006) for i in range(n)]; [s.box((w/n-.13,h-.14,.008),(-w/2+w*(i+.5)/n,y+h/2,d/2+.016),m,.003) for i in range(n)]; [s.box((.012,.09,.02),(-w/2+w*(i+.5)/n+(w/n/2-.045)*(1 if i%2==0 else -1),y+.10,d/2+.026),CHROME,.003) for i in range(n)]; s.solid((0,y+h/2,0),(w,h,d),surf='wood')
def sink(s,y=.88): s.box((.52,.012,.40),(0,y+.004,.02),STEEL,.003); s.box((.44,.006,.32),(0,y+.012,.02),M('metal','767c80'),.001); s.tube([(0,y,-.20),(0,y+.24,-.20),(0,y+.30,-.14),(0,y+.27,-.03),(0,y+.22,-.01)],.013,CHROME,8); [s.cyl(.018,.05,(x,y,-.20),CHROME,8) for x in (-.09,.09)]
def stove(s,c='e4e5e4'): 
    m=PLASTIC(c); s.box((.60,.88,.60),(0,.44,0),m,.01); s.box((.60,.10,.05),(0,.94,-.27),m,.01); s.box((.56,.012,.54),(0,.886,.01),BLACK,.004); [s.lathe([(.05,0),(.09,.0),(.09,.012),(.05,.012)],(x,.892,z),IRON,14) for x in (-.14,.14) for z in (-.13,.16)]; s.box((.50,.40,.02),(0,.42,.305),BLACK,.008); s.box((.40,.24,.006),(0,.44,.318),M('plain','2a2320',gloss=.9),.002); s.tube([(-.23,.66,.345),(.23,.66,.345)],.012,CHROME,8); [s.cyl(.018,.02,(x,.77,.30),IRON,10,pitch=90) for x in (-.2,-.1,.1,.2)]; s.solid((0,.45,0),(.6,.9,.6),surf='metal')
def fridge(s,c='dfe2e3',h=1.78): m=M('metal',c,gloss=.5) if c!='e4e0d2' else PLASTIC(c); s.box((.74,h,.62),(0,h/2,-.03),m,.015); s.box((.73,h*.34-.01,.07),(0,h*.83,.31),m,.018); s.box((.73,h*.645,.07),(0,h*.335,.31),m,.018); [s.tube([(-.30,a,.365),(-.30,a,.385),(-.30,b,.385),(-.30,b,.365)],.010,CHROME,6) for a,b in ((h*.70,h*.85),(h*.36,h*.60))]; s.sign('poster_cat',.12,(.12,h*.55,.352)); s.solid((0,h/2,0),(.74,h,.70),surf='metal')
def steel_table(s,w=1.5,d=.7,shelf=True):
    s.box((w,.035,d),(0,.89,0),STEEL,.006); [s.cyl(.02,.88,(x*(w/2-.05),0,z*(d/2-.05)),STEEL,8) for x in (-1,1) for z in (-1,1)]; s.solid((0,.88,0),(w,.06,d),surf='metal'); s.solid((0,.42,0),(w-.05,.84,d-.05),layer=CLIP)
    if shelf: s.box((w-.08,.025,d-.08),(0,.28,0),STEEL,.004); [s.lathe([(0,0),(.12,0),(.12,.16),(.125,.165),(0,.165)],(-w/2+.25+i*.32,.293,0),M('metal','a9aeb2'),14) for i in range(int((w-.2)/.32))]
def grill(s,w=1.3): s.box((w,.78,.74),(0,.43,0),STEEL,.01); s.box((w-.08,.03,.52),(0,.845,.04),M('metal','2f3133',gloss=.4),.004); s.box((w,.16,.03),(0,.90,-.355),STEEL,.004); [s.cyl(.022,.03,(-w/2+.15+i*(w-.3)/4,.70,.37),BLACK,10,pitch=90) for i in range(5)]; [s.lathe([(0,0),(.05,0),(.052,.014),(0,.018)],(-w/2+.3+i*.17,.862,-.05+(i%2)*.18),M('plain','6e3a1c'),10) for i in range(5)]; s.solid((0,.45,0),(w,.9,.74),surf='metal')
def fryer(s): s.box((.44,.88,.74),(0,.44,0),STEEL,.01); [s.box((.16,.02,.42),(x,.885,.04),M('plain','b98a2e',gloss=.8),.002) for x in (-.1,.1)]; [s.box((.15,.09,.30),(x,.95,.0),M('metal','8b9094'),.004) for x in (-.1,.1)]; [s.tube([(x,.99,.15),(x,1.04,.42)],.009,BLACK,6) for x in (-.1,.1)]; s.solid((0,.45,0),(.44,.9,.74),surf='metal')
def hood(s,w=2.2,y=1.95): P=[(-.42,0),(.42,0),(.30,.42),(-.42,.42)]; s.poly([(-b if False else a,b) for a,b in P],w,STEEL,(0,y,0),yaw=-90); s.box((w-.1,.02,.7),(0,y+.004,0),M('metal','6d7276'),.002); s.solid((0,y+.2,0),(w,.4,.84),surf='metal')
def wire_shelf(s,w=1.2,d=.45,h=1.8,stuff='boxes'):
    [s.cyl(.014,h,(x*(w/2-.02),0,z*(d/2-.02)),CHROME,6) for x in (-1,1) for z in (-1,1)]; r=s.rng
    for k in range(4):
        y=.18+k*(h-.25)/3; s.box((w,.02,d),(0,y,0),M('metal','aab0b4'),.004)
        if k<3:
            x=-w/2+.05
            while x<w/2-.18:
                q=r.uniform(.16,.34); hh=r.uniform(.14,.36); t=r.integers(4)
                if x+q>w/2-.03: break
                if t==0: s.lathe([(0,0),(q*.38,0),(q*.38,hh*.8),(0,hh*.8)],(x+q/2,y+.01,0),M('plain',['b8432f','e3d9c0','4d6e59','c9a13a'][r.integers(4)],gloss=.4),12)
                else: s.box((q-.02,hh,d*.75),(x+q/2,y+.012+hh/2,0),M('cardboard') if t<3 else M('plain',['e9e4d8','6b8ba4','a34a3a'][r.integers(3)]),.006)
                x+=q
    s.solid((0,h/2,0),(w,h,d),surf='metal')
def pendant(s,y,drop=.8,c='b5342b',power=11.0): s.cyl(.004,drop,(0,y-drop,0),BLACK,5); s.lathe([(.18,-.16),(.15,-.06),(.05,.0),(.02,.03),(0,.03)],(0,y-drop,0),PLASTIC(c),18); s.lathe([(0,-.02),(.05,-.02),(.145,-.07),(.176,-.16)],(0,y-drop,0),M('plain','fff2d6',glow=.55),18); s.ball(.045,(0,y-drop-.09,0),GLOW('fff0cf',1.0),10,6); s.lamp((0,y-drop-.15,0),(.26,.26),'ffdca8',power,False)
def ceiling_panel(s,x,y,z,w=1.2,d=.3,power=7.0,c='fff6e6'): s.box((w+.06,.06,d+.06),(x,y-.03,z),WHITE,.008); s.lamp((x,y-.065,z),(w,d),c,power)
def round_lamp(s,x,y,z,r=.2,power=9.0,c='fff3e2'): s.lathe([(0,-.09),(r*.6,-.085),(r*.95,-.05),(r,-.0)],(x,y,z),M('plain','fff3dc',glow=.85),18); s.lamp((x,y-.095,z),(r*1.6,r*1.6),c,power,False)
# ---------------------------------------------------------------- shops
def counter(s,w,d=.6,h=1.02,front=None,top=None,kick=True,base=None):
    front=front or M('panelling','b5342b'); s.box((w,h-.05,d-.06),(0,h/2,0),front,.006); s.box((w+.04,.05,d+.10),(0,h,0),top or M('marble'),.014)
    if kick: s.box((w+.004,.10,d-.03),(0,.05,0),base or CHROME,.004); [s.box((w+.01,.022,.012),(0,y,d/2-.028),CHROME,.002) for y in (h-.16,h-.22)]
    s.solid((0,h/2,0),(w,h+.04,d),surf='wood')
def register(s,y=0): s.box((.36,.10,.36),(0,y+.05,0),M('plain','3a3f45'),.012); s.box((.30,.16,.05),(0,y+.22,.02),BLACK,.01,pitch=-18); s.box((.25,.12,.004),(0,y+.225,-.012),M('plain','6fb3c9',glow=.7),.001,pitch=-18); s.box((.26,.02,.16),(0,y+.11,-.09),M('plain','cfd3d6'),.004,pitch=-10)
def gondola(s,w=2.4,h=1.55,tex='goods',u=0.0,both=True,cap=None):
    m=M('metal','e6e4dc'); s.box((w,.14,.86 if both else .46),(0,.07,0 if both else .2),m,.006); s.box((w,h,.04),(0,h/2,0),m,.004); rows=int((h-.18)/.42)
    for f in ((0,180) if both else (0,)):
        with s.at(yaw=f):
            for r in range(rows): y=.15+r*.42; dd=.40-.03*r; s.box((w,.022,dd),(0,y,.02+dd/2),m,.004); s.box((w,.035,.012),(0,y+.004,.025+dd),M('plain',['d6402f','f0b429','2f7fc4'][r%3]),.002)
            for r in range(rows): y=.165+r*.42; dd=.40-.03*r; me=METERS[LAYER[tex]]; k=(r+int(u*7)+(f>0))%4; q=u+r*.31+f*.002; front(s,w-.04,y,.385,dd-.02,M(tex),q,w/me,(k+1)/4,k/4+.01); s.quad([(-w/2+.02,y+.36,dd-.02),(w/2-.02,y+.36,dd-.02),(w/2-.02,y+.36,.03),(-w/2+.02,y+.36,.03)],M('plain','6e655a'))
    for x in (-1,1): e=[(-.40,0),(.40,0),(.40,.55),(.32,h),(-.32,h),(-.40,.55)] if both else [(-.02,0),(.42,0),(.42,.55),(.34,h),(-.02,h)]; s.poly([(-a,b) for a,b in e][::-1],.018,m,(x*(w/2+.007),0,0),yaw=90)
    s.solid((0,h/2,0 if both else .2),(w,h,.80 if both else .42),surf='metal')
    if cap: s.sign(cap,min(w*.8,1.6),(0,h+.22,.0),back=m); s.sign(cap,min(w*.8,1.6),(0,h+.22,.0),yaw=180)
def cooler(s,n=3,u=0.0,c='2c62a8'):
    w=n*.75; h=2.05; b=M('plain','23272c'); s.box((w+.1,h,.05),(0,h/2,-.36),b,.004); [s.box((.05,h,.76),(x*(w/2+.025),h/2,0),b,.006) for x in (-1,1)]; s.box((w+.1,.26,.80),(0,h-.02,.0),M('plain',c),.01); s.box((w+.1,.16,.76),(0,.08,0),b,.006); s.sign('dairy',min(w*.8,1.5),(0,h-.02,.41),glow=.4)
    for r in range(4): y=.20+r*.42; s.box((w,.016,.52),(0,y,-.08),M('metal','cfd4d6'),.002); me=METERS[LAYER['bottles']]; k=(r+int(u*5))%4; front(s,w,y+.008,.392,.12,M('bottles',glow=.22),u+r*.23,w/me,(k+1)/4,k/4+.02)
    for i in range(n+1): s.box((.045,h-.30,.05),(-w/2+i*.75,(h-.30)/2+.16,.355),M('metal','aeb4b8'),.006)
    for i in range(n): s.glass([(-w/2+i*.75+.02,.18,.36),(-w/2+(i+1)*.75-.02,.18,.36),(-w/2+(i+1)*.75-.02,h-.16,.36),(-w/2+i*.75+.02,h-.16,.36)]); s.box((.02,.4,.03),(-w/2+(i+1)*.75-.10,1.05,.395),CHROME,.004)
    s.lamp((0,h-.17,.24),(w*.9,.06),'eaf4ff',5.0); s.solid((0,h/2,0),(w+.1,h,.78),surf='glass')
def produce(s,w=1.8,k=0):
    m=WDD; s.box((w,.62,.95),(0,.31,0),m,.012); cols=[['c8362b','7fae3f','e8a02e'],['e06f2a','d8c93a','8a4a8f'],['6f9d3c','b83a2c','efd36b']][k%3]; r=s.rng
    for i in range(3):
        x=-w/2+w*(i+.5)/3; s.box((w/3-.03,.12,.90),(x,.70,.0),WDW,.008,pitch=12); 
        for a in range(6):
            for b in range(4): s.ball(.052,(x-w/6+.075+b*(w/3-.15)/3+r.uniform(-.01,.01),.79+.17*(1-a/5)-.10+r.uniform(0,.015),-.36+a*.145),M('plain',cols[i],gloss=.35),8,5)
    s.solid((0,.38,0),(w,.80,.95),surf='wood')
def checkout(s): s.box((.62,.86,2.0),(0,.43,0),M('panelling','d9d4c8'),.01); s.box((.64,.04,2.02),(0,.87,0),STEEL,.008); s.box((.42,.012,1.1),(0,.894,.35),M('plain','25282c'),.002); s.sign('checkout',.9,(0,2.05,.2),back=WHITE); s.sign('checkout',.9,(0,2.05,.2),yaw=180); s.box((.03,1.2,.03),(.0,1.45,.2),IRON,.004); s.solid((0,.45,0),(.62,.9,2.0),surf='wood'); 
def washer(s,c='eef0ef',door='3a4a55',h=.98): m=PLASTIC(c); s.box((.68,h,.68),(0,h/2,0),m,.015); s.box((.66,.14,.02),(0,h-.10,.342),M('plain','3f6f86'),.004); s.lathe([(.155,0),(.21,.0),(.225,.03),(.19,.05),(.155,.045)],(0,h*.44,.335),CHROME,20,pitch=90); s.lathe([(.158,.0),(.12,.035),(.06,.055),(0,.06)],(0,h*.44,.352),M('plain',door,gloss=1),18,pitch=90); [s.cyl(.02,.02,(x,h-.10,.35),WHITE,10,pitch=90) for x in (-.24,-.17)]; s.box((.14,.05,.006),(.16,h-.10,.355),M('plain','7fd0a0',glow=.8),.001); s.solid((0,h/2,0),(.68,h,.68),surf='metal')
def dryers(s): 
    for k in range(2):
        with s.at(0,k*.98,0): washer(s,'e3e5e6','4a3d33')
def espresso(s,y): s.box((.72,.38,.46),(0,y+.27,0),STEEL,.03); s.box((.74,.06,.50),(0,y+.05,0),BLACK,.01); s.box((.70,.10,.03),(0,y+.42,.23),M('plain','a23a2c',gloss=.5),.01); [s.cyl(.035,.05,(x,y+.20,.20),CHROME,10) for x in (-.18,.18)]; [s.tube([(x,y+.22,.22),(x,y+.20,.36)],.012,BLACK,6) for x in (-.18,.18)]; [mug(s,-.24+i*.12,y+.46,-.02) for i in range(5)]
def pastry_case(s,w=1.4,h=1.25):
    s.box((w,.50,.70),(0,.25,0),WDD,.01); s.box((w,.05,.72),(0,.525,0),M('marble'),.008); s.box((w,.03,.50),(0,h,-.08),STEEL,.006); [s.box((.02,h-.54,.50),(x*(w/2-.01),(h+.54)/2,-.08),STEEL,.002) for x in (-1,1)]; s.box((w-.05,.012,.40),(0,.88,-.08),M('metal','cfd4d6'),.002); s.glass([(-w/2,.55,.33),(w/2,.55,.33),(w/2,h,.17),(-w/2,h,.17)]); r=s.rng
    for y in (.55,.89):
        for i in range(int(w/.17)):
            x=-w/2+.12+i*.165; t=r.integers(3); c=['c98a42','8a5226','e8c98a'][r.integers(3)]
            for z in (-.16,.02):
                if t==0: s.tube([(x+.045*math.cos(a),y+.03,z+.045*math.sin(a)) for a in np.linspace(0,6.283,11)],.024,M('plain',c),7,False)
                elif t==1: s.lathe([(0,0),(.034,0),(.046,.045),(.05,.06),(.03,.09),(0,.095)],(x,y,z),M('plain',c),9)
                else: s.box((.09,.04,.06),(x,y+.02,z),M('plain',c),.015)
    s.lamp((0,h-.02,-.08),(w*.85,.08),'fff1d8',4.0); s.solid((0,h/2,-.02),(w,h,.66),surf='glass')
def jukebox(s): c=M('plain','a8322a',gloss=.6); s.box((.88,.98,.56),(0,.49,0),WDK,.03); pts=[(-.44,0)]+[(.44*math.cos(a),.44*math.sin(a)) for a in np.linspace(np.pi,0,17)]+[(.44,0)]; s.poly(pts[1:-1][::-1],.54,WDK,(0,.97,0)); [s.tube([(-r,.12,.285),(-r,.97,.285)]+[(r*math.cos(a),.97+r*math.sin(a),.285) for a in np.linspace(np.pi,0,13)]+[(r,.12,.285)],.028,M('plain',q,glow=.9),8) for r,q in ((.39,'ffb347'),(.32,'ff5f4a'))]; s.box((.52,.34,.02),(0,.95,.285),M('plain','ffe2a8',glow=.55),.006); s.box((.50,.28,.02),(0,.42,.285),CHROME,.01); [s.box((.50,.012,.012),(0,.32+i*.05,.30),c,.002) for i in range(5)]; s.solid((0,.7,0),(.88,1.4,.56),surf='wood')
def arcade_cab(s,c='3b3f8f'): m=M('plain',c,gloss=.4); P=[(-.38,0),(.30,0),(.34,.85),(.40,.98),(.12,1.12),(.02,1.55),(.22,1.62),(.22,1.85),(-.38,1.85)]; [s.poly(P,.03,m,(x*.32,0,0),yaw=-90,side=BLACK) for x in (-1,1)]; s.box((.61,.85,.5),(0,.425,.0),BLACK,.004); s.box((.61,.05,.34),(0,.96,.21),BLACK,.006,pitch=22); s.box((.61,1.0,.12),(0,1.35,-.3),BLACK,.002); s.sign('arcade',.54,(0,1.34,.06),pitch=-14,glow=.9); s.sign('st_main',.56,(0,1.735,.215),glow=.0) if False else s.box((.60,.19,.03),(0,1.735,.205),M('plain','ff9d3b',glow=.7),.004); s.ball(.022,(-.14,1.06,.22),M('plain','d6402f'),8,6); s.cyl(.007,.07,(-.14,.98,.22),CHROME,6); [s.cyl(.017,.02,(.02+i*.07,.975,.23),M('plain',q,glow=.3),8) for i,q in enumerate(('e8c93a','3aa0e8','5ac06a'))]; s.solid((0,.93,0),(.66,1.86,.74),surf='wood')
def vending(s,c='b5262a'): s.box((.92,1.85,.78),(0,.925,0),M('plain',c,gloss=.5),.02); me=1.6; [s.quad([(-.36,.62+r*.39,.394),(.22,.62+r*.39,.394),(.22,.99+r*.39,.394),(-.36,.99+r*.39,.394)],M('bottles',glow=.55),uv=[(.1*r,(r%4+1)/4),(.1*r+.36,(r%4+1)/4),(.1*r+.36,(r%4)/4+.02),(.1*r,(r%4)/4+.02)]) for r in range(3)]; s.box((.16,.5,.02),(.34,1.25,.395),BLACK,.004); s.box((.12,.05,.005),(.34,1.42,.407),M('plain','8fe0b0',glow=1.0),.001); s.box((.56,.22,.02),(-.07,.36,.39),BLACK,.006); s.solid((0,.925,0),(.92,1.85,.78),surf='metal')
def record_bin(s,w=1.4,u=0):
    s.box((w,.62,.75),(0,.31,0),WDD,.01); s.box((w,.25,.03),(0,.74,.36),WDD,.006); s.box((w,.25,.03),(0,.74,-.36),WDD,.006); [s.box((.02,.25,.70),(x,.74,0),WDD,.004) for x in np.linspace(-w/2+.01,w/2-.01,4)]; r=s.rng; cs=['b8432f','e3b84a','3f6f86','e9e0cc','2b2f35','6f9d6a','8a4a7a']
    for i in range(3):
        x=-w/2+w*(i+.5)/3
        for k in range(11): s.box((w/3-.06,.30,.010),(x,.79+r.uniform(-.01,.02),.29-k*.055),M('plain',cs[r.integers(7)],gloss=.3),.001,pitch=-14,cell=9)
    s.solid((0,.43,0),(w,.86,.75),surf='wood')
def boxes(s,k=0):
    L=[[(.5,.4,.4,0,0,0,5),(.4,.35,.4,.02,.4,.01,-12),(.45,.3,.35,.52,0,.05,24)],[(.6,.45,.5,0,0,0,-8),(.35,.3,.3,.55,0,.1,30)],[(.45,.5,.45,0,0,0,12),(.45,.45,.45,-.5,0,.05,-6),(.4,.35,.4,-.22,.48,0,20)]][k%3]
    for w,h,d,x,y,z,a in L: s.box((w,h,d),(x,y+h/2,z),M('cardboard'),.006,yaw=a,solid='soft'); s.box((w+.002,.003,.05),(x,y+h+.001,z),M('plain','c9a878'),.001,yaw=a); s.box((.05,h*.3,.003),(x+math.sin(math.radians(a))*d/2,y+h*.85,z+math.cos(math.radians(a))*d/2),M('plain','c9a878'),.001,yaw=a)
def bin_(s,c='4d5358',h=.62): s.lathe([(0,0),(.15,0),(.19,h),(.20,h+.01),(.175,h),(.14,.05),(0,.05)],(0,0,0),M('plain',c),14); s.solid((0,h/2,0),(.32,h,.32),surf='metal')
def workbench(s,w=1.8): s.box((w,.06,.62),(0,.88,0),WD,.008); legs(s,w,.62,.85,.08,WD,.02); s.box((w-.1,.03,.5),(0,.25,0),WD,.004); s.box((w,.9,.02),(0,1.45,-.30),M('plain','8f7a5e'),.004); [s.box((.02,.26,.02),(-w/2+.2+i*.17,1.55,-.28),M('metal','8b9094') if i%2 else M('plain','c0452f'),.004) for i in range(8)]; [s.box((.07,.05,.02),(-w/2+.2+i*.17,1.70,-.28),M('metal','6d7276'),.004) for i in range(0,8,3)]; s.box((.42,.20,.22),(-.4,1.01,0),M('plain','b5262a',gloss=.4),.012); s.tube([(-.55,1.11,0),(-.55,1.17,0),(-.25,1.17,0),(-.25,1.11,0)],.01,BLACK,6); s.box((.16,.14,.12),(.55,.98,.12),M('metal','4f6d86'),.01); s.solid((0,.46,0),(w,.92,.62),surf='wood')
def bike(s,c='3f7f8f'):
    m=M('plain',c,gloss=.5); R=.32
    for z in (-.52,.52): s.tube([(0,R+R*math.sin(a),z+R*math.cos(a)) for a in np.linspace(0,6.283,25)],.018,BLACK,6,False); [s.tube([(0,R,z),(0,R+R*math.sin(a),z+R*math.cos(a))],.0025,CHROME,3,False) for a in np.linspace(0,6.283,13)[:-1]]
    F=[(0,.30,.06),(0,.78,.18)],[(0,.30,.06),(0,.74,-.36)],[(0,.78,.18),(0,.78,-.34)],[(0,.30,.06),(0,R,.52)],[(0,.78,.18),(0,R,.52)],[(0,.86,-.33),(0,R,-.52)],[(0,.78,.18),(0,.90,.21)]
    [s.tube(q,.015,m,7) for q in F]; s.box((.13,.04,.25),(0,.93,.21),BLACK,.018); s.tube([(-.26,.98,-.26),(-.10,.97,-.34),(.10,.97,-.34),(.26,.98,-.26)],.013,BLACK,7); s.tube([(0,.97,-.34),(0,.84,-.34)],.013,CHROME,6)
# ---------------------------------------------------------------- the street
def street_lamp(s,h=5.2):
    s.lathe([(0,0),(.16,0),(.16,.25),(.10,.40),(.065,.5),(.05,h-.5),(.045,h)],(0,0,0),GREEN,12); s.tube([(0,h-.15,0),(0,h+.25,.25),(0,h+.38,.75),(0,h+.36,1.15)],[.045,.04,.035,.03],GREEN,8); s.box((.30,.11,.62),(0,h+.33,1.30),GREEN,.04); s.box((.22,.02,.46),(0,h+.275,1.32),M('plain','fff4dc',glow=.25),.004); s.solid((0,h/2,0),(.18,h,.18),surf='metal')
def hydrant(s): m=M('plain','c9382a',gloss=.35); s.lathe([(0,0),(.16,0),(.16,.05),(.115,.07),(.115,.46),(.145,.48),(.145,.53),(.12,.55),(.10,.64),(.04,.70),(.03,.75),(0,.75)],(0,0,0),m,14); [s.cyl(.055,.10,(x*.10,.38,0),m,10,roll=-90*x) for x in (-1,1)]; s.cyl(.07,.11,(0,.36,.09),m,10,pitch=90); [s.cyl(.03,.03,(x*.19,.38,0),M('plain','e8e0cc'),8,roll=-90*x) for x in (-1,1)]; s.solid((0,.37,0),(.3,.75,.3),surf='metal')
def mailbox(s): m=M('plain','2f5f9e',gloss=.4); s.box((.52,.78,.50),(0,.60,0),m,.012); s.lathe([(.25,0),(.25,.52)],(-.26,.99,0),m,18,roll=-90); [s.lathe([(0,0),(.25,0)],(x*.26,.99,0),m,18,roll=90*x) for x in (-1,1)]; s.box((.40,.05,.02),(0,1.02,.248),BLACK,.004); s.box((.30,.10,.005),(0,.72,.253),WHITE,.001); [s.box((.05,.22,.05),(x*.22,.11,z*.2),IRON,.004) for x in (-1,1) for z in (-1,1)]; s.solid((0,.62,0),(.52,1.24,.5),surf='metal')
def trash_can(s): m=GREEN; [s.box((.018,.78,.035),(.25*math.cos(a),.40,.25*math.sin(a)),m,.004,yaw=90-math.degrees(a)) for a in np.arange(16)*np.pi/8]; [s.tube([(.255*math.cos(a),y,.255*math.sin(a)) for a in np.linspace(0,6.283,19)],.014,m,6,False) for y in (.08,.78)]; s.cyl(.21,.75,(0,.0,0),M('plain','23272b'),14); s.lathe([(.135,.86),(.27,.80),(.27,.84),(.16,.93),(.14,.93),(.135,.86)],(0,0,0),m,16); s.solid((0,.45,0),(.44,.9,.44),surf='metal')
def bench(s,w=1.6): [s.box((w,.035,.085),(0,.45,-.19+i*.105),WDD,.008) for i in range(5)]; [s.box((w,.085,.035),(0,.60+i*.115,-.26-i*.02),WDD,.008,pitch=-8) for i in range(3)]; [(s.tube([(x*(w/2-.15),0,.24),(x*(w/2-.15),.42,.24),(x*(w/2-.15),.43,-.24),(x*(w/2-.15),.88,-.31)],.02,IRON,7),s.tube([(x*(w/2-.15),.43,-.22),(x*(w/2-.15),0,-.30)],.02,IRON,7),s.tube([(x*(w/2-.15),.42,.24),(x*(w/2-.15),.64,.22),(x*(w/2-.15),.66,-.24)],.018,IRON,7)) for x in (-1,1)]; s.solid((0,.23,0),(w,.46,.52),surf='wood'); s.solid((0,.66,-.29),(w,.44,.08),surf='wood')
def tree(s,h=6.0,r=1.9,seed=0,grate=True,tint='e8f6d0',n=95):
    g=np.random.default_rng(seed); t=h*.42; b=M('bark'); lean=g.uniform(-.15,.15,2); s.tube([(0,0,0),(lean[0]*.3,t*.5,lean[1]*.3),(lean[0],t,lean[1]),(lean[0]*1.5,h*.72,lean[1]*1.5)],[.15,.12,.10,.04],b,9); blobs=[]
    for i in range(6): a=i*1.05+g.uniform(-.3,.3); q=r*g.uniform(.45,.75); e=(lean[0]+q*math.cos(a),h*g.uniform(.56,.80),lean[1]+q*math.sin(a)); s.tube([(lean[0],t*g.uniform(.82,1.0),lean[1]),((lean[0]+e[0])/2,(t+e[1])/2+.1,(lean[1]+e[2])/2),e],[.06,.045,.02],b,6); blobs.append((e,r*g.uniform(.42,.60)))
    blobs.append(((lean[0],h*.86,lean[1]),r*.62)); mid=np.array([lean[0],h*.66,lean[1]])
    for i in range(n): c,q=blobs[g.integers(len(blobs))]; v=g.normal(size=3); v/=np.linalg.norm(v); v[1]*=.8; p=np.array(c)+v*q*g.uniform(.55,1.0); m=M('plain',tint).but(tint=lin(hexc(tint))*g.uniform(.78,1.12)); s.card(p,g.uniform(1.0,1.5),g.random()*6.3,g.uniform(-1.2,1.2),m,1.0,mid-np.array([0,.6,0]),g.random()*3)
    s.solid((0,t/2,0),(.28,t,.28),surf='wood')
    if grate: s.box((1.15,.02,1.15),(0,.004,0),M('metal','4a4d50'),.004); s.box((.8,.012,.8),(0,.018,0),M('dirt'),.002)
def bush(s,w=.9,h=.8,d=.9,n=16,seed=0,tint='d8edc0',solid=True):
    g=np.random.default_rng(seed)
    for i in range(n): v=g.normal(size=3); v/=np.linalg.norm(v); v[1]=abs(v[1])*.9; s.card((v[0]*w*.33,h*.35+v[1]*h*.38,v[2]*d*.33),min(w,h,1.2)*g.uniform(.75,1.0),g.random()*6.3,g.uniform(-.9,.9),M('plain',tint).but(tint=lin(hexc(tint))*g.uniform(.75,1.05)),.35,(0,0,0),g.random()*3)
    if solid: s.solid((0,h*.4,0),(w*.8,h*.8,d*.8),layer=BUSH)   # nothing solid: it only slows RC cars down
def hedge(s,L,h=1.0,d=.7,seed=0,tint='c4dcae'):
    g=np.random.default_rng(seed); n=int(L*h*26)
    # Leaves all the way through, darker towards the middle, because people walk into it.
    for i in range(int(L*h*34)): x=g.uniform(-L/2+.08,L/2-.08); y=g.uniform(.10,h*.86); z=g.uniform(-d*.28,d*.28); s.card((x,y,z),g.uniform(.44,.62),g.random()*6.3,g.uniform(-.9,.9),M('plain',tint).but(tint=lin(hexc(tint))*g.uniform(.34,.60)),.12,(x,h*.3,0),g.random()*3)
    for i in range(n): f=g.integers(5); x=g.uniform(-L/2,L/2); y=g.uniform(.12,h); z=g.uniform(-d/2,d/2); p={0:(x,y,d*.40),1:(x,y,-d*.40),2:(x,h*.93,z),3:(x,h*.93,z),4:(x,y,d*.40 if i%2 else -d*.40)}[int(f)]; s.card(p,g.uniform(.42,.62),g.random()*6.3,g.uniform(-1,1),M('plain',tint).but(tint=lin(hexc(tint))*g.uniform(.72,1.05)),.2,(p[0],h*.3,0),g.random()*3)
    s.solid((0,h/2,0),(L,h,d*.9),layer=BUSH)
def planter(s,w=1.4,d=.5,h=.45,c='a99f90',flowers=True,seed=0):
    s.box((w,h,d),(0,h/2,0),M('concrete',c),.02); s.box((w-.10,.02,d-.10),(0,h+.002,0),M('dirt'),.002); g=np.random.default_rng(seed)
    for i in range(int(w*7)): s.card((g.uniform(-w/2+.15,w/2-.15),h+.16,g.uniform(-d/2+.1,d/2-.1)),.42,g.random()*6.3,g.uniform(-.4,.4),M('plain','d2ebb8'),.4,(0,h-.2,0),g.random()*3)
    if flowers: [s.ball(.032,(g.uniform(-w/2+.1,w/2-.1),h+g.uniform(.20,.38),g.uniform(-d/2+.08,d/2-.08)),M('plain',['e8564a','f2c14a','f4f0e6','c86ab0'][g.integers(4)]),6,4) for i in range(int(w*14))]
    s.solid((0,h/2,0),(w,h,d),surf='concrete')
def meter(s): s.cyl(.028,1.1,(0,0,0),IRON,8); s.lathe([(0,1.10),(.06,1.10),(.085,1.18),(.085,1.34),(.05,1.42),(0,1.43)],(0,0,0),M('metal','6d7a82',gloss=.4),12,squash=(1,.7)); s.box((.09,.05,.01),(0,1.33,.056),M('plain','1f2a24',gloss=.8),.002); s.solid((0,.7,0),(.14,1.4,.14),surf='metal')
def news_box(s,c='c9a02e'): s.box((.46,.72,.42),(0,.66,0),M('plain',c,gloss=.35),.015); s.box((.38,.34,.01),(0,.78,.212),M('plain','2a2e31',gloss=.9),.004); s.sign('newspaper',.24,(0,.78,.222)); [s.box((.04,.30,.04),(x*.19,.15,z*.17),IRON,.004) for x in (-1,1) for z in (-1,1)]; s.solid((0,.51,0),(.46,1.02,.42),surf='metal')
def bus_shelter(s):
    m=IRON; W,D,H=3.4,1.3,2.4; [s.box((.07,H,.07),(x*(W/2-.04),H/2,z*(D/2-.04)),m,.006) for x in (-1,1) for z in (-1,1)]; s.box((W+.3,.10,D+.35),(0,H+.05,.05),M('plain','3a4147'),.02); s.box((W-.1,.05,.04),(0,.25,-D/2+.04),m,.004); s.box((.04,.05,D-.1),(-W/2+.04,.25,0),m,.004); s.glass([(-W/2+.08,.28,-D/2+.04),(W/2-.08,.28,-D/2+.04),(W/2-.08,H-.1,-D/2+.04),(-W/2+.08,H-.1,-D/2+.04)]); s.glass([(-W/2+.04,.28,-D/2+.08),(-W/2+.04,.28,D/2-.08),(-W/2+.04,H-.1,D/2-.08),(-W/2+.04,H-.1,-D/2+.08)])
    s.box((.08,1.9,1.05),(W/2-.04,1.2,0),m,.01); s.sign('poster_music',.95,(W/2+.005,1.2,0),yaw=90,glow=.25); s.sign('poster_sun',.95,(W/2-.085,1.2,0),yaw=-90,glow=.25)
    with s.at(-.4,0,-.3): bench(s,1.8)
    s.solid((0,H/2,-D/2+.04),(W,H,.08),layer=CLIP); s.solid((-W/2+.04,H/2,0),(.08,H,D),layer=CLIP); s.solid((W/2-.04,1.2,0),(.10,2.4,1.1),surf='metal'); s.solid((0,H+.05,.05),(W+.3,.1,D+.35),surf='metal')
def dumpster(s,c='3f6b52'):
    m=M('metal_worn',c) if False else M('metal',c,gloss=.15); W,D,H=1.9,1.1,1.15; s.box((W,H-.15,D),(0,H/2+.05,0),m,.015); [s.box((.05,H-.2,.05),(-W/2+.2+i*.375,H/2+.05,D/2+.02),m,.008) for i in range(5)]; s.box((W+.06,.06,D+.06),(0,H,0),m,.01); [s.box((W/2-.02,.045,D+.08),(x*W/4,H+.05+(.10 if x>0 else 0),0),BLACK,.012,pitch=-3 if x<0 else -14) for x in (-1,1)]; [s.cyl(.072,.05,(x*.75+.025,.07,z*.4),BLACK,10,roll=90) for x in (-1,1) for z in (-1,1)]; s.solid((0,.62,0),(W,1.24,D),surf='metal')
def ac_unit(s,big=False): k=1.4 if big else 1.0; [s.box((.08,.09,.80*k),(x*.34*k,.045,0),M('concrete','8d8a84'),.004) for x in (-1,1)]; s.box((.95*k,.70*k,.85*k),(0,.35*k+.08,0),M('metal','d5d6d2'),.015); [s.box((.90*k,.02,.01),(0,.18+i*.075*k,.43*k),M('plain','6d7276'),.002) for i in range(int(8))]; s.cyl(.32*k,.03,(0,.70*k+.08,0),M('metal','3d4246'),18); [s.box((.62*k,.008,.012),(0,.735*k+.08,0),STEEL,.001,yaw=a) for a in (0,30,60,90,120,150)]; s.solid((0,.4*k,0),(.95*k,.8*k,.85*k),surf='metal')
def wall_ac(s): s.box((.62,.40,.40),(0,0,.14),M('metal','d9d8d0'),.012); [s.box((.56,.012,.006),(0,-.14+i*.05,.342),M('plain','7b8084'),.001) for i in range(6)]
def vent(s,h=.7): s.cyl(.11,h,(0,0,0),M('metal','b9bdbf'),12); s.lathe([(0,h+.12),(.20,h+.02),(.20,h)],(0,0,0),M('metal','b9bdbf'),12)
def pole_sign(s,name,w,h=2.3,extra=None): s.cyl(.03,h+.2,(0,0,0),M('metal','9aa0a3'),8); s.sign(name,w,(0,h-.1,.04),back=M('metal','9aa0a3')); s.solid((0,h/2,0),(.08,h,.08),surf='metal'); extra and s.sign(extra,w,(0,h-.6,.04),back=M('metal','9aa0a3'))
def stop_sign(s): s.cyl(.03,2.5,(0,0,0),M('metal','9aa0a3'),8); o=[(.38*math.cos(a),.38*math.sin(a)) for a in np.arange(8)*np.pi/4+np.pi/8]; s.poly(o,.015,M('plain','f4f2ec'),(0,2.2,.045)); s.poly([(x*.93,y*.93) for x,y in o],.012,M('plain','bf2a24',gloss=.3),(0,2.2,.0520)); letters(s,'STOP','anton',.30,.006,M('plain','f6f4ee'),M('plain','f6f4ee'),(0,2.2,.0615)); s.solid((0,1.2,0),(.08,2.4,.08),surf='metal')
def street_names(s,a='st_main',b='st_west'): s.cyl(.035,3.0,(0,0,0),GREEN,8); s.sign(a,.95,(0,2.86,0),back=GREEN); s.sign(a,.95,(0,2.86,0),yaw=180); s.sign(b,.95,(0,2.62,0),yaw=90,back=GREEN); s.sign(b,.95,(0,2.62,0),yaw=-90); s.solid((0,1.5,0),(.1,3,.1),surf='metal')
def traffic_light(s,arm=3.6,h=4.9):
    m=GREEN; s.lathe([(0,0),(.17,0),(.17,.3),(.09,.45),(.07,h)],(0,0,0),m,12); s.tube([(0,h-.2,0),(0,h+.05,arm*.3),(0,h+.12,arm)],[.055,.05,.035],m,8); s.solid((0,h/2,0),(.2,h,.2),surf='metal')
    for z,y in ((arm-.15,h-.42),(arm*.55,h-.48)):
        for yaw in (90,-90):
            with s.at(0,y,z,yaw): s.box((.30,.86,.18),(0,0,.12),M('plain','2a2f2c'),.02); [(s.cyl(.095,.02,(0,dy,.20),M('plain',c,glow=g),14,pitch=90),s.lathe([(.112,0),(.117,.14),(.110,.14),(.104,.0)],(0,dy,.205),M('plain','20242a'),12,pitch=90)) for dy,c,g in ((.27,'e2392c',.9 if yaw>0 else .05),(0,'8a6a1e',.0),(-.27,'2fae6a' if yaw<0 else '1c4a33',.9 if yaw<0 else .0))]
def power_pole(s,h=8.0,yaw=0): s.cyl(.15,h,(0,0,0),M('bark','c9b8a4'),10,r2=.11); s.box((2.2,.12,.10),(0,h-.6,.12),M('bark','b9a894'),.01); [s.lathe([(.03,0),(.05,.03),(.03,.07),(.045,.10),(.02,.14)],(x,h-.54,.12),M('plain','6f8f86',gloss=.7),8) for x in (-1,-.5,.5,1)]; s.cyl(.24,.75,(.34,h-1.9,.0),M('metal','8f979b'),14); s.solid((0,h/2,0),(.28,h,.28),surf='wood')
def wire(s,a,b,sag=.5,r=.012,n=9): t=np.linspace(0,1,n); a,b=np.array(a,float),np.array(b,float); s.tube([a+(b-a)*q-np.array([0,sag*4*q*(1-q),0]) for q in t],r,BLACK,4,False)
def fence(s,L,h=1.8,c='a98a68',gap=.0,solid=True):
    m=M('wood',c); n=int(L/.145); g=np.random.default_rng(int(L*100)); [s.box((.135,h+g.uniform(-.02,.02),.022),(-L/2+(i+.5)*L/n,h/2+.02,0),m.but(tint=m.tint*g.uniform(.85,1.08)),0,cell=1.9) for i in range(n)]; [s.box((L,.08,.035),(0,y,-.03),m,.004) for y in (.35,h-.3)]; k=max(1,round(L/2.4)); [s.box((.10,h+.05,.10),(-L/2+i*L/k,h/2+.02,-.07),m,.008) for i in range(k+1)]; solid and s.solid((0,h/2,0),(L,h,.10),surf='wood')
def picket(s,L,h=.95,c='f0ece2'):
    m=M('paint',c); n=int(L/.13)
    for i in range(n): x=-L/2+(i+.5)*L/n; s.box((.075,h-.06,.02),(x,(h-.06)/2+.03,0),m,0,cell=2); s.tris([(x-.037,h-.03,.01),(x+.037,h-.03,.01),(x,h+.03,.01)],[(0,0,1)]*3,[(0,0),(1,0),(0,1)],[(0,1,2)],m); s.tris([(x-.037,h-.03,-.01),(x+.037,h-.03,-.01),(x,h+.03,-.01)],[(0,0,-1)]*3,[(0,0),(1,0),(0,1)],[(0,2,1)],m); [s.quad([(x+sg*.037,h-.03,sg*.01),(x+sg*.037,h-.03,-sg*.01),(x,h+.03,-sg*.01),(x,h+.03,sg*.01)],m) for sg in (-1,1)]
    [s.box((L,.06,.025),(0,y,-.02),m,.003) for y in (.25,h-.28)]; k=max(1,round(L/2)); [s.box((.09,h+.08,.09),(-L/2+i*L/k,(h+.08)/2,-.02),m,.008) for i in range(k+1)]; s.solid((0,h/2,0),(L,h,.08),surf='wood')
def umbrella_table(s,c='c2453a'): round_table(s,.45,.74,M('metal','e6e4dc')); s.cyl(.02,1.75,(0,.70,0),CHROME,8); n=8; [s.tris([(0,2.55,0),(1.25*math.cos(a),2.12,1.25*math.sin(a)),(1.25*math.cos(b),2.12,1.25*math.sin(b))],[(math.cos(a)*.3,.95,math.sin(a)*.3)]*3,[(0,0),(1,0),(1,1)],[(0,2,1)],M('fabric',c if i%2 else 'f3ead8')) or s.tris([(0,2.545,0),(1.25*math.cos(a),2.115,1.25*math.sin(a)),(1.25*math.cos(b),2.115,1.25*math.sin(b))],[(-math.cos(a)*.3,-.95,-math.sin(a)*.3)]*3,[(0,0),(1,0),(1,1)],[(0,1,2)],M('fabric',c if i%2 else 'f3ead8',glow=.16)) for i,(a,b) in enumerate(zip(np.arange(n)*2*np.pi/n,(np.arange(n)+1)*2*np.pi/n))]
def pallet(s): [s.box((1.1,.02,.10),(0,.13,-.42+i*.14),M('wood','c9a878'),.003) for i in range(7)]; [s.box((.09,.10,.95),(x,.06,0),M('wood','b8946a'),.004) for x in (-.5,0,.5)]; s.solid((0,.07,0),(1.1,.14,.95),surf='wood')
def crate(s,q=.5): m=M('wood','c49a68'); s.box((q-.04,q-.04,q-.04),(0,q/2,0),m.but(tint=m.tint*.7),0); [s.box((q,.07,.02),(0,y,z*(q/2-.01)),m,.003) for y in (.036,q-.036) for z in (-1,1)]; [s.box((.02,.07,q),(x*(q/2-.01),y,0),m,.003) for y in (.036,q-.036) for x in (-1,1)]; [s.box((.07,q,.022),(x*(q/2-.035),q/2,z*(q/2-.01)),m,.003) for x in (-1,1) for z in (-1,1)]; [s.box((.022,q,.07),(x*(q/2-.01),q/2,z*(q/2-.035)),m,.003) for x in (-1,1) for z in (-1,1)]; s.solid((0,q/2,0),(q,q,q),surf='wood')
def bbq(s): s.lathe([(0,.62),(.14,.63),(.26,.72),(.30,.86),(.30,.88),(.26,.98),(.14,1.07),(0,1.09)],(0,0,0),BLACK,16); [s.tube([(.18*math.cos(a),.66,.18*math.sin(a)),(.30*math.cos(a),0,.30*math.sin(a))],.012,CHROME,6) for a in (0,2.1,4.2)]; s.box((.10,.02,.03),(0,1.11,0),WDD,.004); s.solid((0,.55,0),(.5,1.1,.5),surf='metal')
