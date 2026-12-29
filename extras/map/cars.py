"""Parked cars, a parcel truck and a city bus. Cars face +z."""
from props import *
from scipy.interpolate import PchipInterpolator
def curve(pts): z=np.array([p[0] for p in pts]); v=np.array([p[1] for p in pts]); o=np.argsort(z); return PchipInterpolator(z[o],v[o],extrapolate=True)
def smooth(P,F,ang=38):
    """corner normals that stay sharp across hard edges -> (points, normals, triangles, face index per triangle)"""
    P=np.asarray(P,float); fn=[];fa=[]
    for f in F: q=P[list(f)]; n=np.cross(q[2]-q[0],q[3]-q[1]) if len(f)==4 else np.cross(q[1]-q[0],q[2]-q[0]); a=np.linalg.norm(n); fn.append(n/max(a,1e-12)); fa.append(a)
    by={}
    for i,f in enumerate(F):
        for v in f: by.setdefault(v,[]).append(i)
    c=math.cos(math.radians(ang)); O=[];N=[];T=[];I=[]; 
    for i,f in enumerate(F):
        if fa[i]<1e-9: continue
        b=len(O)
        for v in f: n=sum(fn[j]*fa[j] for j in by[v] if fn[j]@fn[i]>c); O.append(P[v]); N.append(n/max(np.linalg.norm(n),1e-9))
        T.append((b,b+1,b+2)); I.append(i)
        if len(f)==4: T.append((b,b+2,b+3)); I.append(i)
    return np.array(O),np.array(N),np.array(T),np.array(I)
def emit(s,P,F,mats,ang=38):
    O,N,T,I=smooth(P,F,ang); mi=np.array([id(mats[i]) for i in I])
    for m in {id(q):q for q in mats if q is not None}.values(): t=T[mi==id(m)]; u=np.unique(t); r=np.full(len(O),-1); r[u]=np.arange(len(u)); s.tris(O[u],N[u],O[u][:,[2,1]]/m.m,r[t],m)
SPEC={
 'sedan':dict(top=[(2.27,.52),(2.2,.66),(1.95,.76),(1.3,.87),(.80,.93),(-.9,.97),(-1.55,1.0),(-2.0,.98),(-2.22,.88),(-2.27,.60)],wid=[(2.27,.60),(2.15,.74),(1.6,.85),(.6,.895),(-.8,.895),(-1.6,.87),(-2.1,.80),(-2.27,.66)],roof=[(1.02,.90),(.30,1.36),(-.05,1.455),(-.55,1.46),(-.95,1.41),(-1.72,.99)],wr=.60,win=(.66,-1.18),b=(-.27,),ws=(1.02,.16),rw=(-.92,-1.72),wh=(1.40,-1.36),R=.325,yb=.21),
 'hatch':dict(top=[(2.0,.55),(1.93,.70),(1.7,.82),(1.15,.93),(.78,.99),(-1.0,1.02),(-1.6,1.03),(-1.86,.96),(-1.92,.62)],wid=[(2.0,.62),(1.88,.75),(1.4,.84),(.4,.875),(-.9,.875),(-1.5,.85),(-1.92,.72)],roof=[(1.0,.96),(.38,1.40),(.0,1.52),(-.7,1.54),(-1.15,1.50),(-1.35,1.44),(-1.80,1.02)],wr=.62,win=(.70,-1.30),b=(-.18,),ws=(1.0,.18),rw=(-1.36,-1.80),wh=(1.22,-1.22),R=.31,yb=.22),
 'suv':dict(top=[(2.32,.62),(2.25,.82),(2.0,.95),(1.35,1.05),(.95,1.09),(-1.0,1.12),(-1.9,1.13),(-2.18,1.08),(-2.26,.70)],wid=[(2.32,.70),(2.2,.84),(1.6,.93),(.4,.955),(-1.0,.955),(-1.8,.935),(-2.26,.84)],roof=[(1.16,1.06),(.58,1.54),(.2,1.70),(-.6,1.73),(-1.4,1.71),(-1.75,1.64),(-2.16,1.12)],wr=.68,win=(.86,-1.80),b=(-.10,-1.05),ws=(1.16,.36),rw=(-1.80,-2.16),wh=(1.44,-1.40),R=.37,yb=.29),
 'pickup':dict(top=[(2.6,.66),(2.53,.86),(2.25,.98),(1.6,1.07),(1.2,1.10),(-.4,1.12),(-.62,1.12),(-2.4,1.10),(-2.62,1.07),(-2.66,.66)],wid=[(2.6,.74),(2.45,.86),(1.8,.94),(.4,.955),(-1.0,.955),(-2.2,.955),(-2.66,.92)],roof=[(1.42,1.07),(.86,1.54),(.5,1.70),(-.1,1.72),(-.42,1.66),(-.62,1.12)],wr=.68,win=(1.14,-.40),b=(.30,),ws=(1.42,.64),rw=(-.44,-.62),wh=(1.72,-1.62),R=.38,yb=.33)}
def wheel(s,R,w=.21):
    """axis along x, outside towards +x"""
    s.lathe([(R*.62,-w/2),(R*.94,-w/2),(R,-w*.32),(R,w*.32),(R*.94,w/2),(R*.70,w/2),(R*.66,w*.40)],(0,0,0),M('plain','17181a'),18,roll=-90); s.lathe([(R*.67,w*.40),(R*.64,w*.30),(R*.60,w*.10),(0,w*.10)],(0,0,0),M('metal','4a4f54'),16,roll=-90)
    for i in range(5):
        a=i*2*np.pi/5; s.box((.03,R*.52,.065),(w*.33,math.sin(a)*R*.36,math.cos(a)*R*.36),M('metal','d9dde0',gloss=.7),.01,pitch=90-math.degrees(a))
    s.lathe([(0,.0),(R*.17,0),(R*.15,.03),(0,.035)],(w*.32,0,0),M('metal','d9dde0',gloss=.7),12,roll=-90)
