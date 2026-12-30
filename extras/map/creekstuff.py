"""What stands in and around the creek: wooden footbridges with boards against curious eyes, things that end a straight view down
a bridge, boulders, fallen trees, landings with a boat, reeds. Used by creekside.py; the ground and the water are in land.py.

Everything here is made around its own middle, on the lawn: y = 0 is the height of the lawn (G in land.py), +z points to the front."""
from props import *
import kit
CLIP,PART=4,kit.PART
WATER=-1.07                       # seen from the lawn, see Creek.WATER in land.py
WOOD_=M('wood','b09c80'); BEAM=M('wood','7d624a'); BOARD=M('wood','b79c78'); STONE=M('concrete','a59e92'); SHINGLE=M('shingles','6b5d50')
def stone_skin(s,P,k,rows,r,m,tints,ups):
    """rings of k corners from bottom to top and one corner on top of it all. The pattern goes around the sides, and lies flat on top"""
    P=np.asarray(P,float); c=np.arange(k+1)%k; q=[]; uv=[]; n=[]; t=[]; T=[]; mid=P[:-1].reshape(rows,k,3)[:,:,[0,2]].mean((0,1))
    def corner(i,b): p=P[b*k+i]; v=np.array([p[0]-mid[0],0,p[2]-mid[1]])/r; v[1]=ups[b]; return p,v/np.linalg.norm(v)
    for b in range(rows):
        for j in range(k+1): p,v=corner(c[j],b); q.append(p); n.append(v); uv.append((j*2*math.pi*r/k/m.m,-p[1]/m.m)); t.append(tints[b])
    for b in range(rows-1):
        for j in range(k): i=b*(k+1)+j; T+=[(i,i+k+2,i+1),(i,i+k+1,i+k+2)]
    o=len(q)
    for i in range(k): p,v=corner(i,rows-1); q.append(p); n.append(v); uv.append((p[0]/m.m,p[2]/m.m)); t.append(tints[rows-1])
    q.append(P[-1]); n.append((0,1,0)); uv.append((P[-1][0]/m.m,P[-1][2]/m.m)); t.append(tints[rows]); T+=[(o+i,o+k,o+(i+1)%k) for i in range(k)]
    s.tris(q,n,uv,T,m,tint=m.tint*np.array(t)[:,None])
def rock(s,r,h,seed=0,solid=True,sink=.10):
    """a boulder, flat below"""
    g=np.random.default_rng(seed); k=8; a=np.arange(k)*2*np.pi/k+g.uniform(0,1); q=r*g.uniform(.80,1.12,k); m=M('concrete',['a39d90','8f8b82','b0a898'][seed%3]); ring=lambda f,y:[(q[i]*f*math.cos(a[i]),y*g.uniform(.92,1.06),q[i]*f*math.sin(a[i])) for i in range(k)]
    P=np.array(ring(.92,-sink)+ring(1.0,h*.35)+ring(.62,h*.86)+[(g.uniform(-.1,.1)*r,h,g.uniform(-.1,.1)*r)]); stone_skin(s,P,k,3,r,m,(.6,.78,1,1.05),(-.1,.35,1.2))
    if solid: s.hull(P[:-1],surf='concrete')
def boulder(s,r,h,seed=0,sink=.10):
    """a big one, tall enough to hide behind: steeper sides and a broad top. h = from the lawn (or wherever it is put) up"""
    g=np.random.default_rng(seed); k=9; a=np.arange(k)*2*np.pi/k+g.uniform(0,1); q=r*g.uniform(.84,1.10,k); m=M('concrete',['a39d90','8f8b82','b0a898'][seed%3]); lean=g.uniform(-.10,.10,2)*r; H=h+sink; P=[]
    for f,y in ((.98,0),(1.06,.22),(1.0,.52),(.86,.82),(.55,1.0)):
        for i in range(k): u=f*g.uniform(.94,1.06); P.append((q[i]*u*math.cos(a[i])+lean[0]*y,-sink+H*y*g.uniform(.97,1.02),q[i]*u*math.sin(a[i])+lean[1]*y))
    P.append((lean[0],h*1.03,lean[1])); P=np.array(P); stone_skin(s,P,k,5,r,m,(.55,.68,.86,.98,1.05,1.08),(-.2,.05,.25,.9,2.2))
    s.hull(P[:5*k],surf='concrete')
