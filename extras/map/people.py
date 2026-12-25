"""The four players, dressed. Bodies start from MakeHuman's CC0 base mesh; clothes, hats, faces and paint are made here.
Output: one mesh per class with 21 simple bones, facing -z, feet at 0."""
import numpy as np, json, math, sys, cv2
from scipy.spatial import cKDTree
import bpy, mathutils
from mathutils.bvhtree import BVHTree
D='/home/claude/makehumancommunity/makehuman/makehuman/data/'
BONES=['hips','spine','chest','neck','head','clav_l','arm_l','fore_l','hand_l','clav_r','arm_r','fore_r','hand_r','thigh_l','shin_l','foot_l','toe_l','thigh_r','shin_r','foot_r','toe_r']
PARENT=[-1,0,1,2,3,2,5,6,7,2,9,10,11,0,13,14,15,0,17,18,19]
V0=[];F={};g=None
for l in open(D+'3dobjs/base.obj'):
    if l.startswith('v '): V0.append([float(q) for q in l.split()[1:4]])
    elif l.startswith('g '): g=l.split()[1]
    elif l.startswith('f '): F.setdefault(g,[]).append([int(q.split('/')[0])-1 for q in l.split()[1:]])
V0=np.array(V0); RIG=json.load(open(D+'rigs/default.mhskel')); WT=json.load(open(D+'rigs/default_weights.mhw'))['weights']
def reduced(b):
    s='_l' if b.endswith('.L') else ('_r' if b.endswith('.R') else ''); n=b.split('.')[0]
    if n in('root','pelvis','spine05'): return 'hips'
    if n in('spine04','spine03'): return 'spine'
    if n in('spine02','spine01','breast'): return 'chest'
    if n.startswith('neck'): return 'neck'
    if n in('clavicle','shoulder01'): return 'clav'+s
    if n.startswith('upperarm'): return 'arm'+s
    if n.startswith('lowerarm'): return 'fore'+s
    if n.startswith(('wrist','metacarpal','finger')): return 'hand'+s
    if n.startswith('upperleg'): return 'thigh'+s
    if n.startswith('lowerleg'): return 'shin'+s
    if n=='foot': return 'foot'+s
    if n.startswith('toe'): return 'toe'+s
    return 'head'
W0=np.zeros((len(V0),21),np.float32)
for b,v in WT.items():
    k=BONES.index(reduced(b)); a=np.array(v); W0[a[:,0].astype(int),k]+=a[:,1]
NB=13380; _sum=np.maximum(W0[:NB].sum(1,keepdims=True),1e-6); W0[:NB]/=_sum
# the fingers, thumb first: 15 joints for the left hand, then 15 for the right
FING=[f'finger{k}-{j}.{S}' for S in 'LR' for k in range(1,6) for j in (1,2,3)]
FBONES=[f'{["thumb","index","middle","ring","little"][k-1]}{j}_{s}' for s in 'lr' for k in range(1,6) for j in (1,2,3)]
FPARENT=[(8 if S==0 else 12) if j==0 else 21+S*15+k*3+j-1 for S in (0,1) for k in range(5) for j in range(3)]
WF0=np.zeros((len(V0),30),np.float32)
for i,b in enumerate(FING): a=np.array(WT[b]); WF0[a[:,0].astype(int),i]+=a[:,1]
WF0[:NB]/=_sum
def target(p):
    o=np.zeros_like(V0)
    for l in open(D+'targets/'+p+'.target'):
        q=l.split()
        if len(q)==4 and q[0][0]!='#': o[int(q[0])]=[float(x) for x in q[1:]]
    return o
_tc={}
def T(p):
    if p not in _tc: _tc[p]=target(p)
    return _tc[p]
def body(mu,we,extra=(),age=0.0):
    """mu, we from -1 (thin) to 1"""
    v=V0.copy()
    AG=[(g,k) for g,k in (('young',1-age),('old',age)) if k>0]
    for g_,k in AG:
        for e in ('african','asian','caucasian'): v+=T(f'macrodetails/{e}-male-{g_}')*k/3
    A=lambda q:{'min':max(-q,0),'average':1-abs(q),'max':max(q,0)}
    for a,x in A(mu).items():
        for b,y in A(we).items():
            if x*y>0:
                for g_,k in AG: v+=T(f'macrodetails/universal-male-{g_}-{a}muscle-{b}weight')*x*y*k
    for p,x in extra: v+=T(p)*x
    return v