def car(s,kind='sedan',c='2f5f86',taxi=False,seed=0,solid=True):
    p=SPEC[kind]; top,wid,roof=curve(p['top']),curve(p['wid']),curve(p['roof']); z0,z1=min(q[0] for q in p['top']),max(q[0] for q in p['top']); R=p['R']; A=R+.055; yb=p['yb']; bm=M('plain',c,gloss=.75); dk=M('plain','202327'); gl=GLASSD
    zs=sorted({round(float(q),4) for q in list(np.linspace(z0,z1,26))+[w+A*math.cos(a) for w in p['wh'] for a in np.linspace(0,np.pi,11)]+[z0+.03,z1-.03]}); zs=[q for i,q in enumerate(zs) if i==0 or q-zs[i-1]>.018]; P=[];F=[];mt=[]
    bed=kind=='pickup'
    for z in zs:
        w=float(wid(z)); t=float(top(z)); wm=w+.028; e=min(1,(min(z-z0,z1-z)+.02)/.16); lo=yb+(1-e)*.06; ar=0
        for q in p['wh']:
            if abs(z-q)<A: ar=max(ar,R+math.sqrt(max(A*A-(z-q)**2,0)))
        y1=max(lo,ar); y3=max(t*.60,y1+.03); y4=max(t*.78,y1+.055); half=[(w*.90,y1),(w*.985,y1+.045 if ar==0 else y1),(wm,y3),(wm-.004,y4),(w,t-.075),(w-.035,t-.018),(w*.70,t+.010),(w*.35,t+.020)]
        P+=[(0,lo,z)]+[(x,y,z) for x,y in half]+[(0,t+.022,z)]+[(-x,y,z) for x,y in half[::-1]]
    k=18
    for i in range(len(zs)-1):
        for j in range(k): a=i*k+j; b=i*k+(j+1)%k; F.append((a,b,b+k,a+k)); mt.append(dk if j in (0,17) or (j in (1,16) and True and yb+.045>0 and False) else (dk if j in(1,16) else bm))
    for i,g in ((0,1),(len(zs)-1,-1)): r=[i*k+j for j in range(k)]; [ (F.append((r[j],r[j+1],r[k-2-j],r[k-1-j]) if False else ((r[k-j],r[k-j-1],r[j+1],r[j]) if j>0 else (r[0],r[k-1],r[1],r[1]))[::1] if g>0 else ((r[j],r[j+1],r[k-j-1],r[k-j]) if j>0 else (r[0],r[1],r[k-1],r[k-1]))),mt.append(bm)) for j in range(0,9)]
    F=[f if len(set(f))==4 else tuple(dict.fromkeys(f)) for f in F]; F=[f for f in F if len(f)>=3]; mt=mt[:len(F)]; emit(s,P,F,mt)
    # cabin
    ra,rb=p['roof'][0][0],p['roof'][-1][0]; lo_,hi_=min(ra,rb),max(ra,rb); marks=[hi_,lo_,p['ws'][1],p['rw'][0],p['win'][0],p['win'][1]]+[b+d for b in p['b'] for d in (-.045,.045)]; zs=sorted({round(float(q),4) for q in list(np.linspace(lo_,hi_,20))+marks}); zs=[q for i,q in enumerate(zs) if i==0 or q-zs[i-1]>.012 or q in [round(m,4) for m in marks]]; P=[];F=[];mt=[]
    for z in zs:
        t=float(top(z)); w=float(wid(z))-.055; y=max(float(roof(z)),t+.004); h=y-t; f=min(1,h/.42); wr=p['wr']+(w-p['wr'])*(1-f); x=lambda q:w+(wr-w)*q
        half=[(w,t-.03),(x(.10),t+h*.10),(x(.84),t+h*.84),(x(.93),t+h*.93),(x(1.0)-.06*f,t+h*.995),(x(1)*.5,y+.016*f)]; P+=[(a,b,z) for a,b in half]+[(0,y+.022*f,z)]+[(-a,b,z) for a,b in half[::-1]]
    k=13
    for i in range(len(zs)-1):
        zm=(zs[i]+zs[i+1])/2; side=p['win'][1]<zm<p['win'][0] and all(abs(zm-b)>.045 for b in p['b']); front=p['ws'][1]<zm<p['ws'][0]; back=min(p['rw'])<zm<max(p['rw'])
        for j in range(k-1): a=i*k+j; F.append((a,a+1,a+1+k,a+k)); mt.append(gl if (j in(1,10) and side) or (j in (4,5,6,7) and (front or back)) else bm)
    emit(s,P,F,mt)
    if bed: s.box((1.52,.02,1.86),(0,1.1415,-1.60),M('plain','1b1d20'),.004); [s.box((.09,.05,1.98),(x*.86,1.14,-1.61),bm,.02) for x in (-1,1)]
    # the rest
    for q in p['wh']:
        for sg in (-1,1):
            w=float(wid(q)); s.box((.34,A*1.35,A*1.9),(sg*(w-.20),R+A*.28,q),M('plain','0e0f10'),.01)
            with s.at(sg*(w-.075),R,q,yaw=0 if sg>0 else 180): wheel(s,R)
    wf=float(wid(z1-.10)); wb=float(wid(z0+.08)); tf=float(top(z1-.12)); tb=float(top(z0+.10)); chrome=M('metal','c9ced1',gloss=.8)
    for x in (-1,1):
        s.box((.30,.13,.10),(x*(wf-.20),tf-.115,z1-.075),M('plain','e9eef0',gloss=1,glow=.12),.03,yaw=x*22); s.box((.28,.14,.08),(x*(wb-.17),tb-.16,z0+.045),M('plain','a81f1c',gloss=.9,glow=.10),.025,yaw=-x*14); s.box((.19,.13,.09),(x*(float(wid(p['win'][0]-.05))+.07),float(top(p['win'][0]))+.10,p['win'][0]-.05),bm,.035)
        for z in list(p['b'])+[p['win'][0]+.05,p['win'][1]+.02]:
            if any(abs(z-q)<A-.05 for q in p['wh']) and z<0: z=[q for q in p['wh'] if q<0][0]+A+.03
            w=float(wid(z)); t=float(top(z)); s.tube([(x*(w*.99),yb+.08,z),(x*(w+.030),t*.60,z),(x*(w+.026),t*.78,z),(x*(w+.003),t-.075,z)],.0045,dk,4,False)
        for z in p['b']: w=float(wid(z)); s.box((.022,.028,.16),(x*(w+.030),float(top(z))-.15,z-.17 if False else z+.16),chrome if not taxi else dk,.006); s.box((.022,.028,.16),(x*(w+.030),float(top(z))-.15,p['win'][1]+.25),chrome if not taxi else dk,.006)
    s.box((wf*1.15,.15,.04),(0,tf-.21,z1-.018),M('plain','191b1e',gloss=.3),.015); [s.box((wf*1.10,.012,.012),(0,tf-.25+i*.035,z1+.003),chrome,.002) for i in range(3)]; s.box((wf*2.02,.10,.12),(0,yb+.15,z1-.055),dk,.04); s.box((wb*2.02,.11,.12),(0,yb+.17,z0+.055),dk,.04); s.sign(['plate1','plate2','plate3'][seed%3],.32,(0,yb+.20,z1+.008)); s.sign(['plate1','plate2','plate3'][seed%3],.32,(0,tb-.24 if kind!='pickup' else .62,z0-.012),yaw=180); s.quad([(-wf,.012,z1-.1),(wf,.012,z1-.1),(wb,.012,z0+.1),(-wb,.012,z0+.1)],M('plain','0a0a0a')) if False else None
    if taxi: s.box((.52,.16,.18),(0,1.55,-.3),M('plain','f6efd8',glow=.5),.03); letters(s,'TAXI','anton',.15,.01,BLACK,BLACK,(0,1.555,-.205)); [[s.box((.012,.055,.055),(x*(float(wid(z))+.028),.70+(i%2)*.055,z),BLACK,.001) for i,z in enumerate(np.arange(-.85,.95,.056))] for x in (-1,1)]
    if solid:
        W=float(wid(0))*2; s.solid((0,.55,(z0+z1)/2),(W,.80,z1-z0-.12),surf='metal'); r0,r1=p['ws'][1]+.15,p['rw'][0]-.12; hh=float(roof((r0+r1)/2)); s.solid((0,(hh+.9)/2,(r0+r1)/2),(W-.25,hh-.9,r0-r1),surf='glass')
        for a,b in ((r0,p['ws'][0]),(r1,p['rw'][1])): s.solid((0,(hh+float(top(b)))/2-.16,(a+b)/2),(W-.3,.30,abs(b-a)*.9),surf='glass')