# ================================================================= footbridges
DECK=.12                          # how much higher than the lawn people walk on it
def footbridge_base(s,L,w=2.0,bed=-2.97):
    """what stays when the bridge is gone: stone sills on both banks, and posts in the water. L = its whole length, along x"""
    for x in (-1,1): s.box((.62,.34,w+.5),(x*(L/2-.42),-.10,0),STONE,.03,solid='concrete')
    for x in (-L/6,L/6):
        for z in (-w/2+.24,w/2-.24): s.cyl(.13,-.20-bed,(x,bed,z),BEAM,9,r2=.12); s.solid((x,(bed-.20)/2,z),(.23,-.20-bed,.23),surf='wood')
        s.box((.14,.14,w-.30),(x,-.29,0),BEAM,.01)
def footbridge(s,L,w=2.0,flip=1,bays=5):
    """planks, a railing on one side and boards on the other, taking turns, and a little roof over the middle. x = along the bridge"""
    b=L/bays; e=w/2-.07; n=int(L/.24); top=DECK+1.92; eave=DECK+2.30; closed=lambda i: flip if i%2==0 else -flip
    for i in range(n): s.box((L/n-.018,.06,w),(-L/2+L*(i+.5)/n,DECK-.03,0),WOOD_.but(tint=WOOD_.tint*(.84+.16*((i*7)%5)/4)),.006)
    for z in (-w/2+.20,w/2-.20):
        for i in range(bays): s.box((b,.20,.13),(-L/2+b*(i+.5),DECK-.16,z),BEAM,.01)
    for i in range(bays+1):       # posts, as tall as what they hold
        x=min(max(-L/2+i*b,-L/2+.07),L/2-.07)
        for z in (-1,1):
            h=eave if 0<i<bays else (top if closed(min(i,bays-1))==z else DECK+1.12); s.box((.12,h+.20,.12),(x,(h-.20)/2,z*e),BEAM,.01); s.solid((x,(h-.20)/2,z*e),(.12,h+.20,.12),layer=PART,surf='wood')
    for i in range(bays):
        x=-L/2+b*(i+.5); z=closed(i); k=round((b-.12)/.17); W=b-.12
        for j in range(k): s.box((W/k,1.80,.030),(x-W/2+W*(j+.5)/k,DECK+.96,z*e),BOARD.but(tint=BOARD.tint*(.74+.30*((j*5+i*3)%7)/6)),0,cell=1.9,faces='yYzZ'+('x' if j==0 else '')+('X' if j==k-1 else ''))
        for y in (.36,1.56): s.box((W,.09,.045),(x,DECK+y,z*(e-.034)),BEAM,.006)
        s.box((W+.10,.05,.16),(x,top-.03,z*e),BEAM,.008); s.solid((x,DECK+.94,z*e),(b,1.96,.12),surf='wood')
        s.box((W,.06,.12),(x,DECK+1.08,-z*e),BEAM,.008); s.solid((x,DECK+1.08,-z*e),(b,.07,.12),layer=PART,surf='wood')
        for y in (.40,.74): s.box((W,.11,.032),(x,DECK+y,-z*e),WOOD_,.004); s.solid((x,DECK+y,-z*e),(b,.11,.04),layer=PART,surf='wood')
        s.solid((x,DECK+.55,-z*e),(b,1.10,.10),layer=CLIP)
    # the roof, over all but the first and the last part
    R=L-2*b+.50; o=w/2+.34; rise=.74; hyp=math.hypot(o,rise); an=math.degrees(math.atan2(rise,o))
    for z in (-1,1):
        for i in range(3): s.box((R/3+.002,.055,hyp+.02),(-R/2+R*(i+.5)/3,eave+rise/2,z*o/2),SHINGLE,.004,pitch=z*an)
        s.box((R,.10,.07),(0,eave+.02,z*(o-.05)),BEAM,.006); s.box((R-.4,.12,.10),(0,eave-.06,z*e),BEAM,.008); s.solid((0,eave+rise/2,z*o/2),(R,.09,hyp+.02),pitch=z*an,surf='wood')
    s.box((R+.04,.07,.16),(0,eave+rise+.02,0),BEAM,.01)
    for i in range(1,bays): s.box((.10,.12,2*e),(-L/2+i*b,eave-.06,0),BEAM,.008)
    for x in (-1,1): m=M('wood','c9b393'); s.poly([(-o+.10,.03),(o-.10,.03),(0,rise-.04)],.04,m,(x*(R/2-.10),eave,0),yaw=90)
    s.solid((0,DECK-.13,0),(L,.26,w),surf='wood')
