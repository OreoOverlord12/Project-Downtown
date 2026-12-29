"""What a battle leaves behind. A nice suburb, and then people fought over it: planks up to the balconies, shell craters, holes in houses,
burned walls, sandbags. Everything here stands on y = 0 unless it says something else."""
import contextlib
from props import *
from parts import *
OLD=['96a6c3','8695b1','a3b7da','7b89a4','b0aa9c','9a9a98']      # boards from somewhere else, none like the next
def old(g,k=.0): m=M('wood',OLD[int(g.integers(len(OLD)))]); return m.but(tint=m.tint*g.uniform(.72+k,1.05+k))
def planks_up(s,w,rise,run,seed=0,over=.42,hold=True,lift=.0):
    """rough boards that lean on the edge of a balcony or a roof. They go up along local -z from (0, 0, 0) and end run away and rise high"""
    g=np.random.default_rng(900+seed); an=math.atan2(rise,run); d=math.degrees(an); L=math.hypot(rise,run); n=max(3,round(w/.29)); b=w/n; at=lambda t,o=0: (t*math.sin(an)+o*math.cos(an),-t*math.cos(an)+o*math.sin(an))
    for i in range(n):
        t0,t1=-g.uniform(.0,.22),L+over*g.uniform(.45,1.15); y,z=at((t0+t1)/2,.030+.006*(i%2)); s.box((b-.014,.045,t1-t0),(-w/2+b*(i+.5)+g.uniform(-.006,.006),y,z),old(g),.0,yaw=g.uniform(-.7,.7),pitch=d,cell=1.4)
    k=int(L/.50)
    for i in range(k): t=.34+(L-.5)*i/(k-1); y,z=at(t,.072); s.box((w*g.uniform(.86,1.0),.032,.062),(g.uniform(-.04,.04),y,z),old(g,-.08),0,yaw=g.uniform(-2.2,2.2),pitch=d,faces='xXYzZ')
    y,z=at(L/2+.03,.012); s.solid((0,y,z),(w,.075,L+.10),pitch=d,surf='wood')
    if hold:      # what holds them up: crates with a board on top, and two posts further up
        y0=.93+lift; t=(y0-.02)/math.sin(an); zz=at(t)[1]; q=y0/1.5
        for y_,x_,a in ((0,-.16,g.uniform(-9,9)),(0,.42,g.uniform(-14,14)),(q,.04,g.uniform(-12,12))):
            with s.at(x_,y_,zz-.05-(.10 if y_ else 0),a): crate(s,q*.985 if y_==0 else y0-q-.02)
        t=L*.70; y,z=at(t,-.03)
        for x_ in (-1,1): s.box((.09,y-lift*0,.09),(x_*(w/2-.09),y/2,z),old(g),0,pitch=g.uniform(-3,3)); s.solid((x_*(w/2-.09),y/2,z),(.10,y,.10),surf='wood')
        s.box((w+.12,.12,.05),(0,y-.10,z+.07),old(g),0,roll=g.uniform(-2,2)); s.box((math.hypot(w-.2,y*.55),.09,.035),(0,y*.42,z+.065),old(g),0,roll=math.degrees(math.atan2(y*.55,w-.2)))
def torn_rail(s,x,y,z,yaw,side,mat,h=.95,seed=0):
    """where a railing has been broken out: the last bit of it hangs down. side: which way it points from here"""
    g=np.random.default_rng(seed)
    with s.at(x,y,z,yaw): s.box((.62,.05,.05),(side*.26,h-.20,.02),mat,0,roll=-side*g.uniform(28,44)); s.box((.44,.035,.035),(side*.18,.07,.05),mat,0,roll=-side*g.uniform(5,16),yaw=side*20); [s.box((.016,g.uniform(.25,.62),.016),(side*q,.24,.0),mat,0,faces='xXzZ',roll=side*g.uniform(-9,18)) for q in (.05,.24)]