def parcel_truck(s,c='f4f2ec',c2='1f5c8a'):
    b=M('plain',c,gloss=.4); bl=M('plain',c2,gloss=.5); s.box((2.12,2.30,4.5),(0,1.80,-.95),b,.05); s.box((2.14,.30,4.52),(0,1.0,-.95),bl,.02); s.box((2.0,.22,6.0),(0,.55,-.1),M('plain','23262a'),.02)
    prof=[(1.30,.55),(3.02,.55),(3.08,.95),(2.98,1.18),(2.55,1.32),(2.02,2.32),(1.30,2.36)]; s.poly([(-z,y) for z,y in prof][::-1],1.98,bl,(0,0,0),yaw=90) ; n=np.array([0,.47,.88]); 
    s.quad([(-.86,1.40,2.525),(.86,1.40,2.525),(.80,2.22,2.09),(-.80,2.22,2.09)],GLASSD); [s.quad([(x*.996,1.36,2.42),(x*.996,1.36,1.50),(x*.996,2.12,1.50),(x*.996,2.12,2.06)][::(1 if x>0 else -1)],GLASSD) for x in (-1,1)]
    [s.box((.30,.17,.06),(x*.72,.98,3.05),M('plain','eef2f3',gloss=1,glow=.12),.03) for x in (-1,1)]; s.box((1.1,.22,.04),(0,.95,3.075),M('plain','17191c'),.01); s.box((2.06,.22,.16),(0,.62,3.06),M('plain','23262a'),.04); [s.box((.16,.10,.05),(x*.95,.80,-3.215),M('plain','a81f1c',gloss=.9,glow=.1),.01) for x in (-1,1)]; [(s.box((.06,.34,.18),(x*1.20,1.62,2.35),BLACK,.02),s.tube([(x*.98,1.5,2.4),(x*1.2,1.5,2.35)],.012,BLACK,5)) for x in (-1,1)]
    [s.box((1.0,1.95,.02),(x*.51,1.78,-3.21),b.but(tint=b.tint*.93),.01) for x in (-1,1)]; [s.box((.03,1.7,.03),(x*.12,1.78,-3.23),CHROME,.004) for x in (-1,1)]; s.sign('delivery',2.6,(1.072,2.05,-.95),yaw=90,thick=.01); s.sign('delivery',2.6,(-1.072,2.05,-.95),yaw=-90,thick=.01); s.sign('plate2',.32,(0,.62,-3.22),yaw=180)
    for z in (2.15,-1.9):
        for sg in (-1,1): 
            s.box((.32,.62,.95),(sg*.88,.60,z),M('plain','0e0f10'),.01)
            with s.at(sg*.93,.41,z,yaw=0 if sg>0 else 180): wheel(s,.41,.26)
    s.solid((0,1.75,-.95),(2.12,2.42,4.5),surf='metal'); s.solid((0,.95,2.2),(1.98,.80,1.8),surf='metal'); s.solid((0,1.8,1.65),(1.98,1.1,.9),surf='metal')