# ================================================================= in front of the bridges: whoever aims down their length has this in the way
def trail_board(s):
    """a map of the creek on a stone planter"""
    s.box((2.7,.55,.62),(0,.275,0),M('brick_tan','b8a68c'),.02,solid='concrete'); s.box((2.76,.07,.70),(0,.56,0),STONE,.012); s.box((2.5,.03,.44),(0,.585,0),M('dirt'),0)
    for x in (-1,1): s.box((.13,2.15,.13),(x*1.18,1.07,0),BEAM,.012)
    s.box((2.24,1.30,.07),(0,1.33,0),M('wood','a88a63'),.01); s.solid((0,1.30,0),(2.5,1.50,.16),surf='wood')
    for z,y in ((1,0),(-1,180)):
        with s.at(0,0,0,y): s.box((1.96,1.02,.012),(0,1.34,.042),M('plain','e9e2cc'),.002); s.sign('poster_hills',.62,(-.60,1.34,.052)); s.sign('art_leaves',.80,(.42,1.30,.052)); [s.box((.72,.030,.004),(.42,1.70+i*.055,.052),M('plain','4a5a48'),0) for i in range(2)]
    for z in (-1,1): s.box((2.86,.05,.52),(0,2.20,z*.20),SHINGLE,.006,pitch=z*22)
    g=np.random.default_rng(3); [s.card((g.uniform(-1.1,1.1),.70,g.choice([-1,1])*g.uniform(.10,.22)),.40,g.random()*6.3,g.uniform(-.4,.4),M('plain','d2ebb8'),.4,(0,.3,0),g.random()*3) for _ in range(16)]; [s.ball(.034,(g.uniform(-1.1,1.1),g.uniform(.76,.92),g.choice([-1,1])*.20),M('plain',['e8564a','f2c14a','f4f0e6'][i%3]),6,4) for i in range(12)]
def green_wall(s,L=3.0,seed=0):
    """a brick bed with a dense hedge in it"""
    s.box((L,.80,.86),(0,.40,0),M('brick_tan','a8886c'),.02,solid='concrete'); s.box((L+.08,.08,.94),(0,.82,0),STONE,.012); s.box((L-.30,1.10,.42),(0,1.38,0),M('plain','2d4a24'),0,solid='grass'); import fine; fine.leaves(s,L-.14,.98,1.84,.56,seed,size=(.46,.66))
def firewood(s,L=2.9,seed=0):
    """logs under a roof"""
    H=1.70; g=np.random.default_rng(seed); s.box((L-.20,H-.16,.62),(0,.10+(H-.16)/2,0),M('bark','8a7560'),0); s.solid((0,H/2+.06,0),(L,H+.10,.80),surf='wood')
    for x in (-1,1):
        for z in (-1,1): s.box((.10,H+(.42 if z<0 else .28),.10),(x*(L/2-.03),(H+(.42 if z<0 else .28))/2,z*.40),BEAM,.008)
    s.box((L+.40,.05,1.22),(0,H+.36,0),M('corrugated','9a8f82'),.006,pitch=7); s.solid((0,H+.36,0),(L+.40,.07,1.22),pitch=7,surf='metal')
    nx,ny=int((L-.24)/.205),int((H-.20)/.19)
    for j in range(ny):
        for i in range(nx):
            r=g.uniform(.080,.100); x=-(L-.24)/2+(L-.24)*(i+.5+(j%2)*.5-.25)/nx; y=.20+(H-.24)*(j+.5)/ny
            for z in (-1,1):
                k=6; a=np.arange(k)*2*np.pi/k+g.uniform(0,1); c=M('wood',['d9bd92','c9a878','e2cba4'][g.integers(3)]); s.tris([(x+r*math.cos(q),y+r*math.sin(q),z*.335) for q in a]+[(x,y,z*.350)],[(0,0,z)]*(k+1),[(.5+.4*math.cos(q),.5+.4*math.sin(q)) for q in a]+[(.5,.5)],[(q,(q+1)%k,k) if z>0 else ((q+1)%k,q,k) for q in range(k)],c,tint=c.tint*np.r_[np.full(k,.72),1.0][:,None])
