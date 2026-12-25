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