def spiral(s,rise,r=1.32,n=16,sweep=400,top=0.0,sg=1,landing=None):
    """an iron spiral staircase. It gets to the top at the angle "top" (0 = towards +x, turning towards -z), sg = which way around.
    landing = (how far to the balcony, how wide): a platform next to the last step, level with the balcony. People step onto it and turn towards the balcony"""
    I=M('metal','34383c',gloss=.35); T_=M('metal','474c51',gloss=.3); h=rise/n; da=math.radians(sweep/n)*sg; a0=math.radians(top)-da*n; P=lambda a,q,y: (q*math.cos(a),y,-q*math.sin(a)); r0=.10
    s.cyl(.065,rise+1.02,(0,0,0),I,10); s.ball(.095,(0,rise+1.06,0),I,10,6); s.lathe([(.26,0),(.26,.02),(.09,.05)],(0,0,0),I,12); s.solid((0,rise/2+.5,0),(.15,rise+1.0,.15),surf='metal')
    rim=[]
    for i in range(n):
        a,b=a0+da*i,a0+da*(i+1); y=h*(i+1); m=(a+b)/2
        # the tread: flat, with a lip in front, and holes that are only painted on
        lip=0 if landing and i==n-1 else .10; q=[P(a-.03*sg,r0,y),P(a-.03*sg,r,y),P(m,r*1.005,y),P(b+lip*sg,r,y),P(b+lip*sg,r0,y)]; q=q if sg>0 else q[::-1]; k=len(q)
        for up in (1,-1):
            v=[(p[0],p[1]-(0 if up>0 else .035),p[2]) for p in q]; s.tris(v,[(0,up,0)]*k,[(p[0]/T_.m,p[2]/T_.m) for p in v],[(0,j,j+1) if up>0 else (0,j+1,j) for j in range(1,k-1)],T_ if up>0 else I)
        for j in range(k): c,d=q[j],q[(j+1)%k]; s.quad([(c[0],c[1]-.035,c[2]),(d[0],d[1]-.035,d[2]),d,c],I)
        for f in (.45,.78): c=P(m,r*f,y+.002); s.box((.03,.004,r*.10*f+.10),c,I,0,yaw=math.degrees(m)+90,faces='Y')
        # people walk up a smooth way, not over the steps
        s.hull([P(u,q_,v-o) for u,v in ((a,h*i),(b,h*(i+1))) for q_ in (r0,r+.02) for o in (-.004,.11)],surf='metal')
        c=P(m,r-.03,0); s.box((.018,.93,.018),(c[0],y+.465,c[2]),I,0,faces='xXzZ',yaw=math.degrees(m)); rim.append(P(m,r-.03,y+.94))
        # nobody falls off the side
        if i<n-1 or landing: c=P(m,r+.04,0); s.solid((c[0],y+.40,c[2]),(.06,1.25,2*r*math.sin(abs(da)/2)+.06),math.degrees(m),layer=CLIP)
    if landing:
        # its edge towards the stairs is slanted: whoever walks up below it needs the room for their head
        D,W=landing; m=-sg; up=rise+.94; c0,c1=.10,.55; q=[(m*c0,0),(m*D,0),(m*D,W),(m*c1,W)]; q=q if sg>0 else q[::-1]; e=(m*(c1-c0),W); E_=math.hypot(*e); yw=math.degrees(math.atan2(-e[1],e[0])); at=lambda t,o=0.: (m*c0+e[0]*t-m*o*W/E_,e[1]*t+o*abs(e[0])/E_)
        for t in (1,-1):
            v=[(x,rise-(0 if t>0 else .05),z) for x,z in q]; f=[(0,1,2),(0,2,3)]; n=np.cross(np.subtract(v[1],v[0]),np.subtract(v[2],v[0]))[1]; s.tris(v,[(0,t,0)]*4,[(x/T_.m,z/T_.m) for x,z in q],[a if n*t>0 else a[::-1] for a in f],T_ if t>0 else I)
        s.hull([(x,rise-y,z) for x,z in q for y in (0,.11)],surf='metal')
        for (ax,az),(bx,bz) in ((q[k],q[(k+1)%4]) for k in range(4)):      # the frame it lies on
            L=math.hypot(bx-ax,bz-az); s.box((L,.09,.05),((ax+bx)/2,rise-.053,(az+bz)/2),I,0,yaw=math.degrees(math.atan2(-(bz-az),bx-ax)))
        for i in range(5): z=W*(.16+.17*i); a=c0+(c1-c0)*z/W+.10; s.box((D-a-.12,.004,.03),(m*(a+D-.12)/2,rise+.002,z),I,0,faces='Y')
        x1=m*(D-.05); rim+=[P(math.radians(top),r-.03,up),(x1,up,0)]; k_=6; bars=[(m*(r-.03+(D-.05-r+.03)*k/2),.0) for k in range(3)]+[at(k/k_) for k in range(1,k_)]+[(at(1)[0],W-.03)]
        for x_,z_ in bars: b=.018 if (x_,z_)!=bars[2] and (x_,z_)!=bars[-1] else .04; s.box((b,.94,b),(x_,rise+.47,z_),I,0,faces='xXzZ')
        for y_,b in ((up,.024),(rise+.48,.010)): s.tube([(0,y_,0),(m*c0,y_,0),(at(1)[0],y_,W-.03)],b,I,6 if b>.02 else 4)
        c=at(.5,.02); s.solid((c[0],rise+.60,c[1]),(E_,1.25,.06),yw,layer=CLIP); s.solid((m*(r+D)/2,rise+.60,-.03),(D-r,1.25,.06),layer=CLIP)
    s.tube(rim,.024,I,6); s.tube([(p[0],p[1]-.46,p[2]) for p in rim],.010,I,4,False)
# ================================================================= the ground
def crater_ring(x,z,r,seed,k=11):
    """the edge of a hole that a shell has made: [(x, z)] all around. The ground is cut out along it"""
    g=np.random.default_rng(300+seed); a=np.arange(k)*2*np.pi/k+g.uniform(0,.5); q=r*g.uniform(.87,1.12,k); return [(x+q[i]*math.cos(a[i]),z+q[i]*math.sin(a[i])) for i in range(k)]