def joint(v,n): return v[RIG['joints'][n]].mean(0)
def bone(v,b): r=RIG['bones'][b]; return joint(v,r['head']),joint(v,r['tail'])
def axis_rot(a,t): a=a/np.linalg.norm(a); K=np.array([[0,-a[2],a[1]],[a[2],0,-a[0]],[-a[1],a[0],0]]); return np.eye(3)+math.sin(t)*K+(1-math.cos(t))*K@K
def pose_hand(v,side,curl,thumb):
    """curl = per finger (index..little) three joint angles in degrees"""
    S='.'+side; ax=np.zeros(3)
    for k in (2,3,4,5): d=[bone(v,f'finger{k}-{j}{S}') for j in (1,2,3)]; e=[b-a for a,b in d]; ax+=np.cross(e[0],e[1])/np.linalg.norm(e[0])/np.linalg.norm(e[1])+np.cross(e[1],e[2])/np.linalg.norm(e[1])/np.linalg.norm(e[2])
    ax/=np.linalg.norm(ax); acc=np.zeros((len(v),3)); tot=np.zeros(len(v))
    for k in (1,2,3,4,5):
        G=np.eye(3); t=np.zeros(3); e0=bone(v,f'finger{k}-1{S}'); e1=bone(v,f'finger{k}-2{S}'); kn=np.cross(e0[1]-e0[0],e1[1]-e1[0]); 
        for j in (1,2,3):
            h,_=bone(v,f'finger{k}-{j}{S}')
            if k==1: a,q=thumb[j-1]; R=axis_rot(np.asarray(a(v,S,ax,kn)),math.radians(q))
            else: R=axis_rot(ax,math.radians(curl[k-2][j-1]))
            t=G@(h-R@h)+t; G=G@R; w=np.array(WT[f'finger{k}-{j}{S}']); i=w[:,0].astype(int); acc[i]+=w[:,1:2]*(v[i]@G.T+t); tot[i]+=w[:,1]
    m=tot>0; tw=np.clip(tot[m],0,1)[:,None]; o=v.copy(); o[m]=acc[m]+v[m]*(1-tw) if True else v[m]; return o
FIST=[(28,38,20),(62,72,40),(64,74,42),(66,74,44)]; CUP=[(44,52,30),(48,56,32),(50,58,34),(52,58,34)]
TH=[(lambda v,S,ax,kn:ax*-1.0,-10),(lambda v,S,ax,kn:kn,22),(lambda v,S,ax,kn:kn,26)]; TH2=[(lambda v,S,ax,kn:ax*-1.0,6),(lambda v,S,ax,kn:kn,10),(lambda v,S,ax,kn:kn,14)]
def frame(v,H,head=1.07,hands=1.10,feet=1.06):
    """to meters, feet on the floor, facing -z, slightly larger head, hands and feet"""
    v=v/10; v=v*np.array([-1,1,-1]); y0=v[F_BODY.reshape(-1)][:,1].min(); v[:,1]-=y0; v*=H/v[:NB,1].max(); J={}
    for i,b in enumerate(BONES):
        s={'l':'.L','r':'.R'}.get(b[-1],'') if '_' in b else ''; n=b.split('_')[0]; q={'hips':'spine05','spine':'spine04','chest':'spine02','neck':'neck01','head':'head','clav':'clavicle','arm':'upperarm01','fore':'lowerarm01','hand':'wrist','thigh':'upperleg01','shin':'lowerleg01','foot':'foot','toe':'toe1-1'}[n]+s; J[b]=joint(v,RIG['bones'][q]['head'])
    for bs,k in ((('head',),head),(('hand_l',),hands),(('hand_r',),hands),(('foot_l','toe_l'),feet),(('foot_r','toe_r'),feet)):
        c=J[bs[0]].copy(); 
        if bs[0].startswith('foot'): c[1]=0
        w=FULLW[:,[BONES.index(b) for b in bs]].sum(1)[:,None]; v=v+(v-c)*(k-1)*w
    return v,np.array([J[b] for b in BONES]+[joint(v,RIG['bones'][q]['head']) for q in FING])