def two_boulders(s,seed=0):
    with s.at(-.55,0,.05,20): boulder(s,1.05,1.95,seed)
    with s.at(1.05,0,.25,70): boulder(s,.72,1.25,seed+1)
# ================================================================= in the water. Here z = 0 is where the bank begins to go down, and +z leads over the water
def landing(s,w=2.3,l=3.4,boat=1,seed=0):
    """a small wooden landing, half a meter over the water, and a rowing boat next to it (boat = on which side, 0 = none)"""
    y=-.54; z0=.62; n=int(l/.22)
    for i in range(n): s.box((w,.05,l/n-.016),(0,y-.025,z0+l*(i+.5)/n),WOOD_.but(tint=WOOD_.tint*(.82+.18*((i*5)%4)/3)),.005)
    for x in (-1,1): s.box((.12,.16,l),(x*(w/2-.12),y-.13,z0+l/2),BEAM,.008)
    for x in (-1,1):
        for z,h in ((z0+.9,y+.02),(z0+l-.12,y+.62)): s.cyl(.10,h+3.0,(x*(w/2+.02),-3.0,z),BEAM,8); s.solid((x*(w/2+.02),(h-3.0)/2,z),(.18,h+3.0,.18),surf='wood')
    s.solid((0,y-.10,z0+l/2),(w,.20,l),surf='wood')
    with s.at(-boat*(w/2-.42),y,z0+l-.62,8), s.thing('crate'): crate(s,.46)     # something to crouch behind
    if boat:
        with s.at(boat*(w/2+.98),0,z0+l*.52,boat*4): rowboat(s,['8a4b3a','4d6f86','d9d2bf'][seed%3])
def rowboat(s,c='8a4b3a'):
    """afloat, pointing along z"""
    L=3.1; m=M('paint',c); y0=WATER-.16; k=9; P=[];
    for i in range(k):
        t=i/(k-1)*2-1; z=t*L/2; b=.62*(1-max(t,0)**2.6*.96)*(1-max(-t,0)**6*.22); up=.08*max(t,0)**2+.03*max(-t,0)**2; P.append([(-b,y0+.50+up,z),(-b*.82,y0+.16+up*.6,z),(-b*.45,y0+up*.4,z),(b*.45,y0+up*.4,z),(b*.82,y0+.16+up*.6,z),(b,y0+.50+up,z)])
    P=np.array(P); q=P.reshape(-1,3); T=[(i*6+j,i*6+j+1,(i+1)*6+j+1) for i in range(k-1) for j in range(5)]+[(i*6+j,(i+1)*6+j+1,(i+1)*6+j) for i in range(k-1) for j in range(5)]
    N=np.zeros_like(q); N[:,0]=np.tile([-1,-.8,-.3,.3,.8,1],k); N[:,1]=np.tile([-.1,-.6,-1,-1,-.6,-.1],k); N[:,2]=np.repeat([max(0,(i/(k-1)*2-1))*.8 for i in range(k)],6); N/=np.linalg.norm(N,axis=1,keepdims=True); uv=np.stack([q[:,2],q[:,1]],1)/m.m; out=np.array(T); s.tris(q,N,uv,out,m); inn=M('wood','c9ae86'); s.tris(q*np.array([.95,1,.985])+np.array([0,.012,0]),-N,uv,out[:,::-1],inn,tint=inn.tint*.8)
    a=P[0]; s.tris(list(a),[(0,0,-1)]*6,[(p[0]/m.m,p[1]/m.m) for p in a],[(0,2,1),(0,3,2),(0,4,3),(0,5,4)],m); s.tris([p*np.array([.95,1,.97]) for p in a],[(0,0,1)]*6,[(p[0]/m.m,p[1]/m.m) for p in a],[(0,1,2),(0,2,3),(0,3,4),(0,4,5)],inn,tint=inn.tint*.8)
    for z,b in ((-.95,.53),(-.05,.56),(.80,.46)): s.box((b*2,.035,.24),(0,y0+.34,z),inn,.005)
    for x in (-1,1): s.box((.05,.05,2.0),(x*.60,y0+.51,-.45),M('wood','8a6a48'),.008); s.tube([(x*.30,y0+.40,-1.1),(x*.36,y0+.42,.9)],.022,inn,6); s.box((.12,.012,.42),(x*.37,y0+.42,1.05),inn,.003)
    s.solid((0,y0+.24,-.15),(1.16,.50,2.6),surf='wood')