def crater(s,x,z,r,seed,street=False,d=None):
    """the hole itself, with the earth that was thrown out around it. y = 0 is the ground there"""
    g=np.random.default_rng(300+seed); C=np.array([x,z]); E=np.array(crater_ring(x,z,r,seed))-C; k=len(E); d=d or .40*r; m=M('dirt','7d6a55' if not street else '6e665c')
    lift=np.array([g.uniform(.09,.21) for _ in range(k)]); R=[(1.42,np.full(k,-.02),.62),(1.18,lift*.72,.90),(1.0,lift,1.0),(.80,np.full(k,-.34*d),.70),(.55,np.full(k,-.80*d),.52),(.28,np.full(k,-.93*d),.40)]
    P=[(e[0]*f,y[i],e[1]*f) for f,y,_ in R for i,e in enumerate(E)]+[(0,-d,0)]; P=np.array(P); n=len(R); T=[]
    for j in range(n-1):
        for i in range(k): a,b=j*k+i,j*k+(i+1)%k; T+=[(a,a+k,b+k),(a,b+k,b)]
    T+=[((n-1)*k+i,n*k,(n-1)*k+(i+1)%k) for i in range(k)]; T=np.array(T)
    f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); T[f[:,1]<0]=T[f[:,1]<0][:,::-1]; f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); N=np.zeros_like(P); [np.add.at(N,T[:,c],f) for c in range(3)]; N/=np.linalg.norm(N,axis=1,keepdims=True)
    t=np.concatenate([np.full(k,q)*g.uniform(.86,1.1,k) for _,_,q in R]+[[.36]])
    with s.at(x,0,z):
        s.tris(P,N,P[:,[0,2]]/m.m,T,m,tint=m.tint*t[:,None])
        low=lambda q,o: [tuple(v) for v in q]+[(v[0],v[1]-o,v[2]) for v in q]
        for i in range(k):
            j=(i+1)%k; s.hull(low([P[i],P[j],P[2*k+i],P[2*k+j]],.25),surf='dirt'); s.hull(low([P[2*k+i],P[2*k+j],P[4*k+i],P[4*k+j]],.35),surf='dirt')
        s.hull(low([P[4*k+i] for i in range(k)],.35),surf='dirt')
        for i in range(int(16*r)):      # clods, and pieces of the road
            a=g.uniform(0,6.283); q=r*(1.05+abs(g.normal(0,.55))); h=g.uniform(.05,.16); mm=(M('asphalt','b9b5ae') if g.random()<.6 else m) if street else m
            s.box((h*g.uniform(1.0,2.0),h*(.5 if mm is not m else .75),h*g.uniform(1.0,1.7)),(q*math.cos(a),(.02 if q>r*1.42 else .10*(1.42-q/r)/.42)+h*.2,q*math.sin(a)),mm.but(tint=mm.tint*g.uniform(.55,.95)),0,g.uniform(0,180),g.uniform(-16,16))
        if street:      # slabs of asphalt that have been lifted at the edge
            for i in range(k):
                if g.random()<.72: j=(i+1)%k; e=(E[i]+E[j])/2*1.06; w=np.linalg.norm(E[j]-E[i])*g.uniform(.75,.98); s.box((w,.09,g.uniform(.34,.60)),(e[0],lift[i]*.75+.02,e[1]),M('asphalt'),0,yaw=math.degrees(math.atan2(e[0],e[1])),pitch=g.uniform(-22,-9))
    s.soot.append(dict(p=tuple(s.tp((x,.25,z))),r=r*3.3,a=.76)); seed%4==1 and smolder(s,x,-.3*d,z,r*1.2,4.2)
def rubble(s,r=1.3,h=.55,seed=0,c='brick_red',solid=True):
    """what has come down from a wall"""
    g=np.random.default_rng(500+seed); k=9; a=np.arange(k)*2*np.pi/k; q=r*g.uniform(.80,1.12,k); m=M('concrete','a89a86'); P=[(q[i]*math.cos(a[i]),-.02,q[i]*math.sin(a[i])) for i in range(k)]+[(q[i]*.52*math.cos(a[i]),h*g.uniform(.62,.9),q[i]*.52*math.sin(a[i])) for i in range(k)]+[(g.uniform(-.1,.1)*r,h,g.uniform(-.1,.1)*r)]; P=np.array(P)
    N=np.array([(math.cos(b)*.6,.8,math.sin(b)*.6) for b in a]+[(math.cos(b)*.35,.93,math.sin(b)*.35) for b in a]+[(0,1,0)]); s.tris(P,N,P[:,[0,2]]/m.m,[t for i in range(k) for t in ((i,k+i,(i+1)%k),((i+1)%k,k+i,k+(i+1)%k),(k+i,2*k,k+(i+1)%k))],m,tint=m.tint*np.r_[np.full(k,.55),np.full(k,.8),.95][:,None])
    if solid: s.hull(P,surf='concrete')
    B=[M(c,'d8c8bc'),M('concrete','bdb3a4'),M('plain','d9d2c4')]
    for i in range(int(30*r)):
        b=g.uniform(0,6.283); f=abs(g.normal(0,.62)); y=h*max(0,1-f/1.05); e=g.uniform(.10,.30); s.box((e,e*g.uniform(.3,.6),e*g.uniform(.4,.8)),(f*r*math.cos(b),y+e*.12,f*r*math.sin(b)),B[int(g.integers(3))],0,g.uniform(0,180),g.uniform(-28,28),g.uniform(-22,22))
    for i in range(4): b=g.uniform(0,6.283); L=g.uniform(.7,1.7); s.box((L,.045,g.uniform(.08,.15)),(r*.35*math.cos(b),h*.72+.08,r*.35*math.sin(b)),old(g),0,g.uniform(0,180),0,g.uniform(-24,24))