F_BODY=np.array([q for q in F['body'] if len(q)==4]); TI=np.unique(np.array(F['helper-tights'])); FULLW=W0.copy()
d,i=cKDTree(V0[:NB]).query(V0[NB:],k=6); w=1/(d+.01)**2; w/=w.sum(1,keepdims=True); FULLW[NB:]=(W0[:NB][i]*w[...,None]).sum(1); FULLW/=np.maximum(FULLW.sum(1,keepdims=True),1e-6)
def sub(v,faces,w=None):
    f=np.asarray(faces); u,inv=np.unique(f,return_inverse=True); return v[u].copy(),inv.reshape(f.shape),(FULLW if w is None else w)[u].copy()
def normals(p,f):
    n=np.zeros_like(p); q=p[f]; c=np.cross(q[:,2]-q[:,0],q[:,3]-q[:,1]) if f.shape[1]==4 else np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]); [np.add.at(n,f[:,k],c) for k in range(f.shape[1])]; return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
def edges(f): k=f.shape[1]; e=np.concatenate([f[:,[a,(a+1)%k]] for a in range(k)]); return e
def smooth(p,f,it,lam=.5,hold=None):
    e=edges(f); e=np.unique(np.sort(e,1),axis=0); c=np.bincount(e.reshape(-1),minlength=len(p))[:,None]
    for t in range(it):
        s=np.zeros_like(p); np.add.at(s,e[:,0],p[e[:,1]]); np.add.at(s,e[:,1],p[e[:,0]]); a=s/np.maximum(c,1); L=lam if hold is None else lam*(1-hold)[:,None]; p=p+(a-p)*L
    return p
def rim(p,f,w,depth=.018,inward=.6):
    """turns open edges of cloth inside, so it looks thick"""
    e=edges(f); key={tuple(sorted(q)):0 for q in map(tuple,e)}; 
    for q in map(tuple,e): key[tuple(sorted(q))]+=1
    b=[q for q in map(tuple,e) if key[tuple(sorted(q))]==1]; 
    if not b: return p,f,w,np.zeros(len(p),bool)
    n=normals(p,f); u=np.unique(np.array(b)); m={a:len(p)+i for i,a in enumerate(u)}; nb={a:[] for a in u}
    for a,c in b: nb[a].append(c); nb[c].append(a)
    q=[]
    for a in u:
        adj=p[[c for r in f[(f==a).any(1)] for c in r]].mean(0); q.append(p[a]-n[a]*depth*inward*1.6+(adj-p[a])*.55)
    bd=np.zeros(len(p)+len(u),bool); bd[u]=True; bd[len(p):]=True
    return np.concatenate([p,np.array(q)]),np.concatenate([f,np.array([(c,a,m[a],m[c]) for a,c in b])]),np.concatenate([w,w[u]]),bd
def decimate(p,f,ratio):
    me=bpy.data.meshes.new('d'); me.from_pydata([tuple(q) for q in p],[],[tuple(int(a) for a in q) for q in f]); o=bpy.data.objects.new('d',me); bpy.context.scene.collection.objects.link(o); m=o.modifiers.new('d','DECIMATE'); m.ratio=ratio; r=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); r.calc_loop_triangles(); P=np.array([q.co[:] for q in r.vertices]); T_=np.array([t.vertices[:] for t in r.loop_triangles]); bpy.data.objects.remove(o); return P,T_