def fallen_tree(s,L=9.0,seed=0,far=-1.02):
    """its roots are still up on the bank, the top lies in the water"""
    g=np.random.default_rng(seed); b=M('bark'); y0=.50; an=math.atan2(y0-far,L); p=lambda t:np.array([math.sin(t*5+seed)*.10*t,y0+(far-y0)*t,L*t]); s.tube([p(t) for t in np.linspace(0,1,9)],np.linspace(.37,.17,9),b,9)
    s.solid((0,(y0+far)/2-.04,L/2),(.56,.56,L/math.cos(an)-.1),pitch=math.degrees(an),surf='wood')
    root_plate(s,g,b)
    for i in range(7):
        t=g.uniform(.45,.97); e=p(t); u=g.uniform(-1.2,1.2)+(0 if i%2 else math.pi); r=g.uniform(1.0,2.1)*(1.25-.5*t); d=np.array([math.cos(u)*r,g.uniform(.25,1.0)*r,g.uniform(.1,.6)*r]); s.tube([e,e+d*.55+np.array([0,.08,0]),e+d],[.07,.045,.018],b,5)
        for j in range(4): c=e+d*g.uniform(.55,1.05)+g.uniform(-.25,.25,3); s.card(c,g.uniform(.6,.95),g.random()*6.3,g.uniform(-.9,.9),M('plain','c9cf9a').but(tint=lin(hexc('c9cf9a'))*g.uniform(.65,1.0)),.6,e,g.random()*3)
def root_plate(s,g,b,big=1.0,flip=False):
    """the roots of a tree that fell over, with the ground that came up with them"""
    k=11; a=np.arange(k)*2*np.pi/k; q=g.uniform(.86,1.18,k); m=M('dirt','8f7a62'); P=[(q[i]*math.cos(a[i])*1.02,.62+q[i]*math.sin(a[i])*1.06,-.10) for i in range(k)]+[(q[i]*.55*math.cos(a[i]),.60+q[i]*.55*math.sin(a[i]),-.44) for i in range(k)]+[(q[i]*.60*math.cos(a[i]),.60+q[i]*.60*math.sin(a[i]),.20) for i in range(k)]+[(0,.6,-.52),(0,.6,.32)]; T=[]
    for i in range(k): j=(i+1)%k; T+=[(i,k+j,k+i),(i,j,k+j),(k+i,k+j,3*k),(i,2*k+i,2*k+j),(i,2*k+j,j),(2*k+i,3*k+1,2*k+j)]
    P=np.array(P); N=P-np.array([0,.6,-.1]); N[:,2]*=2.5; N/=np.linalg.norm(N,axis=1,keepdims=True); s.tris(P,N,P[:,:2]/m.m,T,m,tint=m.tint*np.r_[np.full(k,.8),np.full(k,1.0),np.full(k,.9),1.0,.9][:,None]); s.solid((0,.58,-.10),(1.80,1.95,.50),surf='dirt')
    for i in range(9): u=g.uniform(0,6.283); r0,r1=g.uniform(.3,.6),g.uniform(1.0,1.55); s.tube([(r0*math.cos(u),.6+r0*math.sin(u),-.35),(r1*.8*math.cos(u+.15),.6+r1*.8*math.sin(u+.15),-.52),(r1*math.cos(u+.4),max(.05,.6+r1*math.sin(u+.4)),-.40-g.uniform(0,.3))],[.055,.035,.014],b,5)