# ================================================================= what people brought along
def sandbags(s,L=2.4,rows=4,seed=0,deep=2):
    """a low wall to lie behind, along x. "deep": so many rows are two bags deep"""
    g=np.random.default_rng(600+seed); m=M('fabric','a5997f'); w,h=.47,.185
    for j in range(rows):
        for z in ((-.15,.15) if j<deep else (0,)):
            n=max(1,round((L-(.24 if j%2 else 0)-(.18*j if j>=rows-1 else 0))/w)); LL=n*w
            for i in range(n): s.box((w*1.03,h*1.10,.33 if j<deep else .36),(-LL/2+w*(i+.5)+g.uniform(-.02,.02),h*(j+.5),z+g.uniform(-.015,.015)),m.but(tint=m.tint*g.uniform(.72,1.04)),.062,g.uniform(-4,4),g.uniform(-3,3),g.uniform(-2.5,2.5),faces='xXyYzZ',cell=2)
    s.solid((0,rows*h/2,0),(L,rows*h,.46),surf='dirt')
def hedgehog(s,seed=0):
    """three steel beams, so that no car gets through"""
    g=np.random.default_rng(seed); L=1.75; m=M('metal_worn').but(tint=np.array([.34,.22,.17])); q=L/2*.5774
    with s.at(0,q-.02,0,g.uniform(0,360),35.264), s.at(0,0,0,0,0,45):
        for sz in ((L,.13,.13),(.13,L,.13),(.13,.13,L)):
            a=sz.index(L); u=[x for x in range(3) if x!=a]; W=list(sz); W[u[0]]=.022; s.box(W,(0,0,0),m,0)
            for sg in (-1,1): f=list(sz); f[u[1]]=.022; c=[0,0,0]; c[u[1]]=sg*.054; s.box(f,c,m,0)
            s.hull([(x*sz[0]/2,y*sz[1]/2,z*sz[2]/2) for x in (-1,1) for y in (-1,1) for z in (-1,1)],surf='metal')
def drum(s,c='4a5a48',lying=False,seed=0):
    m=M('metal',c,gloss=.15); prof=[(0,0),(.285,0),(.285,.29),(.298,.305),(.285,.32),(.285,.57),(.298,.585),(.285,.60),(.285,.87),(.265,.87),(.265,.85),(0,.85)]
    if lying: s.lathe([(r,y-.435) for r,y in prof],(0,.295,0),m,12,pitch=90); s.solid((0,.29,0),(.54,.56,.87),surf='metal')
    else: s.lathe(prof,(0,0,0),m,12); s.solid((0,.435,0),(.52,.87,.52),surf='metal')
def ammo(s,seed=0):
    """two flat green boxes, one of them open"""
    m=M('plain','5a6248'); [s.box((.78,.24,.34),(0,.12+.245*i,.03*i),m.but(tint=m.tint*(1-.12*i)),.008,yaw=i*9-4) for i in range(2)]; [s.box((.03,.05,.36),(x,.12+.245*i,.03*i),BLACK,0,yaw=i*9-4) for x in (-.25,.25) for i in range(2)]; s.solid((0,.24,0),(.80,.48,.38),surf='wood')
# ================================================================= houses
def boards_over(s,w,h,seed=0):
    """boards nailed over a window: y = 0 is its lower edge, +z outside. They can be shot off, one piece like a fence"""
    g=np.random.default_rng(700+seed); y=.02; k=0
    while y<h-.08:
        b=g.uniform(.15,.21); a=g.uniform(-4.5,4.5); L=w+g.uniform(.24,.50); s.box((L,b,.028),(g.uniform(-.05,.05),y+b/2,.055+.014*(k%2)),old(g,.05),0,roll=a); [s.cyl(.012,.012,(x,y+b/2,.085),IRON,5,pitch=90) for x in (-w/2-.06,w/2+.06)]; s.solid((0,y+b/2,.06),(w+.2,b,.05),surf='wood'); y+=b+g.uniform(.04,.20); k+=1
def shots(s,w,h,n=9,seed=0,c='cbbfa8'):
    """bullet holes in a wall, around (0, 0), +z outside"""
    g=np.random.default_rng(800+seed); m=M('plain',c); K=M('plain','211d1a')
    for i in range(n):
        x,y=float(np.clip(g.normal(0,w/3),-w/2,w/2)),float(np.clip(g.normal(0,h/3),-h/2,h/2)); r=g.uniform(.030,.062); a=g.uniform(0,1.5)
        for q,mm,z in ((r,m.but(tint=m.tint*g.uniform(.6,1)),.004),(r*.42,K,.007)): v=[(x+q*math.cos(a+t*math.pi/3)*(1 if q<.03 else g.uniform(.7,1.25)),y+q*math.sin(a+t*math.pi/3),z) for t in range(6)]; s.tris(v,[(0,0,1)]*6,[(0,0)]*6,[(0,1,2),(0,2,3),(0,3,4),(0,4,5)],mm)