def tri(f): f=np.asarray(f); return np.concatenate([f[:,[0,1,2]],f[:,[0,2,3]]]) if f.shape[1]==4 else f
def reweight(P,p,w): d,i=cKDTree(p).query(P,k=4); k=1/(d+1e-4)**2; k/=k.sum(1,keepdims=True); return (w[i]*k[...,None]).sum(1)
# ------------------------------------------------------------------ a dressed person is a list of parts
class Person:
    def __init__(s,name): s.name=name; s.parts=[]
    def add(s,p,f,w,col,kind=0.0,uv=None,sharp=None,n=None,fw=None):
        """kind: 0 paint as given, .5 skin, 1 team color. uv: 'front/back' body projection by default"""
        f=tri(f); s.parts.append(dict(p=np.asarray(p,float),f=f,w=w,col=np.broadcast_to(np.asarray(col,float),(len(p),3)).copy(),kind=np.broadcast_to(np.asarray(kind,float),(len(p),)).copy(),uv=uv,n=normals(p,f) if n is None else n,fw=fw))
    def rigid(s,build,b):
        """things made with the city kit, stuck to one bone"""
        import kit; q=kit.Scene(); q.solid_on=False; build(q)
        for k,bk in q.chunks['main'].items(): P=np.concatenate(bk.p); N=np.concatenate(bk.n); t=np.concatenate(bk.idx); c=np.concatenate(bk.tint); w=np.zeros((len(P),21)); w[:,BONES.index(b)]=1; s.add(P.astype(float),t,w,np.clip(np.where(c<=.0031308,c*12.92,1.055*np.clip(c,1e-6,1)**(1/2.4)-.055),0,1),np.where(np.concatenate(bk.data)[:,2]>.9,1.0,0.0),'white',n=N.astype(float))
    def finish(s,J,atlas):
        """shade creases, make UVs, stack everything"""
        P=np.concatenate([q['p'] for q in s.parts]); N=np.concatenate([q['n'] for q in s.parts]); off=np.cumsum([0]+[len(q['p']) for q in s.parts]); T_=np.concatenate([q['f']+o for q,o in zip(s.parts,off)]); bv=BVHTree.FromPolygons([tuple(q) for q in P],[tuple(int(a) for a in q) for q in T_]); r=np.random.default_rng(0); k=40; dirs=r.normal(size=(k,3)); dirs/=np.linalg.norm(dirs,axis=1,keepdims=True); ao=np.ones(len(P))
        for i in range(len(P)):
            n=N[i]; h=0; o=mathutils.Vector(P[i]+n*.006)
            for d in dirs:
                d=d if d@n>0 else -d; d=d+n*.35; hit=bv.ray_cast(o,mathutils.Vector(d),.32)
                if hit[0] is not None: h+=1-(hit[3]/.32)**.7
            ao[i]=1-.78*h/k
        C=np.concatenate([q['col'] for q in s.parts]); K=np.concatenate([q['kind'] for q in s.parts]); W=np.concatenate([q['w'] for q in s.parts]); UV=np.zeros((len(P),2))
        for q,o in zip(s.parts,off):
            p,n=q['p'],q['n']; m=slice(o,o+len(p)); u=q['uv']
            if u=='white': UV[m]=(.985,.985)
            elif u=='face': hx=J[4]; fr=n[:,2]<.25; UV[m,0]=np.where(fr,.5+.25*(.5-(p[:,0]-hx[0])/.34),.985); UV[m,1]=np.where(fr,.5*(1-(p[:,1]-(hx[1]-.10))/.34),.985)
            elif u=='eye': UV[m]=q['euv']
            else: fr=n[:,2]<0; UV[m,0]=np.where(fr,.25*(.5-p[:,0]/1.0),.25+.25*(.5+p[:,0]/1.0)); UV[m,1]=1-p[:,1]/2.0
        W=np.concatenate([W,np.zeros((len(P),30))],1)
        for q,o in zip(s.parts,off):   # what belongs to a finger is taken off the hand
            if q['fw'] is not None: m=slice(o,o+len(q['p'])); W[m,21:]=q['fw']; W[m,8]=np.maximum(W[m,8]-q['fw'][:,:15].sum(1),0); W[m,12]=np.maximum(W[m,12]-q['fw'][:,15:].sum(1),0)
        i=np.argsort(-W,1)[:,:4]; w=np.take_along_axis(W,i,1); w/=np.maximum(w.sum(1,keepdims=True),1e-6)
        out=dict(P=P,N=N,UV=UV,C=C*(ao[:,None]**.9),K=K,I=i,W=w,T=T_,J=J); write(s.name,out); cv2.imwrite('/home/claude/art/out/person_%s.png'%s.name,atlas[...,[2,1,0,3]]); print(s.name,'corners',len(P),'triangles',len(T_),'height %.2f'%P[:,1].max()); return out
def dom(w,f): return w[f].sum(1).argmax(1)
B=lambda *n:[BONES.index(q) for q in n]
def cloth(v,keep,off,it,depth=.016,w=None):
    """garment from the loose body suit: keep(center, main bone) picks faces, off(points, weights) = distance from the body"""
    f=np.array(F['helper-tights']); c=v[f].mean(1); k=dom(FULLW,f); f=f[keep(c,k)]; p,f,w=sub(v,f); n=normals(p,f); p=p+n*np.asarray(off(p,w)).reshape(-1,1); p=smooth(p,f,it); return rim(p,f,w,depth)