def storm_tree(s,L=9.4,at=6.1,y=3.14,seed=3):
    """a storm has thrown it against a house: the roots are at z = 0, it lies on the edge of the roof ("at" away and "y" high), and the
    top is up on the roof. Wide enough to walk up"""
    g=np.random.default_rng(seed); b=M('bark'); y0=.30; k_=(y-y0)/at; an=math.atan(k_); p=lambda t:np.array([math.sin(t*4+seed)*.05*t,y0+k_*L*t,L*t]); R=lambda t: .43-.20*t; T=np.linspace(0,1,12); s.tube([p(t) for t in T],[R(t) for t in T],b,11)
    for i in range(9):      # what people walk on: as wide as the trunk looks, and a bit
        a,c=p(i/9),p((i+1)/9); m=(a+c)/2; r=R((i+.5)/9); s.solid((m[0],m[1]-.03,m[2]),(max(2*r,.62),2*r+.06,L/9/math.cos(an)+.06),pitch=-math.degrees(an),surf='wood')
    with s.at(0,-.10,0): root_plate(s,g,b)
    for sg,r,h,z in ((-1,1.15,.42,.95),(1,.80,.24,.70)):      # the ground that was thrown up beside it, a step up to the trunk
        d=M('dirt','8f7a62'); k=12; q=np.arange(k)*2*np.pi/k; w=g.uniform(.86,1.10,k)*r; P=[(sg*1.0+w[i]*math.cos(q[i]),-.05,z+w[i]*math.sin(q[i])) for i in range(k)]+[(sg*1.0+w[i]*.66*math.cos(q[i]),h*.80,z+w[i]*.66*math.sin(q[i])) for i in range(k)]+[(sg*1.0,h,z)]; P=np.array(P)
        N=np.array([(math.cos(q[i])*.6,.8,math.sin(q[i])*.6) for i in range(k)]+[(math.cos(q[i])*.3,.95,math.sin(q[i])*.3) for i in range(k)]+[(0,1,0)]); N/=np.linalg.norm(N,axis=1,keepdims=True); s.tris(P,N,P[:,[0,2]]/d.m,[t for i in range(k) for t in ((i,k+i,(i+1)%k),((i+1)%k,k+i,k+(i+1)%k),(k+i,2*k,k+(i+1)%k))],d,tint=d.tint*np.r_[np.full(k,.75),np.full(k,.95),1.0][:,None]); s.hull(P,surf='dirt')
    for i in range(18):      # branches, only where they aren't in the way of somebody walking up
        far=i<13; t=g.uniform(.70,1.0) if far else g.uniform(.14,.52); e=p(t); u=(g.uniform(-.5,.7) if i%2 else math.pi-g.uniform(-.5,.7)); r=g.uniform(1.0,2.1) if far else g.uniform(.5,1.0); d=np.array([math.cos(u)*r,g.uniform(.05,.75)*r*(1 if far else -.3),g.uniform(.2,.9)*r]); s.tube([e,e+d*.55+np.array([0,.10,0]),e+d],[.075,.05,.018],b,6)
        for j in range(7 if far else 2): c=e+d*g.uniform(.45,1.1)+g.uniform(-.35,.35,3); s.card(c,g.uniform(.65,1.05),g.random()*6.3,g.uniform(-.9,.9),M('plain','b9cf8a').but(tint=lin(hexc('b9cf8a'))*g.uniform(.55,.95)),.6,e,g.random()*3)
def slope(s,x0,x1,z0,z1,at,m,o,tint=1.0,cell=1.1):
    """something flat on a roof that rises towards +z: at(z) = how high the roof is there, o = how far above it"""
    nx,nz=max(1,round((x1-x0)/cell)),max(1,round((z1-z0)/cell)); X,Z=np.linspace(x0,x1,nx+1),np.linspace(z0,z1,nz+1); P=np.array([(x,at(z)+o,z) for z in Z for x in X]); d=(at(z1)-at(z0))/(z1-z0); n=np.array([0,1,-d]); n/=np.linalg.norm(n); k=nx+1; l=math.hypot(1,d)
    s.tris(P,np.tile(n,(len(P),1)),np.stack([P[:,0],-P[:,2]*l],1)/m.m,[t for j in range(nz) for i in range(nx) for a in (j*k+i,) for t in ((a,a+k,a+1),(a+1,a+k,a+k+1))],m,tint=m.tint*tint)