def litter(s,k=0):
    """something small that lies in the street: pieces of a wall, a splinter, a sheet of paper, a shingle, empty shells"""
    g=np.random.default_rng(1500+k); what=['wall','wall','wood','paper','shingle','shells','glass'][int(g.integers(7))]
    if what=='wall': [s.box((e*1.3,e*.55,e*.8),(g.uniform(-.25,.25),e*.24,g.uniform(-.25,.25)),[M('brick_red','d8c8bc'),M('concrete','a89a86'),M('plain','cfc8ba')][int(g.integers(3))],0,g.uniform(0,180),g.uniform(-10,10)) for e in g.uniform(.05,.17,int(g.integers(1,4)))]
    elif what=='wood': [s.box((g.uniform(.35,1.1),.022,g.uniform(.04,.11)),(g.uniform(-.1,.1),.013+.02*i,g.uniform(-.15,.15)),old(g),0,g.uniform(0,180)) for i in range(int(g.integers(1,3)))]
    elif what=='paper': [s.box((.21,.003,.297),(g.uniform(-.4,.4),.004,g.uniform(-.4,.4)),M('plain',['f1eee6','e6e0d0','d9dde0'][i%3]),0,g.uniform(0,180),faces='Y') for i in range(int(g.integers(1,4)))]
    elif what=='shingle': [s.box((.30,.010,.18),(g.uniform(-.3,.3),.008,g.uniform(-.3,.3)),M('plain',['4a4038','3d454c'][i%2]),0,g.uniform(0,180),faces='YxXzZ') for i in range(2)]
    elif what=='shells': [s.box((.011,.011,.045),(g.normal(0,.16),.007,g.normal(0,.16)),M('metal','c9a04a',gloss=.6),0,g.uniform(0,180),faces='YxXzZ') for i in range(9)]
    else: [s.tris([(x,.006,z),(x+g.uniform(.03,.10),.006,z+g.uniform(-.03,.05)),(x+g.uniform(-.02,.05),.006,z+g.uniform(.04,.10))],[(0,1,0)]*3,[(0,0)]*3,[(0,2,1)],M('plain','b9d2da',gloss=1.0)) for x,z in g.normal(0,.22,(12,2))]
def smolder(s,x,y,z,w,h):
    """a little smoke that still rises here, w x h meters"""
    s.smolder.append([round(float(q),2) for q in (*s.tp((x,y,z)),w,h)])
