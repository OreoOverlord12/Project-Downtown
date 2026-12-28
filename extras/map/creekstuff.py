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
    # the plate of roots with the ground that came up with it
    k=11; a=np.arange(k)*2*np.pi/k; q=g.uniform(.86,1.18,k); m=M('dirt','8f7a62'); P=[(q[i]*math.cos(a[i])*1.02,.62+q[i]*math.sin(a[i])*1.06,-.10) for i in range(k)]+[(q[i]*.55*math.cos(a[i]),.60+q[i]*.55*math.sin(a[i]),-.44) for i in range(k)]+[(q[i]*.60*math.cos(a[i]),.60+q[i]*.60*math.sin(a[i]),.20) for i in range(k)]+[(0,.6,-.52),(0,.6,.32)]; T=[]
    for i in range(k): j=(i+1)%k; T+=[(i,k+j,k+i),(i,j,k+j),(k+i,k+j,3*k),(i,2*k+i,2*k+j),(i,2*k+j,j),(2*k+i,3*k+1,2*k+j)]
    P=np.array(P); N=P-np.array([0,.6,-.1]); N[:,2]*=2.5; N/=np.linalg.norm(N,axis=1,keepdims=True); s.tris(P,N,P[:,:2]/m.m,T,m,tint=m.tint*np.r_[np.full(k,.8),np.full(k,1.0),np.full(k,.9),1.0,.9][:,None]); s.solid((0,.58,-.10),(1.80,1.95,.50),surf='dirt')
    for i in range(9): u=g.uniform(0,6.283); r0,r1=g.uniform(.3,.6),g.uniform(1.0,1.55); s.tube([(r0*math.cos(u),.6+r0*math.sin(u),-.35),(r1*.8*math.cos(u+.15),.6+r1*.8*math.sin(u+.15),-.52),(r1*math.cos(u+.4),max(.05,.6+r1*math.sin(u+.4)),-.40-g.uniform(0,.3))],[.055,.035,.014],b,5)
    for i in range(7):
        t=g.uniform(.45,.97); e=p(t); u=g.uniform(-1.2,1.2)+(0 if i%2 else math.pi); r=g.uniform(1.0,2.1)*(1.25-.5*t); d=np.array([math.cos(u)*r,g.uniform(.25,1.0)*r,g.uniform(.1,.6)*r]); s.tube([e,e+d*.55+np.array([0,.08,0]),e+d],[.07,.045,.018],b,5)
        for j in range(4): c=e+d*g.uniform(.55,1.05)+g.uniform(-.25,.25,3); s.card(c,g.uniform(.6,.95),g.random()*6.3,g.uniform(-.9,.9),M('plain','c9cf9a').but(tint=lin(hexc('c9cf9a'))*g.uniform(.65,1.0)),.6,e,g.random()*3)
def reeds(s,seed=0,n=16,r=.75):
    """standing in shallow water; y = 0 is the ground there"""
    g=np.random.default_rng(seed)
    for i in range(n):
        a,q=g.uniform(0,6.283),r*math.sqrt(g.random()); x,z=q*math.cos(a),q*math.sin(a); h=g.uniform(.9,1.75); w=g.uniform(.022,.036); u=g.uniform(0,3.14); b=np.array([math.cos(g.uniform(0,6.28)),0,math.sin(g.uniform(0,6.28))])*g.uniform(.05,.32); d=np.array([math.cos(u),0,math.sin(u)])*w; o=np.array([x,0,z]); m=M('plain',['7f9a58','93a864','6f8a50'][g.integers(3)]); f=np.array([-math.sin(u),.35,math.cos(u)])
        P=[o-d,o+d,o+d*.8+b*.35+np.array([0,h*.6,0]),o-d*.8+b*.35+np.array([0,h*.6,0]),o+b+np.array([0,h,0])]; t=m.tint*np.array([.45,.45,.85,.85,1.1])[:,None]
        for sg in (1,-1): s.tris(P,[f*np.array([sg,1,sg])]*5,[(0,0),(.1,0),(.1,1),(0,1),(.05,2)],[(0,1,2),(0,2,3),(3,2,4)] if sg>0 else [(0,2,1),(0,3,2),(3,4,2)],m,tint=t)
        if i%5==0: c=o+b*.8+np.array([0,h*.98,0]); s.tube([o+np.array([0,.2,0]),c],.007,m,4,False); s.lathe([(0,0),(.026,.015),(.028,.17),(.012,.20),(0,.27)],tuple(c),M('plain','6a4a30'),6)