def bundles(s,n=3,wide=2,c='3f6a8a',yaw=0,solid=True):
    """shingles as they come from the shop, "wide" beside each other and n high"""
    for i in range(n):
        for j in range(wide): x=(j-(wide-1)/2)*.36; q=(i*7+j*3)%5*.004; s.box((.335,.10,.96),(x+q,.05+i*.102,q),M('plain',c).but(tint=lin(hexc(c))*(.9+.06*((i+j)%3))),.012); s.box((.337,.102,.30),(x+q,.05+i*.102,q),M('plain','e4ddcf'),0,faces='xXyYzZ')
    if solid: s.solid((0,n*.051,0),(.36*wide,n*.102,.97),surf='wood')
def scaffold(s,y=2.72,d=1.42):
    """for the people who put a new roof on: stairs up to planks beside the edge of the roof. The house is at z < 0"""
    T=M('metal','a9afb2',gloss=.5); P=M('wood','c3a069'); D=M('wood','a5844f'); t=lambda *p: s.tube(list(p),.024,T,7); X=(-2.55,-.45); O=d-.05
    for x in X:
        t((x,.04,.06),(x,y-.06,.06)); t((x,.04,O),(x,y+1.0,O)); [t((x,h,.02),(x,h,O+.04)) for h in (.32,y-.09)]; s.box((.26,.04,d+.3),(x,.02,d/2),D,0); [s.box((.14,.012,.14),(x,.046,z),T,0) for z in (.06,O)]
    for z in (.06,O): [t((X[0]-.05,h,z),(X[1]+.05,h,z)) for h in (.30,y-.12)]
    t((X[0],.36,O+.02),(X[1],y-.16,O+.02)); t((X[1],.36,.04),(X[0],y-.16,.04)); [t((X[0]-.03,h,O),(X[1]+.03,h,O)) for h in (y+.50,y+1.0)]; [t((X[0],h,.10),(X[0],h,O+.03)) for h in (y+.50,y+1.0)]; t((X[0],y-.06,.06),(X[0],y+1.0,.06))
    n=5; q=(d-.02)/n; [s.box((2.32,.045,q-.012),(-1.50+(i%2)*.03,y-.0225,.01+q*(i+.5)),P.but(tint=P.tint*(.86+.07*((i*3)%4))),0) for i in range(n)]
    s.box((2.14,.15,.03),(-1.5,y+.075,O-.04),D,0); s.box((.03,.15,d-.2),(-2.51,y+.075,d/2),D,0); s.solid((-1.50,y-.06,d/2),(2.34,.12,d),surf='wood')
    for (ax,az),(bx,bz) in (((-.40,O+.02),(-2.58,O+.02)),((-2.58,O+.02),(-2.58,.0))): L=math.hypot(bx-ax,bz-az); s.solid(((ax+bx)/2,y+.5,(az+bz)/2),(L,1.0,.06),math.degrees(math.atan2(-(bz-az),bx-ax)),layer=4); s.rails.append(['rail',*map(float,s.tp((ax,y,az))),*map(float,s.tp((bx,y,bz))),1.0,0.0])
    stairs(s,2.55,0,d/2,1.26,y,3.0,90,P,D,rail=(T,(-1,1)))