def head_part(v,ratio,keep=None):
    f=F_BODY; k=dom(FULLW,f); f=f[np.isin(k,B('head','neck'))]; p,f,w=sub(v,f); P,t=decimate(p,f,ratio); return P,t,reweight(P,p,w)
def hand_part(v,side,ratio):
    f=F_BODY; k=dom(FULLW,f); f=f[np.isin(k,B('hand_'+side))|((np.isin(k,B('fore_'+side)))&(FULLW[f].mean(1)[:,B('hand_'+side)[0]]>.02))]; u=np.unique(f); p,f,w=sub(v,f); P,t=(p,tri(f)) if ratio>=1 else decimate(p,f,ratio); return P,t,reweight(P,p,w),reweight(P,p,WF0[u])
# ------------------------------------------------------------------ paint: 2048x1024 sheet. body front | body back | face | spare
class Atlas:
    def __init__(s,seed=0):
        s.a=np.zeros((1024,2048,4),np.float32); s.a[...,:3]=1; s.a[...,3]=1; r=np.random.default_rng(seed); n=lambda q:cv2.GaussianBlur(r.normal(size=(1024,2048)).astype(np.float32),(0,0),q); k=n(.7); k/=k.std(); m=n(9); m/=m.std(); f=n(26); f/=f.std(); s.a[:,:1024,:3]*=(1+.035*k+.030*m+.03*f)[:,:1024,None]
        y=np.arange(1024)[:,None]; s.a[:,:1024,:3]*=(1+.02*np.sin(y*np.pi/1.5))[...,None]
    def xy(s,x,y,back=False): return (int(round(((.25+.25*(.5+x)) if back else .25*(.5-x))*2048)),int(round((1-y/2.0)*1024)))
    def line(s,pts,back=False,c=.55,w=1,both=True):
        for b in ((False,True) if both=='fb' else (back,)): q=np.array([s.xy(x,y,b) for x,y in pts],np.int32); l=np.zeros((1024,2048),np.float32); cv2.polylines(l,[q],False,1.0,w,cv2.LINE_AA); s.a[...,:3]*=(1-(1-c)*l)[...,None]
    def fill(s,pts,col,tint=0.0,back=False,blur=0):
        q=np.array([s.xy(x,y,back) for x,y in pts],np.int32); l=np.zeros((1024,2048),np.float32); cv2.fillPoly(l,[q],1.0,cv2.LINE_AA); l=cv2.GaussianBlur(l,(0,0),blur) if blur else l; s.a[...,:3]=s.a[...,:3]*(1-l[...,None])+np.array(col)*s.a[...,:3]*l[...,None]; s.a[...,3]=s.a[...,3]*(1-l)+tint*l
    def text(s,t,x,y,h,font,col=(1,1,1),tint=0.0,back=False):
        from PIL import Image,ImageDraw,ImageFont
        im=Image.new('L',(2048,1024),0); ft=ImageFont.truetype('/home/claude/art/fonts/'+font+'.ttf',int(h*512)); ImageDraw.Draw(im).text(s.xy(x,y,back),t,font=ft,fill=255,anchor='mm'); l=np.asarray(im).astype(np.float32)/255; s.a[...,:3]=s.a[...,:3]*(1-l[...,None])+np.array(col)*l[...,None]; s.a[...,3]=s.a[...,3]*(1-l)+tint*l
    def face(s,J,eyes,mouth,brow,beard=0.0,lip=(.80,.52,.48),hairc=(.2,.14,.1),old=False):
        """painted in the front view of the head; 1506 pixels per meter"""
        hx=J[4]; X=lambda x:1024+512*(.5-(x-hx[0])/.34); Yy=lambda y:512*(1-(y-(hx[1]-.10))/.34); K=512/.34; A=s.a[:512,1024:1536]; yy,xx=np.mgrid[0:512,0:512].astype(np.float32)
        r=np.random.default_rng(3); n=cv2.GaussianBlur(r.normal(size=(512,512)).astype(np.float32),(0,0),1.2); n/=n.std(); A[...,:3]=1+.012*n[...,None]
        def blob(cx,cy,rx,ry,c,a): d=np.exp(-(((xx-(cx-1024))/rx)**2+((yy-cy)/ry)**2)); A[...,:3]*=1-(1-np.array(c))*(a*d)[...,None]
        for e in eyes: x,y=X(e[0]),Yy(e[1]); sg=1 if e[0]<hx[0] else -1; blob(x+sg*.030*K,y+.036*K,.022*K,.016*K,(.95,.70,.64),.30); blob(x,y,.019*K,.0135*K,(.66,.50,.46),.75)
        blob(X(hx[0]),Yy(eyes[0][1]-.040),.014*K,.010*K,(.94,.72,.66),.35)
        def stroke(pts,w,c,a=1.0): q=np.array([(X(x)-1024,Yy(y)) for x,y in pts]); l=np.zeros((512,512),np.float32); cv2.polylines(l,[(q*8).astype(np.int32)],False,1.0,max(1,int(w*K)),cv2.LINE_AA,3); l=cv2.GaussianBlur(l,(0,0),.9)*a; A[...,:3]=A[...,:3]*(1-l[...,None])+np.array(c)*l[...,None]
        for e in eyes:
            sg=1 if e[0]<hx[0] else -1  # sg points away from the nose
            bx=[-.0205,-.008,.004,.012,.021,.0275]; by=[.0165,.0205,.0232,.0238,.0205,.0140]; bw=np.array([.0062,.0082,.0076,.0066,.0046,.0014])*brow[1]/.0068
            up=[(e[0]+sg*q,e[1]+y+w/2) for q,y,w in zip(bx,by,bw)]; dn=[(e[0]+sg*q,e[1]+y-w/2) for q,y,w in zip(bx,by,bw)]; q=np.array([(X(x)-1024,Yy(y)) for x,y in up+dn[::-1]]); l=np.zeros((512,512),np.float32); cv2.fillPoly(l,[(q*8).astype(np.int32)],1.0,cv2.LINE_AA,3); l=np.clip(cv2.GaussianBlur(l,(0,0),1.6)*(1+.07*n),0,1)*.86; A[...,:3]=A[...,:3]*(1-l[...,None])+np.array(brow[0])*l[...,None]
            stroke([(e[0]+sg*(.0155-.033*t),e[1]+.0015+.0085*math.sin(math.pi*t)) for t in np.linspace(0,1,9)],.0022,(.12,.08,.07),.9)
        m=mouth; 
        for t0,c,wd in ((.0030,lip,.0050),(-.0062,tuple(q*1.03 for q in lip),.0078)): stroke([(hx[0]+(.0235 if t0>0 else .017)*q,m+t0*(1-.55*q*q)) for q in np.linspace(-1,1,9)],wd,c,.50)
        stroke([(hx[0]+.0245*q,m+.0004*q*q) for q in np.linspace(-1,1,9)],.0019,(.34,.17,.15),.8)
        if old: # lines that come with the years
            C=(.60,.40,.34); ey=eyes[0][1]; h0=hx[0]
            for k,y in enumerate((.050,.059,.068)): stroke([(h0+.034*q,ey+y-.0022*q*q+.0008*math.sin(q*5+k)) for q in np.linspace(-1,1,13)],.0016,C,.42)
            for sg in (-1,1):
                stroke([(h0+sg*q,y) for q,y in ((.0165,ey-.034),(.0235,ey-.043),(.0295,m+.008),(.0315,m-.004))],.0021,C,.60)
                stroke([(h0+sg*.0275,m-.006),(h0+sg*.0290,m-.020)],.0016,C,.42); stroke([(h0+sg*.0055,ey+.024),(h0+sg*.0065,ey+.036)],.0015,C,.45)
            for e in eyes:
                sg=1 if e[0]<h0 else -1
                stroke([(e[0]+sg*q,e[1]-.0125-.004*math.sin(math.pi*(q+.014)/.030)) for q in np.linspace(-.014,.016,7)],.0022,C,.50)
                for a,b in ((.007,.0050),(.001,.0005),(-.005,-.0060)): stroke([(e[0]+sg*.0215,e[1]+a*.7),(e[0]+sg*.0330,e[1]+a+b)],.0013,C,.48)
        if beard>0: d=ss(Yy(m+.012),Yy(m-.012),yy)*.9+np.exp(-((yy-Yy(m+.0145))/(.0045*K))**2)*(np.abs(xx+1024-X(hx[0]))<.026*K); mk=np.clip(d,0,1)*beard*(.75+.25*n*.5); mk*=1-np.exp(-(((xx+1024-X(hx[0]))/(.027*K))**2+((yy-Yy(m-.002))/(.0085*K))**2)**2)*.95; A[...,:3]=A[...,:3]*(1-np.clip(mk,0,1)[...,None])+np.array(hairc)*np.clip(mk,0,1)[...,None]
        A[...,3]=1; s.a[960:1024,1960:2048]=1
    def img(s): return (np.clip(s.a,0,1)*255+.5).astype(np.uint8)
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def eye_parts(per,v,J,iris):
    out=[]
    for k in ('helper-l-eye','helper-r-eye'):
        p,f,w=sub(v,[q for q in F[k] if len(q)==4]); c=p.mean(0); r=np.linalg.norm(p-c,axis=1).max(); w[:]=0; w[:,4]=1; per.add(p+np.array([0,0,-.0004]),f,w,(1,1,1),0,'eye'); d=(p-c)/r; q=per.parts[-1]; q['euv']=np.stack([.80+d[:,0]*.055,.12-d[:,1]*.11],1); q['euv'][d[:,2]>.2]=(.80+.05,.12); out.append(c)
    return out