def bus(s,c='e8e4da',c2='2a6b78'):
    L=11.0; W=2.5; b=M('plain',c,gloss=.45); s.box((W,2.55,L),(0,1.70,0),b,.11); s.box((W+.012,.62,L-.18),(0,.78,0),M('plain',c2,gloss=.5),.02); s.box((W+.014,.05,L-.18),(0,1.14,0),M('plain','f0b13a'),.004); s.box((W-.2,.2,L-.3),(0,.40,0),BLACK,.02); s.box((W-.5,.18,3.2),(0,3.03,-2.6),M('plain','d6d2c8'),.05)
    for x in (-1,1):
        for i in range(6): s.box((.012,.86,1.42),(x*(W/2+.004),2.02,3.65-i*1.56),GLASSD,.004)
        for z in ((3.65,.2) if x>0 else ()): s.box((.02,2.12,1.10),(x*(W/2+.006),1.55,z),M('plain','33383c'),.006); [s.box((.012,1.85,.46),(x*(W/2+.018),1.60,z+q),GLASSD,.004) for q in (-.26,.26)]
    s.box((W-.24,1.20,.012),(0,1.98,L/2+.004),GLASSD,.004); s.box((W-.4,.30,.02),(0,2.78,L/2+.004),BLACK,.004); s.sign('bus_12',1.55,(0,2.78,L/2+.012),glow=.9); s.box((W-.5,.72,.012),(0,2.1,-L/2-.004),GLASSD,.004); [s.lathe([(0,0),(.12,0),(.11,.03),(0,.045)],(x*.90,.86,L/2-.005),M('plain','eef2f3',gloss=1,glow=.12),14,pitch=90) for x in (-1,1)]; [s.box((.16,.30,.03),(x*1.05,1.0,-L/2-.004),M('plain','a81f1c',gloss=.9,glow=.1),.01) for x in (-1,1)]; s.box((W-.02,.24,.16),(0,.52,L/2-.02),M('plain','23262a'),.05); s.box((W-.02,.24,.16),(0,.52,-L/2+.02),M('plain','23262a'),.05); s.sign('billboard',2.9,(-W/2-.012,.80,-1.2),yaw=-90,thick=.004,h=.58)
    [(s.box((.10,.42,.20),(x*(W/2+.22),2.15,L/2-.05),BLACK,.03),s.tube([(x*(W/2-.1),2.65,L/2-.05),(x*(W/2+.2),2.55,L/2),(x*(W/2+.22),2.36,L/2-.04)],.018,BLACK,6)) for x in (-1,1)]
    for z in (3.0-.62,-2.9):
        for sg in (-1,1):
            s.box((.30,.86,1.12),(sg*(W/2-.14),.62,z),M('plain','0e0f10'),.01)
            with s.at(sg*(W/2-.10),.48,z,yaw=0 if sg>0 else 180): wheel(s,.48,.28)
    s.solid((0,1.66,0),(W,2.66,L),surf='metal')
LETTERS=dict(S='111100111001111',C='111100100100111',H='101101111101101',O='111101101101111',L='100100100100111',B='110101110101110',U='101101101101111')
def block_text(s,text,h,m,c,yaw=0):
    """letters made of squares: a few corners instead of thousands"""
    q=h/5; w=len(text)*4*q-q
    with s.at(*c,yaw):
        for k,ch in enumerate(text):
            if ch not in LETTERS: continue
            for r in range(5):
                row=LETTERS[ch][r*3:r*3+3]+'0'; a=None
                for i,v in enumerate(row):
                    if v=='1' and a is None: a=i
                    if v=='0' and a is not None: x0,x1=-w/2+(k*4+a)*q,-w/2+(k*4+i)*q; y=h/2-r*q; s.quad([(x0,y-q,0),(x1,y-q,0),(x1,y,0),(x0,y,0)],m); a=None
def big_wheels(s,x,zs,R=.45,w=.28):
    """x = how far out their outsides are"""
    for z in zs:
        for sg in (-1,1):
            s.box((.34,R*1.62,R*2.36),(sg*(x-.20),R*1.30,z),M('plain','0e0f10'),.01)
            with s.at(sg*(x-w/2),R,z,yaw=0 if sg>0 else 180): wheel(s,R,w)
def mirrors(s,x,y,z):
    for sg in (-1,1): s.box((.07,.36,.20),(sg*(x+.17),y,z),BLACK,.02); s.tube([(sg*(x-.05),y-.05,z+.03),(sg*(x+.17),y-.05,z)],.013,BLACK,5)
def mover(s,c='f4f2ec',c2='c9502f'):
    """a moving truck, 8.4 m"""
    W=2.30; b=M('plain',c,gloss=.35); cab=M('plain',c2,gloss=.55); s.box((W,2.52,6.1),(0,1.98,-1.75),b,.05); s.box((W+.012,.10,6.08),(0,3.10,-1.75),cab,.01); s.box((W+.012,.16,6.08),(0,.82,-1.75),cab,.01); s.box((2.06,.24,7.4),(0,.60,-.75),M('plain','23262a'),.02)
    [s.box((.014,.70,5.7),(x*(W/2+.001),1.86,-1.75),cab,.004) for x in (-1,1)]; [s.box((.016,.07,5.7),(x*(W/2+.001),2.32,-1.75),M('plain','f0b13a'),.002) for x in (-1,1)]; [s.box((.045,2.40,.05),(x*(W/2-.02),1.98,-1.75+z*3.04),STEEL,.008) for x in (-1,1) for z in (-1,1)]
    prof=[(1.36,.52),(3.44,.52),(3.52,.92),(3.42,1.22),(3.02,1.40),(2.38,2.44),(1.36,2.50)]; s.poly([(-z,y) for z,y in prof][::-1],2.10,cab,(0,0,0),yaw=90)
    s.quad([(-.92,1.47,2.995),(.92,1.47,2.995),(.86,2.36,2.448),(-.86,2.36,2.448)],GLASSD); [s.quad([(x*1.056,1.44,2.86),(x*1.056,1.44,1.66),(x*1.056,2.24,1.66),(x*1.056,2.24,2.40)][::(1 if x>0 else -1)],GLASSD) for x in (-1,1)]
    [s.box((.32,.18,.06),(x*.76,.98,3.495),M('plain','eef2f3',gloss=1,glow=.12),.03) for x in (-1,1)]; s.box((1.1,.26,.04),(0,.98,3.505),M('plain','17191c'),.01); s.box((2.16,.24,.16),(0,.62,3.47),M('plain','23262a'),.04); [s.box((.16,.10,.05),(x*1.0,.70,-4.815),M('plain','a81f1c',gloss=.9,glow=.1),.01) for x in (-1,1)]
    [s.tube([(x*1.062,yy,1.62),(x*1.062,yy,2.55)],.004,BLACK,4,False) for x in (-1,1) for yy in (.70,1.38)]; [s.box((.02,.03,.14),(x*1.06,1.28,1.80),CHROME,.005) for x in (-1,1)]
    s.box((W-.22,2.24,.02),(0,1.94,-4.808),b.but(tint=b.tint*.90),.01); [s.box((W-.24,.012,.03),(0,.95+i*.28,-4.814),b.but(tint=b.tint*.70),0) for i in range(8)]; s.box((.30,.05,.05),(0,.92,-4.83),BLACK,.01); s.box((W-.1,.10,.30),(0,.50,-4.90),STEEL,.01); s.sign('plate2',.32,(0,.62,-4.815),yaw=180); s.sign('plate1',.32,(0,.62,3.556)); mirrors(s,1.05,1.72,2.72); big_wheels(s,1.12,(2.52,-3.35),.45)
    s.solid((0,1.88,-1.75),(W,2.72,6.1),surf='metal'); s.solid((0,.95,2.42),(2.10,.86,2.1),surf='metal'); s.solid((0,1.90,2.00),(2.10,1.10,1.30),surf='metal')