def new_roof(s,y,rise,D,x0,x1,c='6f5a50'):
    """half done, on the back of a roof with its ridge along x: the old shingles are off, the new ones go on from the bottom up"""
    an=math.atan2(rise,D/2); up=lambda z: y+.07+rise*(1+z/(D/2)); e=-D/2-.49; O=M('wood','d2b483'); F=M('plain','2c2d2f',gloss=.12); k=0
    for j in range(4):      # sheets of wood below everything
        z1=-j*1.11; z0=max(z1-1.10,-3.95); xs=[x0]+[x for x in np.arange(x0-(j%2)*1.22,x1+3,2.44) if x0+.3<x<x1-.3]+[x1]
        for a,b in zip(xs[:-1],xs[1:]): k+=1; slope(s,a+.006,b-.006,z0,z1-.01,up,O,.012,.80+.07*((k*5)%4))
    for j,(z0,z1) in enumerate(((-2.95,-2.02),(-2.10,-1.20))): slope(s,x0+.25*j,x1,z0,z1,up,F,.016+.004*j,1.0+.3*j); [slope(s,x0+.25*j,x1,z0+q,z0+q+.02,up,M('plain','b9b4a6'),.022+.004*j) for q in (.28,.58)]
    slope(s,x0,x1,e,-2.90,up,M('shingles',c),.028); slope(s,x0,x1-1.1,-2.90,-2.74,up,M('shingles',c),.028)
    P=math.degrees(-an)
    for x,z,n,w,yaw in ((x0+.85,-.62,3,2,6),(x1-2.72,-.49,4,2,88),(x1-3.3,-2.55,2,1,82)):      # the second lot lies behind the chimney
        with s.at(x,up(z)+.012,z,0,P), s.at(0,0,0,yaw): bundles(s,n,w)
    with s.at((x0+x1)/2-.75,up(-1.78)+.02,-1.78,0,P): s.box((2.7,.045,.24),(0,.12,0),M('wood','b5935c'),0); [s.box((.05,.10,.26),(q,.05,0),IRON,0) for q in (-1.1,0,1.1)]
    with s.at(x0+2.3,up(-3.5)+.028,-3.5,0,P), s.at(0,0,0,20): s.cyl(.10,.92,(0,.10,-.46),F,12,pitch=90)
def old_shingles(s,seed=5):
    """what came off a roof, on a sheet on the ground"""
    b=M('fabric','4d78a8'); g=np.random.default_rng(seed); s.quad([(-1.0,.022,1.0),(1.1,.022,.9),(1.0,.022,-.90),(-.95,.022,-1.0)],b); m=M('shingles','6b6058')
    for i in range(34): r=abs(g.normal(0,.40)); a=g.uniform(0,6.283); s.box((g.uniform(.22,.42),.010,g.uniform(.16,.30)),(r*math.cos(a)*1.25,.03+.16*max(0,1-r/.75)*g.uniform(.4,1.0),r*math.sin(a)),m.but(tint=m.tint*g.uniform(.7,1.15)),0,g.uniform(0,180),g.uniform(-14,14),g.uniform(-10,10))
def reeds(s,seed=0,n=16,r=.75):
    """standing in shallow water; y = 0 is the ground there"""
    g=np.random.default_rng(seed)
    for i in range(n):
        a,q=g.uniform(0,6.283),r*math.sqrt(g.random()); x,z=q*math.cos(a),q*math.sin(a); h=g.uniform(.9,1.75); w=g.uniform(.022,.036); u=g.uniform(0,3.14); b=np.array([math.cos(g.uniform(0,6.28)),0,math.sin(g.uniform(0,6.28))])*g.uniform(.05,.32); d=np.array([math.cos(u),0,math.sin(u)])*w; o=np.array([x,0,z]); m=M('plain',['7f9a58','93a864','6f8a50'][g.integers(3)]); f=np.array([-math.sin(u),.35,math.cos(u)])
        P=[o-d,o+d,o+d*.8+b*.35+np.array([0,h*.6,0]),o-d*.8+b*.35+np.array([0,h*.6,0]),o+b+np.array([0,h,0])]; t=m.tint*np.array([.45,.45,.85,.85,1.1])[:,None]
        for sg in (1,-1): s.tris(P,[f*np.array([sg,1,sg])]*5,[(0,0),(.1,0),(.1,1),(0,1),(.05,2)],[(0,1,2),(0,2,3),(3,2,4)] if sg>0 else [(0,2,1),(0,3,2),(3,4,2)],m,tint=t)
        if i%5==0: c=o+b*.8+np.array([0,h*.98,0]); s.tube([o+np.array([0,.2,0]),c],.007,m,4,False); s.lathe([(0,0),(.026,.015),(.028,.17),(.012,.20),(0,.27)],tuple(c),M('plain','6a4a30'),6)