def eye_paint(at,iris):
    yy,xx=np.mgrid[0:1024,0:2048].astype(np.float32); d=np.hypot((xx-.80*2048)/(.055*2048),(yy-.12*1024)/(.11*1024)); m=d<1.35; a=at.a; col=np.full(a.shape[:2]+(3,),.93,np.float32); col=col*(1-ss(.35,1.0,d)*.22)[...,None]; ir=np.array(iris)*(1.15-.6*ss(.10,.40,d))[...,None]; col=np.where((d<.44)[...,None],ir,col); col=np.where((d<.20)[...,None],.03,col); col*=(1-.75*np.exp(-((d-.44)/.035)**2))[...,None]; hl=np.hypot((xx-.8*2048)/(.055*2048)+.14,(yy-.12*1024)/(.11*1024)+.17)<.085; col[hl]=1; a[m,:3]=col[m]; a[m,3]=1

def write(name,o):
    """plain numbers for Godot. clockwise triangles, paint + kind in one color"""
    C=np.concatenate([np.clip(o['C'],0,1),o['K'][:,None]],1); b=b''; m={}
    for k,a in (('P',o['P'].astype(np.float32)),('N',o['N'].astype(np.float32)),('UV',o['UV'].astype(np.float32)),('C',(C*255+.5).astype(np.uint8)),('I',o['I'].astype(np.int32)),('W',o['W'].astype(np.float32)),('T',o['T'][:,[0,2,1]].astype(np.int32))): m[k]=[len(b),a.nbytes]; b+=a.tobytes()
    open('/home/claude/art/out/person_%s.bin'%name,'wb').write(b); m['J']=o['J'].tolist(); m['bones']=BONES+FBONES; m['parent']=PARENT+FPARENT; json.dump(m,open('/home/claude/art/out/person_%s.json'%name,'w'))