def ragged(s,w,h,t,out,inn,side,seed=0,deep=.36,parts='lrt',lay=(0,0)):
    """the torn edge of a square hole in something flat: w x h, y = 0 is its lower edge, +z outside, t = how thick it is. parts: left, right, top, bottom"""
    def edge(g,L,n):      # how far it still sticks into the hole along one side
        v=g.uniform(.02,deep,n+1); v[g.permutation(n+1)[:max(1,n//3)]]*=.25; return np.linspace(0,L,n+1),v
    nh,nw=max(4,round(h/.28)),max(4,round(w/.26))
    for z,m,more in ((t/4,out,lay[0]),(-t/4,inn,lay[1])):
        g=np.random.default_rng(1000+seed); E={k:edge(g,h if k in 'lr' else w,nh if k in 'lr' else nw) for k in 'lrtb'}
        for k in parts:
            q,v=E[k]; v=v+more
            if k in 'lr': sg=-1 if k=='l' else 1; P=[(sg*(w/2+.02),0)]+[(sg*(w/2-d),y) for y,d in zip(q,v)]+[(sg*(w/2+.02),h)]; s.poly(P if sg<0 else P[::-1],t/2,m,(0,0,z),side=side)
            elif k=='t': s.poly([(-w/2,h+.02)]+[(-w/2+x,h-d) for x,d in zip(q,v)]+[(w/2,h+.02)],t/2,m,(0,0,z),side=side)
            else: s.poly(([(-w/2,-.02)]+[(-w/2+x,d) for x,d in zip(q,v)]+[(w/2,-.02)])[::-1],t/2,m,(0,0,z),side=side)
def breach(s,w,h,t,out,inn,seed=0,floor=0.0):
    """a hole that a shell has made in a wall. The wall itself has a square one: this makes its edge ragged. y = 0 is the lower edge, +z outside,
    floor = how far below the lower edge the ground outside is"""
    g=np.random.default_rng(1000+seed); side=M('concrete','8f7f6a'); ragged(s,w,h,t,out,inn,side,seed)
    for sg in (-1,1): s.solid((sg*(w/2-.06),h/2,0),(.12,h,t),surf='wood')
    s.solid((0,h-.05,0),(w,.10,t),surf='wood')
    for i in range(6):      # what held the wall up
        sg=1 if i%2 else -1; y=g.uniform(.25,h-.3); L=g.uniform(.25,.62); s.box((L,.085,.04),(sg*(w/2-L*.40),y,g.uniform(-.05,.05)),old(g,.1),0,yaw=g.uniform(-24,24),roll=g.uniform(-16,16))
    for i in range(3): L=g.uniform(.25,.55); s.box((.04,L,.085),(g.uniform(-w/2+.2,w/2-.2),h-L*.35,g.uniform(-.05,.05)),old(g,.1),0,pitch=g.uniform(-18,18),roll=g.uniform(-14,14))
    for i in range(34):      # and what's left of it, outside and inside
        o=i%5>1; e=g.uniform(.07,.30); x=float(np.clip(g.normal(0,w*.40),-w,w)); z=(t/2+abs(g.normal(0,.65))) if o else -(t/2+abs(g.normal(0,.5))); s.box((e,e*g.uniform(.18,.5),e*g.uniform(.4,.9)),(x,(-floor if o and z>.28 else 0)+e*.12,z),[out,side,inn][i%3],0,g.uniform(0,180),g.uniform(-14,14),g.uniform(-12,12))
    s.soot.append(dict(p=tuple(s.tp((0,h*.5,.18))),r=2.9,a=.93,n=tuple(s.tn(np.array([[0,0,1.]]))[0])))
def roof_hole(s,hole,half,y,rise,yc,floor,RM,CE,seed=0):
    """where a shell came through a roof (homes.gable has cut it out): torn boards, rafters, the walls of the loft, and what fell into the room.
    half = half the depth of the house, y = top of its walls, yc = the ceiling, floor = the floor below"""
    a,b,c,d=hole; g=np.random.default_rng(1300+seed); W=c-a; cx=(a+c)/2; an=math.atan2(rise,half); top=lambda z: y+.07+rise*(1-z/half); L=(d-b)/math.cos(an); I=M('wood','7d6a55'); INS=M('fabric','c9a98a'); B=M('wood','a08b70')
    lo=top(d)-.19; hi=top(b)-.19
    for p in ([(a,yc,d),(a,yc,b),(a,hi,b),(a,lo,d)],[(c,yc,b),(c,yc,d),(c,lo,d),(c,hi,b)],[(a,yc,b),(c,yc,b),(c,hi,b),(a,hi,b)],[(c,yc,d),(a,yc,d),(a,lo,d),(c,lo,d)]): s.quad(p,INS)
    for x in np.arange(a+.30,c,.58):      # the uprights in there
        s.box((.05,hi-yc,.05),(x,(yc+hi)/2,b+.02),I,0)
    with s.at(cx,top(d),d,0,math.degrees(an)-90):
        with s.at(0,0,-.095): ragged(s,W,L,.19,RM,B,I,seed,.40,'lrtb',(0,.10))
        for i,x in enumerate(np.arange(-W/2+.22,W/2,.52)):      # rafters, broken off
            for up in (0,1):
                k=g.uniform(.18,.52) if up or i%3 else g.uniform(.5,.95); s.box((.045,k+.15,.14),(x,(L+.15-(k+.15)/2) if up else (k+.15)/2-.15,-.265),old(g,.1),0,pitch=(-1 if up else 1)*g.uniform(2,9)); s.box((.045,.16,.05),(x,(L-k-.05) if up else k+.05,-.30),old(g,.2),0,pitch=g.uniform(-14,14),roll=g.uniform(-9,9))
        for i in range(26):      # shingles that lie around it
            q=g.uniform(0,6.283); r=g.uniform(1.0,1.5); x,v=W/2*r*math.cos(q)*1.1,L/2+L/2*r*math.sin(q)*.95
            if abs(x)<W/2+.05 and -.05<v<L+.05: continue
            s.box((g.uniform(.18,.34),g.uniform(.12,.22),.018),(x,v,.014+.006*(i%3)),RM.but(tint=RM.tint*g.uniform(.7,1.15)),0,roll=g.uniform(-60,60))
    with s.at(cx,yc,b,0,90), s.at(0,0,-.012): ragged(s,W,d-b,.024,CE,CE,M('plain','b9b2a4'),seed+5,.34,'lrtb')
    # what fell down
    x=cx+(W/2+.45)*(1 if abs(c)<abs(a) else -1); sg=1 if abs(c)<abs(a) else -1
    with s.at(x-sg*.25,floor,2.55,g.uniform(0,360)): rubble(s,.80,.34,seed+3,'wood')
    with s.at(x+sg*.10,floor+.40,1.35,sg*28,-38,8): s.box((1.05,.05,1.25),(0,0,0),RM,0); s.box((1.0,.03,1.2),(0,-.04,0),B,0); [s.box((.045,.12,1.5),(u,-.11,.1),old(g,.1),0) for u in (-.4,.1)]
    for i in range(7): k=g.uniform(.7,2.0); s.box((.045,.09,k),(x-sg*g.uniform(-.7,1.0),floor+g.uniform(.05,.16),g.uniform(1.0,4.4)),old(g,.1),0,g.uniform(0,180),g.uniform(-5,5))
    for i in range(30): e=g.uniform(.06,.24); s.box((e,e*.25,e*g.uniform(.5,1)),(float(np.clip(g.normal(cx,1.3),a-.3,c+1.2 if sg>0 else c+.3)) if sg>0 else float(np.clip(g.normal(cx,1.3),a-1.2,c+.3)),floor+e*.12,g.uniform(.2,5.0)),[RM,B,CE][i%3],0,g.uniform(0,180),g.uniform(-9,9),g.uniform(-9,9))
    m=(b+d)/2; s.soot.append(dict(p=tuple(s.tp((cx,top(m)+.15,m))),r=2.9,a=.92,n=tuple(s.tn(np.array([[0,math.cos(an),math.sin(an)]]))[0]))); s.soot.append(dict(p=tuple(s.tp((cx,yc-.35,m))),r=2.0,a=.38)); smolder(s,cx+.3*W,lo-.3,m,1.9,7.0)
@contextlib.contextmanager
def fire(s,seed=0):
    """whatever is built in here has burned out long ago: rust, soot and ash instead of its colors"""
    was,s.plain,s.burnt=s.plain,False,np.random.default_rng(40+seed)
    try: yield
    finally: s.plain,s.burnt=was,None
def burnt(s,kind='sedan',seed=0):
    """a burned-out car. It doesn't burn again"""
    import cars
    with fire(s,seed), s.at(0,-.09,0): cars.car(s,kind,'8a8f94',seed=seed)
    s.soot.append(dict(p=tuple(s.tp((0,.3,0))),r=3.6,a=.88)); smolder(s,0,1.15,.4,1.7,6.5)
def burnt_truck(s,seed=0):
    """a moving truck that didn't get away, and what fell off it"""
    import cars
    with fire(s,seed), s.at(0,-.10,0): cars.mover(s,'8a8f94','8a8f94')
    s.soot.append(dict(p=tuple(s.tp((0,.4,-1.0))),r=6.0,a=.90)); smolder(s,.3,2.9,-2.2,2.2,8.0); g=np.random.default_rng(60+seed)
    for x,z,yaw,k in ((-.7,-6.0,14,0),(.75,-6.9,-30,1),(-1.5,-7.6,60,2)):
        with s.at(x,0,z,yaw), s.thing('boxes'): boxes(s,k+seed)
    with s.at(1.75,0,-5.6,-52), s.thing('armchair'): armchair(s,['8a4b3a','4d6f86'][seed%2])
    with s.at(.2,0,-8.3,24), s.thing('chair'):
        with s.ghost(), s.at(0,.24,0,0,0,90), s.at(0,-.45,0): chair(s,WDD)
        s.solid((0,.24,0),(.9,.46,.46),surf='wood')
    with s.at(-1.1,.26,-9.1,-38), s.thing('dresser'):
        with s.ghost(), s.at(0,0,-.40,0,90): dresser(s,1.2,False)
        s.solid((0,0,0),(1.2,.50,.84),surf='wood')
def side(s,P,w,x,m):
    """a shape seen from the side, as (z, y) all around, w wide"""
    q=[(-z,y) for z,y in P]; ar=sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(q,q[1:]+q[:1])); s.poly(q if ar>0 else q[::-1],w,m,(x,0,0),yaw=90)
def between(s,A,B,y0,y1,m):
    """walls from one outline (x, z) up to another, with a lid"""
    n=len(A); mid=np.mean([(x,0,z) for x,z in A],0)
    for i in range(n):
        j=(i+1)%n; p=[(A[i][0],y0,A[i][1]),(A[j][0],y0,A[j][1]),(B[j][0],y1,B[j][1]),(B[i][0],y1,B[i][1])]; nn=np.cross(np.subtract(p[1],p[0]),np.subtract(p[3],p[0])); s.quad(p if nn@(np.mean(p,0)*(1,0,1)-mid)>0 else [p[1],p[0],p[3],p[2]],m)
    v=[(x,y1,z) for x,z in B]; up=np.cross(np.subtract(v[1],v[0]),np.subtract(v[2],v[0]))[1]>0; s.tris(v,[(0,1,0)]*n,[(p[0]/m.m,p[2]/m.m) for p in v],[(0,i,i+1) if up else (0,i+1,i) for i in range(1,n-1)],m); s.hull([(x,y0,z) for x,z in A]+[(x,y1,z) for x,z in B],surf='metal')
def tank(s,seed=0,turn=-34):
    """a tank that was hit and has burned out, 6 m without its gun. It has lost a track, and the gun hangs down"""
    m=M('metal','8a8f94'); d=M('plain','202327'); hole=M('plain','000000',gloss=1.0)
    with fire(s,100+seed), s.at(0,-.05,0):
        side(s,[(2.45,.40),(3.0,.93),(-2.95,.93),(-2.65,.40)],1.95,0,m); side(s,[(3.08,.93),(3.02,1.02),(1.95,1.42),(-2.95,1.42),(-3.06,1.05),(-3.06,.93)],3.24,0,m)
        s.solid((0,.66,0),(1.95,.54,5.6),surf='metal'); s.hull([(x,y,z) for x in (-1.62,1.62) for z,y in ((3.08,.93),(1.95,1.42),(-2.95,1.42),(-3.06,.93))],surf='metal')
        for x in (-1,1):
            r=.40; O=[(z*2.35+z*r*math.sin(a),.47+r*math.cos(a)) for z,A in ((1,np.linspace(0,math.pi,7)),(-1,np.linspace(math.pi,0,7))) for a in A]; s.solid((x*1.36,.46,0),(.52,.90,5.3),surf='metal')
            if x<0:
                side(s,O,.48,x*1.36,d); [s.box((.52,.045,.13),(x*1.36,.055,-2.2+i*.275),d,0,faces='xXzZ') for i in range(17)]
            for z,y,q in [(2.35,.52,.31),(-2.35,.52,.31)]+[(-1.85+i*.74,.36,.30) for i in range(6)]:
                s.lathe([(q,-.12),(q,.05),(q*.80,.05),(q*.72,.015),(q*.34,.015),(q*.28,.08),(0,.08)],(x*(1.50 if x>0 else 1.60),y,z),m,14,roll=-90*x)
            for z0,z1 in (((-2.9,-1.55),(-1.5,-.1),(1.35,2.7)) if x>0 else ((-2.9,-.9),(-.85,1.0))): s.box((.03,.40,z1-z0),(x*1.635,.86,(z0+z1)/2),m,.006,roll=x*4)      # some of the plates in front of the wheels are missing
        for i in range(19): z=-2.95-i*.158; s.box((.50,.05,.13),(1.42+.55*(i/18)**2,.085,z),d,0,yaw=-14*(i/18))      # the track lies behind it
        # the turret, turned to one side
        with s.at(0,1.42,-.10,turn):
            A=[(-.92,-1.30),(-1.20,-.35),(-1.12,.55),(-.62,1.22),(.62,1.22),(1.12,.55),(1.20,-.35),(.92,-1.30)]; B=[(x*.80,z*.80-.05) for x,z in A]; between(s,A,B,0,.74,m); s.box((1.5,.34,.42),(0,.34,-1.42),m,.02,solid='metal')
            for sg in (-1,1): [s.cyl(.05,.20,(sg*(1.02+.02*i),.36+.11*(i%2),.30+.13*i),d,7,roll=-sg*60) for i in range(3)]
            for x,z,op in ((-.42,-.22,True),(.44,-.30,False)):
                s.cyl(.30,.12,(x,.72,z),m,14); s.cyl(.235,.012,(x,.838,z),hole if op else m,14)
                if op:
                    with s.at(x,.86,z-.33,0,-68): s.cyl(.27,.05,(0,0,0),m,14)
            with s.at(0,.36,1.14,0,7.5):
                s.box((.78,.44,.34),(0,0,.04),m,.05); s.tube([(0,0,.1),(0,0,1.7)],.105,m,10); s.tube([(0,0,1.7),(0,0,3.35)],.078,m,10); s.tube([(0,0,3.35),(0,0,3.68)],.115,m,10); s.hull([(x,y,z) for x in (-.09,.09) for y in (-.09,.09) for z in (.1,3.68)],surf='metal')
            s.tube([(-.70,.72,-.80),(-.82,1.60,-1.05),(-1.10,2.25,-1.20)],.012,d,4,False)
        [s.box((.50,.05,.36),(x,1.445,z),m,0) for x,z in ((-.5,2.0),(.55,-2.35),(-.55,-2.35))]; [s.box((2.2,.03,.06),(0,1.435,-1.75-i*.13),d,0) for i in range(4)]
    s.soot.append(dict(p=tuple(s.tp((0,.5,0))),r=6.2,a=.92)); smolder(s,-.45,2.2,-.45,2.1,9.5)
def shards(s,w,h,seed=0):
    """what's still in the frame of a window that has been shot out"""
    g=np.random.default_rng(1100+seed); m=M('plain','b9d2da',gloss=1.0)
    for i in range(9):
        k=i%4; L=g.uniform(.06,.20); b=g.uniform(.05,.13); t=g.uniform(.12,.88); P=[(-w/2+.05,t*h),(-w/2+.05,min(h,t*h+b)),(-w/2+.05+L,t*h+b*.4)] if k==0 else ([(w/2-.05,t*h),(w/2-.05-L,t*h+b*.5),(w/2-.05,min(h,t*h+b))] if k==1 else ([(-w/2+t*w,.05),(-w/2+t*w+b*.4,.05+L),(-w/2+t*w+b,.05)] if k==2 else [(-w/2+t*w,h-.05),(-w/2+t*w+b,h-.05),(-w/2+t*w+b*.5,h-.05-L)]))
        v=[(x,y,0) for x,y in P]
        for sg in (1,-1): s.tris(v,[(0,0,sg)]*3,[(0,0)]*3,[(0,1,2),(0,2,1)],m)
def burnt_tree(s,h=5.0,seed=0):
    """what is left of a tree: black, without leaves, and the top is gone"""
    g=np.random.default_rng(1200+seed); m=M('bark','4a423c'); lean=g.uniform(-.22,.22,2); P=lambda t: np.array([lean[0]*t*t*2,h*t,lean[1]*t*t*2]); s.tube([P(t) for t in (0,.35,.7,1)],[.19,.15,.12,.075],m,8)
    top=P(1); [s.box((.03,g.uniform(.25,.7),.05),(top[0]+g.uniform(-.05,.05),top[1]+.08,top[2]+g.uniform(-.05,.05)),M('wood','7d6a55'),0,g.uniform(0,180),g.uniform(-14,14),g.uniform(-14,14)) for _ in range(4)]      # splinters where it broke off
    for i in range(int(g.integers(5,8))):
        t=g.uniform(.42,.95); a=i*2.4+g.uniform(-.4,.4); L=g.uniform(.7,1.7)*(1.25-t*.5); p=P(t); d=np.array([math.cos(a),g.uniform(.35,.9),math.sin(a)]); q=p+d*L*.55; e=q+(d+np.array([g.uniform(-.4,.4),.25,g.uniform(-.4,.4)]))*L*.45; s.tube([p,q,e],[.055,.038,.014],m,5)
        if g.random()<.75: f=q+np.array([math.cos(a+1.1),.55,math.sin(a+1.1)])*L*.38; s.tube([q,f],[.026,.010],m,4,False)
    s.solid((0,h*.36,0),(.30,h*.72,.30),surf='wood'); s.soot.append(dict(p=tuple(s.tp((0,.2,0))),r=1.7,a=.72))