def school_bus(s):
    """yellow, with a hood, 10.8 m"""
    W=2.40; y=M('plain','e3a41c',gloss=.45); k=M('plain','1d2023',gloss=.3); g=GLASSD; s.box((W,2.34,9.0),(0,1.74,-.95),y,.14); s.box((W-.50,.10,8.3),(0,2.93,-.95),M('plain','ece8dc'),.04); s.box((2.06,1.06,1.95),(0,1.12,4.35),y,.16); s.box((W-.3,.24,9.6),(0,.52,-.5),k,.02)
    for x in (-1,1):
        for h in (.90,1.34,1.62): s.box((.030,.050,8.75),(x*(W/2+.004),h,-.95),k,.004)
        for i in range(9): s.box((.012,.68,.74),(x*(W/2+.002),2.18,2.38-i*.86),g,.004); s.box((.018,.025,.74),(x*(W/2+.004),2.18,2.38-i*.86),k,0)
        s.box((.014,.50,.62),(x*(W/2+.002),2.24,3.22),g,.004) if x<0 else None; s.box((.05,.10,1.2),(x*1.035,.92,4.35),k,.01)
    s.box((.016,2.06,.86),(W/2+.004,1.62,3.02),k,.004); [s.box((.016,1.80,.34),(W/2+.010,1.66,3.02+q),g,.004) for q in (-.20,.20)]     # the door
    s.box((W-.34,.80,.014),(0,2.20,3.556),g,.004); s.box((.05,.80,.02),(0,2.20,3.562),k,0); s.box((1.60,.30,.06),(0,2.79,3.52),y,.02); block_text(s,'SCHOOL BUS',.20,k,(0,2.79,3.556)); block_text(s,'SCHOOL BUS',.20,k,(0,2.76,-5.456),180); s.box((1.0,.86,.014),(0,1.86,-5.456),g,.004); s.box((1.14,1.9,.010),(0,1.52,-5.453),y.but(tint=y.tint*.88),.003); [s.box((.42,.58,.012),(x*.84,2.10,-5.456),g,.004) for x in (-1,1)]
    for zz,sg in ((3.56,1),(-5.46,-1)): [s.lathe([(0,0),(.085,0),(.08,.03),(0,.05)],(x*.98,2.80,zz),M('plain',cc,gloss=.9,glow=.12),12,pitch=90*sg) for x in (-1,1) for cc in ('b3261e',)]; [s.lathe([(0,0),(.075,0),(.07,.03),(0,.05)],(x*.98,1.12 if sg<0 else 2.62,zz),M('plain','d98a1e',gloss=.9,glow=.1),12,pitch=90*sg) for x in (-1,1)]
    s.box((1.30,.56,.04),(0,1.10,5.325),k,.02); [s.box((1.24,.02,.02),(0,.90+i*.10,5.35),CHROME,.004) for i in range(5)]; [s.lathe([(0,0),(.12,0),(.11,.03),(0,.045)],(x*.84,1.12,5.32),M('plain','eef2f3',gloss=1,glow=.12),14,pitch=90) for x in (-1,1)]; s.box((2.24,.26,.18),(0,.62,5.32),k,.05); s.box((W-.02,.26,.18),(0,.62,-5.46),k,.05); s.sign('plate3',.32,(0,.94,-5.462),yaw=180)
    with s.at(-W/2-.03,1.45,1.95,-90): o=[(.23*math.cos(a),.23*math.sin(a)) for a in np.arange(8)*np.pi/4+np.pi/8]; s.poly(o,.03,M('plain','bf2a24',gloss=.3)); block_text(s,'STOP',.115,M('plain','f6f4ee'),(0,0,.018))
    [s.lathe([(0,0),(.10,0),(.12,.02),(.05,.06),(0,.06)],(x*1.02,1.75,5.05),k,10,pitch=0) for x in (-1,1)]; [s.tube([(x*.98,1.62,4.85),(x*1.02,1.76,5.05)],.012,k,5) for x in (-1,1)]; mirrors(s,1.12,1.98,3.62); big_wheels(s,1.16,(4.20,-3.30),.47)
    s.solid((0,1.68,-.95),(W,2.62,9.0),surf='metal'); s.solid((0,.98,4.40),(2.06,1.34,1.95),surf='metal')