def hand_frame(v0,J,side):
    """where a stick would sit in the closed hand: middle, direction index->little finger, direction wrist->knuckles, and how thick it could be"""
    S='.'+side; hd=lambda f,j,e='head':joint(v0,RIG['bones'][f'finger{f}-{j}{S}'][e]); k=[hd(q,1) for q in (2,5)]; w=J[BONES.index('hand_'+('l' if side=='L' else 'r'))]; a=k[1]-k[0]; a/=np.linalg.norm(a); d=(k[0]+k[1])/2-w; d-=a*(d@a); d/=np.linalg.norm(d); n=np.cross(a,d)
    pts=np.array([q for f in (3,4) for q in (hd(f,1),hd(f,2),hd(f,3),hd(f,3,'tail'),hd(f,1)*.62+w*.38)]); x,y=pts@d,pts@n; M_=np.stack([2*x,2*y,np.ones(len(x))],1); c=np.linalg.lstsq(M_,x*x+y*y,rcond=None)[0]; r=math.sqrt(c[2]+c[0]**2+c[1]**2); z=np.mean([hd(f,1)@a for f in (3,4)]); mid=d*c[0]+n*c[1]+a*z
    print('hand',side,'hole radius %.3f'%(r-.009)); return dict(mid=mid.tolist(),a=a.tolist(),d=d.tolist())