def sheet(s,o,u,v,nu,nv,m,n):
    """a flat patch in small pieces that share their corners, so that the light on it is smooth. o: a corner, u and v: its two sides, n: where it faces"""
    o,u,v=(np.array(k,float) for k in (o,u,v)); P=[o+u*i/nu+v*j/nv for j in range(nv+1) for i in range(nu+1)]; lu,lv=np.linalg.norm(u)/m.m,np.linalg.norm(v)/m.m; f=np.cross(u,v)@np.array(n,float)>0; T=[]
    for j in range(nv):
        for i in range(nu): a=j*(nu+1)+i; b=a+nu+1; T+=[(a,a+1,b+1),(a,b+1,b)] if f else [(a,b+1,a+1),(a,b,b+1)]
    s.tris(P,[n]*len(P),[((j/nv*lv,i/nu*lu) if m.turn else (i/nu*lu,-j/nv*lv)) for j in range(nv+1) for i in range(nu+1)],T,m)
def skin(s,side,at,u0,u1,y0,y1,holes,out,inn,room,th=.06,parts=.85):
    """a wall of sheet metal with holes in it, for a vehicle that people can get into: seen from both sides, and its hit boxes.
    side: 'x', '-x' or '-z', the way it faces; at: how far out its outer face is; holes: (u0,y0,u1,y1), u is z, or x for '-z'"""
    n={'x':(1,0,0),'-x':(-1,0,0),'-z':(0,0,-1)}[side]; P=(lambda u,y,d: (n[0]*(at-d),y,u)) if side!='-z' else (lambda u,y,d: (u,y,-(at-d)))
    def q(c,m,f):
        v=np.array(c,float); s.quad(v if np.cross(v[1]-v[0],v[3]-v[0])@np.array(f,float)>0 else v[::-1],m)
    U=sorted({u0,u1,*[k for h in holes for k in (h[0],h[2])]}); V=sorted({y0,y1,*[k for h in holes for k in (h[1],h[3])]}); hole=lambda u,v: any(a<u<c and b<v<d for a,b,c,d in holes); back=tuple(-k for k in n)
    for v0,v1 in zip(V[:-1],V[1:]):
        run=[]
        for a,b in zip(U[:-1],U[1:]):
            if hole((a+b)/2,(v0+v1)/2): continue
            run=run[:-1]+[(run[-1][0],b)] if run and abs(run[-1][1]-a)<1e-6 else run+[(a,b)]
            k=max(1,round((b-a)/parts)); g=np.linspace(a,b,k+1); [q([P(a_,v0,0),P(b_,v0,0),P(b_,v1,0),P(a_,v1,0)],out,n) for a_,b_ in zip(g[:-1],g[1:])]
            with s.into(room):     # smaller pieces in there, for the light
                o=np.array(P(a,v0,th)); sheet(s,o,np.array(P(b,v0,th))-o,np.array(P(a,v1,th))-o,max(1,round((b-a)/.42)),max(1,round((v1-v0)/.42)),inn,back)
        for a,b in run: m=P((a+b)/2,(v0+v1)/2,th/2); s.solid(m,(th,v1-v0,b-a) if side!='-z' else (b-a,v1-v0,th),surf='metal')
    for a,b,c,d in holes:     # the edges of the holes
        for e,f in ((((a,b),(a,d)),1),(((c,b),(c,d)),-1)): q([P(*e[0],0),P(*e[0],th),P(*e[1],th),P(*e[1],0)],inn,(0,0,f) if side!='-z' else (f,0,0))
        for y,f in ((b,1),(d,-1)): q([P(a,y,0),P(a,y,th),P(c,y,th),P(c,y,0)],inn,(0,f,0))
def camper(s,c='efeadd',c2='4d7a86'):
    """a house on wheels, 7.4 m. People can walk in through the door on the right: a bed, a kitchen and a table, and windows on three sides"""
    W=2.30; b=M('plain',c,gloss=.35); a=M('plain',c2,gloss=.4); k=M('plain','1d2023',gloss=.3); g=GLASSD; h=W/2; FL=.70; TOP=2.95; Z0,Z1=-3.60,1.90; room=s.chunk+'_in' if not s.chunk.endswith('_in') else s.chunk
    inn=M('plain','e6dcc6',gloss=.15); wood=M('wood','a98a62'); dk=M('wood','7d6244'); wl,wh=1.72,2.44
    left=[(-3.22,wl,-2.28,wh),(-1.42,wl,-.38,wh),(.08,wl,1.24,wh)]; right=[(-3.22,wl,-2.28,wh),(-1.58,wl,-.48,wh)]; rear=[(-.10,wl,.90,wh-.04)]; door=(-.06,FL,.90,2.72)
    skin(s,'x',h,Z0,Z1,.66,2.96,right+[door],b,inn,room); skin(s,'-x',h,Z0,Z1,.66,2.96,left,b,inn,room); skin(s,'-z',-Z0,-h,h,.66,2.96,rear,b,inn,room)
    for side,at,H in (('x',h,right),('-x',h,left),('-z',-Z0,rear)):
        for u0,y0,u1,y1 in H:
            u,y,w,t=(u0+u1)/2,(y0+y1)/2,u1-u0,y1-y0
            with s.at(*((at-.03,y,u) if side=='x' else (-at+.03,y,u) if side=='-x' else (u,y,-at+.03)),{'x':90,'-x':-90,'-z':180}[side]):
                s.pane((0,0,0),w,t,2 if w>.95 else 1,1,2,k)
                for q in (-1,1): s.box((.05,t+.08,.10),(q*(w/2+.005),0,0),k,0,faces='xXzZ'); s.box((w+.02,.05,.10),(0,q*(t/2+.005),0),k,0,faces='yYzZ')
    # the roof, with a bend along the sides
    for q in (-1,1):
        P=[(q*h,2.96,Z0),(q*h,2.96,Z1),(q*(h-.10),3.06,Z1),(q*(h-.10),3.06,Z0)]; s.quad(P if q<0 else P[::-1],b)
    for i in range(6): z0,z1=Z0+(Z1-Z0)*i/6,Z0+(Z1-Z0)*(i+1)/6; s.quad([(-h+.10,3.06,z1),(h-.10,3.06,z1),(h-.10,3.06,z0),(-h+.10,3.06,z0)],b)
    s.quad([(h,2.96,Z0),(-h,2.96,Z0),(-h+.10,3.06,Z0),(h-.10,3.06,Z0)],b); s.solid((0,3.02,-.85),(W,.08,Z1-Z0),surf='metal'); s.quad([(-h,.66,Z0),(h,.66,Z0),(h,.66,Z1),(-h,.66,Z1)],k)
    # in front: the bed above the driver, and the cab. Nobody gets in there
    s.poly([(-2.55,2.14),(-3.42,2.28),(-3.42,2.72),(-2.98,3.05),(-1.88,3.05),(-1.88,2.14)][::-1],W-.04,b,(0,0,0),yaw=90); s.box((W-.2,.22,6.6),(0,.52,-.1),k,.02)
    prof=[(1.86,.50),(3.62,.50),(3.70,.86),(3.62,1.16),(3.02,1.32),(2.50,2.16),(1.86,2.16)]; s.poly([(-z,y) for z,y in prof][::-1],2.02,b,(0,0,0),yaw=90); s.quad([(-.88,1.38,2.995),(.88,1.38,2.995),(.84,2.10,2.55),(-.84,2.10,2.55)],g); [s.quad([(x*1.016,1.36,2.86),(x*1.016,1.36,2.02),(x*1.016,2.04,2.02),(x*1.016,2.04,2.46)][::(1 if x>0 else -1)],g) for x in (-1,1)]
    s.quad([(h,.66,Z1),(1.01,.66,Z1),(1.01,2.14,Z1),(h,2.14,Z1)][::-1],b); s.quad([(-h,.66,Z1),(-1.01,.66,Z1),(-1.01,2.14,Z1),(-h,2.14,Z1)],b)
    for x in (-1,1):
        for z0,z1 in (((Z0+.05,-.12),(.96,Z1-.05)) if x>0 else ((Z0+.05,Z1-.05),)): s.box((.014,.26,z1-z0),(x*(h+.001),1.22,(z0+z1)/2),a,.004); s.box((.014,.07,z1-z0),(x*(h+.001),1.44,(z0+z1)/2),a,.004)
        s.box((.014,.10,.90),(x*(h-.018),2.52,2.85),a,.004); s.box((.03,.12,1.0),(x*1.005,.74,2.9),k,.01)
    # the door stands open, flat against the wall, with a step in front of it
    s.box((.045,1.98,.90),(h+.05,1.71,1.40),b.but(tint=b.tint*.90),.01,solid='metal'); s.box((.014,.50,.44),(h+.078,2.22,1.44),g,.004); s.box((.03,.12,.04),(h+.09,1.58,1.76),CHROME,.006); [s.box((.05,.05,.06),(h+.02,y,.93),STEEL,.008) for y in (.95,1.7,2.5)]
    s.box((.40,.05,.86),(h+.20,.335,.42),STEEL,.008,solid=None); [(s.box((.40,.30,.04),(h+.20,.17,.42+q*.40),k,.006),s.box((.34,.05,.05),(h-.04,.40,.42+q*.34),k,.006,yaw=0)) for q in (-1,1)]; s.solid((h+.18,.18,.42),(.40,.36,.88),surf='metal'); [s.box((.08,2.06,.05),(h-.024,1.71,z),k,.006) for z in (-.085,.925)]; s.box((.08,.05,1.06),(h-.024,2.745,.42),k,.006)
    s.tube([(h+.06,2.98,-2.6),(h+.06,2.98,1.5)],.055,a,8); s.box((.95,.26,.80),(0,3.17,-1.4),M('plain','d8d4c8'),.05); s.box((.50,.10,.50),(0,3.10,.6),M('plain','d8d4c8'),.02); [s.tube([(x*.20-.62,.70,-3.66),(x*.20-.62,3.02,-3.66)],.016,CHROME,6) for x in (-1,1)]; [s.tube([(-.82,.95+i*.30,-3.66),(-.42,.95+i*.30,-3.66)],.013,CHROME,6) for i in range(7)]; [s.box((.14,.26,.04),(x*1.0,1.05,-3.61),M('plain','a81f1c',gloss=.9),.02) for x in (-1,1)]
    with s.at(.5,1.30,-3.72,180): s.lathe([(.20,-.07),(.33,-.07),(.36,0),(.33,.07),(.20,.07)],(0,0,0),M('plain','17181a'),18,pitch=90); s.lathe([(0,0),(.20,0)],(0,0,.03),b,16,pitch=90)
    [s.box((.32,.17,.06),(x*.74,.96,3.675),M('plain','eef2f3',gloss=1,glow=.12),.03) for x in (-1,1)]; s.box((1.05,.24,.04),(0,.96,3.685),k,.01); s.box((2.08,.22,.16),(0,.60,3.66),k,.04); s.sign('plate2',.32,(0,.60,3.746)); mirrors(s,1.01,1.62,2.70); big_wheels(s,1.10,(2.78,-1.95),.41,.26)
    s.solid((0,2.60,2.68),(W-.04,.90,1.44),surf='metal'); s.solid((0,.92,2.82),(2.02,.84,1.76),surf='metal'); s.solid((0,1.72,2.29),(2.02,.90,.68),surf='metal'); s.solid((0,.55,-.85),(W,.30,Z1-Z0),surf='wood'); s.solid((0,1.84,1.88),(W-.12,2.28,.10),surf='wood')
    # inside
    with s.into(room):
        x0=h-.06; E=1.83; w_,l_=2*x0,E-Z0-.06; sheet(s,(-x0,FL,E),(w_,0,0),(0,0,-l_),5,13,M('wood','b08c62'),(0,1,0)); sheet(s,(-x0,TOP,Z0+.06),(w_,0,0),(0,0,l_),5,13,M('plain','f1ece0'),(0,-1,0)); sheet(s,(-x0,FL,E),(w_,0,0),(0,TOP-FL,0),5,5,wood,(0,0,-1))
        s.box((.44,.36,1.20),(x0-.22,FL+.18,-1.95),inn,.02,solid="metal"); s.box((.30,.30,.44),(-x0+.15,FL+.15,-2.32),inn,.02)     # above the wheels
        for z in (.55,-1.75): s.lamp((.12,TOP-.012,z),(.34,.34),'fff0d8',3.4)
        s.box((1.10,1.95,.03),(.12,1.80,1.815),M('fabric',c2),.01,faces='xXyYz'); [s.box((.035,1.93,.05),(-.36+i*.135,1.80,1.80),M('fabric',c2).but(tint=M('fabric',c2).tint*(.80 if i%2 else 1.05)),.012,faces='xXz') for i in range(8)]; s.tube([(-.55,2.80,1.79),(.80,2.80,1.79)],.014,CHROME,6)
        # the bed across the back
        s.box((2.16,.36,1.36),(0,FL+.18,-2.85),wood,.01); s.box((2.12,.18,1.34),(0,FL+.44,-2.85),M('fabric','f0ebe0'),.05); s.box((2.14,.07,.92),(0,FL+.535,-2.64),M('fabric',c2),.03); s.box((2.16,.05,.10),(0,FL+.545,-2.20),M('fabric','f3eee4'),.02); [s.box((.62,.13,.36),(x*.52,FL+.58,-3.30),M('fabric',['f7f3ea','e8ddc4'][i]),.05,yaw=x*4) for i,x in enumerate((-1,1))]; s.solid((0,FL+.27,-2.85),(2.18,.54,1.36),surf='soft')
        # fridge, sink and stove
        s.box((.58,1.62,.60),(-x0+.29,FL+.81,-1.80),M('plain','e9e6de',gloss=.4),.02,solid='metal'); s.box((.02,.03,.54),(-x0+.59,FL+1.02,-1.80),k,0); s.box((.03,.34,.03),(-x0+.61,FL+1.24,-1.56),CHROME,.006); s.box((.03,.34,.03),(-x0+.61,FL+.72,-1.56),CHROME,.006)
        s.box((.54,.84,1.10),(-x0+.27,FL+.42,-.93),wood,.01); s.box((.58,.05,1.14),(-x0+.29,FL+.865,-.93),M('plain','d9d3c6',gloss=.4),.008); s.solid((-x0+.28,FL+.445,-.93),(.56,.89,1.12),surf='wood'); [s.box((.02,.60,.34),(-x0+.55,FL+.42,z),dk,.008) for z in (-1.28,-.92,-.56)]; [s.box((.02,.10,.02),(-x0+.565,FL+.62,z+.12),CHROME,.004) for z in (-1.28,-.92,-.56)]
        s.box((.36,.02,.34),(-x0+.27,FL+.882,-1.22),STEEL,.004); s.box((.30,.012,.28),(-x0+.27,FL+.893,-1.22),M('plain','6d7479',gloss=.5),0); s.tube([(-x0+.06,FL+.89,-1.22),(-x0+.06,FL+1.06,-1.22),(-x0+.10,FL+1.10,-1.22),(-x0+.20,FL+1.07,-1.22)],.012,CHROME,7); s.box((.42,.03,.44),(-x0+.27,FL+.895,-.66),k,.006); [s.lathe([(.045,0),(.055,0),(.055,.014),(.045,.014)],(-x0+.18+.18*i,FL+.912,-.76+.20*j),IRON,10) for i in (0,1) for j in (0,1)]
        s.lathe([(0,0),(.075,0),(.085,.10),(.075,.105),(.068,.012),(0,.012)],(-x0+.36,FL+.925,-.56),M('metal','b4b9bb',gloss=.6),12); s.box((.16,.02,.03),(-x0+.52,FL+1.0,-.50),k,.006,yaw=-30)
        s.box((.24,.03,1.75),(-x0+.12,2.58,-1.25),wood,.006); [s.box((.05,.05,.03),(-x0+.05,2.545,z),k,.004) for z in (-2.0,-.5)]; [s.box((.13,q,.10),(-x0+.12,2.595+q/2,-2.0+i*.21),M('plain',col),.01) for i,(q,col) in enumerate(((.20,'c9402f'),(.15,'e3a52c'),(.24,'3f6f8f'),(.17,'efe7d8'),(.22,'5a7a5a'),(.13,'b9543c'),(.20,'d8cdb8')))]
        # the table with two benches
        for z,sg in ((-.10,1),(1.50,-1)): s.box((.84,.36,.44),(-x0+.42,FL+.18,z),wood,.01); s.box((.84,.11,.46),(-x0+.42,FL+.415,z),M('fabric',c2),.04); s.box((.84,.44,.10),(-x0+.42,FL+.70,z-sg*.20),M('fabric',c2),.04); s.solid((-x0+.42,FL+.235,z),(.84,.47,.46),surf='soft'); s.solid((-x0+.42,FL+.70,z-sg*.20),(.84,.46,.10),surf='soft')
        s.box((.78,.04,.60),(-x0+.39,FL+.72,.70),M('plain','d9d3c6',gloss=.4),.01); s.cyl(.035,.70,(-x0+.46,FL,.70),STEEL,8); s.solid((-x0+.39,FL+.72,.70),(.78,.04,.60),surf='wood'); s.solid((-x0+.39,FL+.36,.70),(.70,.68,.52),layer=4)
        s.lathe([(0,0),(.035,0),(.04,.09),(.035,.09),(.03,.008),(0,.008)],(-x0+.55,FL+.74,.58),M('plain','c9402f',gloss=.4),10); s.box((.21,.012,.15),(-x0+.32,FL+.747,.84),M('plain','f3eee2'),0,yaw=14)
        s.box((.05,.10,.26),(x0-.03,2.62,-1.02),M('plain','f6f1e2',glow=.10),.02); s.box((.62,.02,1.0),(.35,FL+.012,.42),M('fabric','8a5a46'),.004)
        s.box((.03,.40,.30),(x0-.02,2.05,-.27),M('wood','8a6a4a'),.004); s.box((.01,.34,.24),(x0-.04,2.05,-.27),M('plain','cfd9c4'),0)
