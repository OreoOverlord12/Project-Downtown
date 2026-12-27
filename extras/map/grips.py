"""Works out how every hand holds every gun: where the wrist goes and how far each finger bends,
so the skin touches the gun without sinking into it.   python3 grips.py [names]  -> out/holds.json"""
import numpy as np, json, math, sys, os, hashlib, subprocess
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation as Rn
OUT='/home/claude/art/out/'; TMP='/home/claude/art/grip/'
unit=lambda v:np.asarray(v,float)/np.linalg.norm(v)
# ---------------------------------------------------------------- guns
def gun(*names):
    import things, arsenal
    from kit import Scene
    P=[];T=[];k=0
    for n in names:
        s=Scene(); s.solid_on=False; getattr(arsenal if hasattr(arsenal,n) and not hasattr(things,n) else things,n)(s)
        for b in s.chunks['main'].values(): p=np.concatenate(b.p).astype(float); nn=np.concatenate(b.n).astype(float); t=np.concatenate(b.idx); g=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]); w=(g*nn[t].sum(1)).sum(1)<0; t=t.copy(); t[w]=t[w][:,[0,2,1]]; P.append(p); T.append(t+k); k+=len(p)
    return np.concatenate(P),np.concatenate(T)
class Field:
    """distance to a shape near one spot"""
    def __init__(s,P,T,mid,half=(.105,.105,.125),h=.003):
        q=P[T].astype(np.float32); s.o=np.asarray(mid,float)-half; s.h=h; s.n=[int(2*x/h)+1 for x in half]
        head=np.array([len(q),*s.n],np.int32).tobytes()+np.array([*s.o,h],np.float32).tobytes(); raw=head+q.tobytes(); key=TMP+'cache_'+hashlib.md5(raw).hexdigest()[:16]
        if not os.path.exists(key): t=TMP+'in%d.bin'%os.getpid(); open(t,'wb').write(raw); subprocess.run([TMP+'sdf',t,key+'_'],check=True); os.replace(key+'_',key); os.remove(t)
        s.g=np.fromfile(key,np.float32).reshape(s.n[2],s.n[1],s.n[0]).astype(float)
    def __call__(s,p):
        q=(p-s.o)/s.h; m=np.array(s.n)-1.001; out=np.linalg.norm(np.maximum(np.maximum(-q,q-m),0),axis=1)*s.h; q=np.clip(q,0,m); i=q.astype(int); f=q-i; x,y,z=i.T; a,b,c=f.T; g=s.g
        v=((g[z,y,x]*(1-a)+g[z,y,x+1]*a)*(1-b)+(g[z,y+1,x]*(1-a)+g[z,y+1,x+1]*a)*b)*(1-c)+((g[z+1,y,x]*(1-a)+g[z+1,y,x+1]*a)*(1-b)+(g[z+1,y+1,x]*(1-a)+g[z+1,y+1,x+1]*a)*b)*c
        return v+out
# ---------------------------------------------------------------- hands
class Hand:
    def __init__(s,name,side):
        d=np.load(OUT+f'hand_{name}_{side}.npz'); s.name,s.side=name,side; s.P,s.T,s.J=d['P'].astype(float),d['T'],d['J'].astype(float); W=d['W'].astype(float); s.W=np.concatenate([np.clip(1-W.sum(1,keepdims=True),0,1),W],1); J=s.J
        # keep four weights, like the game
        i=np.argsort(-s.W,1)[:,4:]; np.put_along_axis(s.W,i,0,1); s.W/=s.W.sum(1,keepdims=True)
        k=lambda f,j:1+(f-1)*3+j-1; s.k=k; s.parent=[-1]+[0 if j==0 else 1+f*3+j-1 for f in range(5) for j in range(3)]
        dom=s.W.argmax(1); s.dom=dom; tip={f:s.P[dom==k(f,3)] for f in range(1,6)}; s.tail={}
        for f in range(1,6): d_=unit(J[k(f,3)]-J[k(f,2)]); q=(tip[f]-J[k(f,3)])@d_; s.tail[f]=J[k(f,3)]+d_*q.max()*.96
        ax=np.zeros(3)
        for f in (2,3,4,5): e=[J[k(f,2)]-J[k(f,1)],J[k(f,3)]-J[k(f,2)],s.tail[f]-J[k(f,3)]]; e=[unit(q) for q in e]; ax+=np.cross(e[0],e[1])+np.cross(e[1],e[2])
        a=J[k(5,1)]-J[k(2,1)]; a=unit(a); ax=unit(ax); ax=unit(ax*.35+a*np.sign(ax@a)*.65)   # bends around the line of the knuckles
        s.across=a; mid=(J[k(2,1)]+J[k(5,1)]+J[k(3,1)]+J[k(4,1)])/4; D=mid-J[0]; D=unit(D-a*(D@a)); s.D=D; n=np.cross(ax,D); n=unit(n-a*(n@a)-D*(n@D)); s.N=n     # out of the palm
        s.flex={f:None for f in (2,3,4,5)}
        for f in (2,3,4,5): e=unit(J[k(f,2)]-J[k(f,1)]); q=ax-e*(ax@e); s.flex[f]=unit(q)
        e0,e1=unit(J[k(1,2)]-J[k(1,1)]),unit(J[k(1,3)]-J[k(1,2)]); t=np.cross(e0,e1); q=np.cross(e1,n)   # the thumb bends towards the palm and the index finger
        s.thumb=unit(unit(t)*.5+unit(q)*np.sign(q@t)*.5) if np.linalg.norm(t)>.03 else unit(q)
        # normals, to know the inside of the fingers
        f=s.T; N=np.zeros_like(s.P); c=np.cross(s.P[f[:,1]]-s.P[f[:,0]],s.P[f[:,2]]-s.P[f[:,0]]); [np.add.at(N,f[:,i],c) for i in range(3)]; s.Nv=N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-12)
        inner=s.Nv@n>.25; s.pads={}
        for f_ in (2,3,4,5):
            for j in (1,2,3): s.pads[(f_,j)]=np.flatnonzero((dom==k(f_,j))&inner)
        for j in (2,3): bone=unit((s.tail[1] if j==3 else J[k(1,3)])-J[k(1,j)]); w=np.cross(s.thumb,bone); s.pads[(1,j)]=np.flatnonzero((dom==k(1,j))&(s.Nv@w>.25))
        c=J[0]+(mid-J[0])*.66; near=np.flatnonzero((dom==0)&inner&(np.linalg.norm((s.P-c)-np.outer((s.P-c)@n,n),axis=1)<.024)); s.palm=near; s.palmpoint=c+n*np.median((s.P[near]-c)@n)
        g=np.linalg.norm(s.P-J[0],axis=1); s.use=np.flatnonzero(((s.P-J[0])@D)>-.01); s.use=s.use[::2]
    def matrices(s,R,t,q):
        """q: 15 rotations as matrices"""
        G=[R];P=[t]
        for i in range(1,16): p=s.parent[i]; P.append(P[p]+G[p]@(s.J[i]-s.J[p])); G.append(G[p]@q[i-1])
        return np.array(G),np.array(P)
    def skin(s,G,P,idx=None):
        p=s.P if idx is None else s.P[idx]; W=s.W if idx is None else s.W[idx]; v=p[:,None,:]-s.J[None]; return np.einsum('vb,bij,vbj->vi',W,G,v)+W@P
    def joints(s,x):
        """x (degrees): fingers 2-5 = bend1, bend2, bend3, spread; thumb = turn (3), bend2, bend3"""
        out=[]; th=x[16:21]; out.append(Rn.from_rotvec(np.radians(th[:3])).as_matrix()); out+= [Rn.from_rotvec(s.thumb*math.radians(b)).as_matrix() for b in th[3:5]]
        for i,f in enumerate((2,3,4,5)):
            b1,b2,b3,sp=x[i*4:i*4+4]; out.append((Rn.from_rotvec(s.N*math.radians(sp))*Rn.from_rotvec(s.flex[f]*math.radians(b1))).as_matrix()); out+=[Rn.from_rotvec(s.flex[f]*math.radians(b)).as_matrix() for b in (b2,b3)]
        return out
LO=np.array([-15,0,0,-10]*4+[-45,-45,-45,-15,-15],float); HI=np.array([88,105,72,10]*4+[45,45,45,55,75],float)
def solve(hand,field,at,face,point,start=(42,50,30),targets={},free=(8,.012),thumb0=None,want=None,verbose=True,press=.0007,rounds=2,loose=(),palm=1.0,index0=None,most=None):
    """most: how far the outer finger joints may bend (Bob's skin folds badly past about 45). at: spot on the gun the palm lies on; face: where the palm looks; point: from wrist to knuckles.
    targets: {finger: (spot, weight)} for finger tips. free: how far the wrist may turn (degrees) and move (m)."""
    face=unit(face); point=np.asarray(point,float); point=unit(point-face*(point@face)); A=np.stack([hand.N,hand.D,np.cross(hand.N,hand.D)],1); Bm=np.stack([face,point,np.cross(face,point)],1); R0=Bm@A.T
    t0=np.asarray(at,float)-R0@(hand.palmpoint-hand.J[0]); idx=hand.use; pads=hand.pads; f0=np.array([*start,0]*4,float); f0[0::4]+=np.array([-4,0,3,5]); x0=np.concatenate([np.zeros(6),f0,np.array([0,0,0,8,12],float) if thumb0 is None else np.asarray(thumb0,float)])
    lo=np.concatenate([[-free[0]*2.2]*3,[-free[1]*2.2]*3,LO]); hi=np.concatenate([[free[0]*2.2]*3,[free[1]*2.2]*3,HI if most is None else np.minimum(HI,[88,most,most,10]*4+[99]*5)]); isf=hand.dom[idx]>0; allow=np.where(isf,press,.0018); lut=-np.ones(len(hand.P),int); lut[idx]=np.arange(len(idx))
    ks=[q for q in pads if q[0] not in targets and q[0] not in loose]; ptr=[lut[pads[q]] for q in ks]; ptr=[q[q>=0] for q in ptr]; pw=np.array([{1:.35,2:1.0,3:1.15}[q[1]]*(.8 if q[0]==1 else 1) for q in ks]); plm=lut[hand.palm]; plm=plm[plm>=0]; want=x0[6:] if want is None else np.asarray(want,float)
    def place(x): R=Rn.from_rotvec(np.radians(x[:3])).as_matrix()@R0; return R,t0+x[3:6]
    def pts(x): R,t=place(x); G,P=hand.matrices(R,t,hand.joints(x[6:])); return hand.skin(G,P,idx),G,P
    def tip(f,G,P): b=hand.k(f,3); return P[b]+G[b]@(hand.tail[f]-hand.J[b])
    def res(x,wp):
        X,G,P=pts(x); d=field(X); r=[np.maximum(allow-allow*0-d-allow,0)*wp]   # sinking in
        c=np.array([np.sort(d[q])[:max(2,len(q)//6)].mean() if len(q) else 0 for q in ptr]); r.append(np.clip(c,-.002,.05)*pw*260)      # every finger piece wants to touch
        r.append(np.array([np.sort(d[plm])[:max(3,len(plm)//4)].mean()])*200*palm)
        r.append(x[:3]/free[0]*.55); r.append(x[3:6]/free[1]*.55); f=x[6:22].reshape(4,4)
        r.append((f[:,2]-f[:,1]*.55)/38); r.append((f[:,0]-want[0:16:4])/60); r.append((f[:,1]-want[1:16:4])/70); r.append(f[:,3]/9); r.append((f[1:,:3]-f[:-1,:3]).reshape(-1)/30)
        th=x[22:27]; r.append((th-want[16:21])/np.array([26,26,26,34,38]))
        for k,(p,w) in targets.items(): r.append((tip(k,G,P)-np.asarray(p))*w)
        return np.concatenate(r)
    go=lambda x,wp,n: least_squares(res,np.clip(x,lo+1e-3,hi-1e-3),bounds=(lo,hi),args=(wp,),x_scale=np.concatenate([[6]*3,[.008]*3,[25]*21]),max_nfev=n,diff_step=1e-3)
    # try a few ways to put the thumb and the trigger finger first, and go on with the best
    firsts=[]
    for th in (np.zeros(3),hand.N*28,hand.N*-28,hand.D*30,hand.D*-30,hand.across*25,hand.across*-25):
        for ix in ((None,) if index0 is None else index0):
            x=x0.copy(); x[22:25]=th if thumb0 is None else np.asarray(thumb0[:3])+th
            if ix is not None: x[6:10]=ix
            q=go(x,600,7); firsts.append((float((res(q.x,900)**2).sum()),q.x))
    x=min(firsts,key=lambda q:q[0])[1]
    for wp in (400,900): x=go(x,wp,34).x
    X,G,P=pts(x); d=field(X); c=[field(hand.skin(G,P,pads[q])).min()*1000 for q in pads]; R,t=place(x)
    if verbose: print(f'   {hand.name} {hand.side}: deepest {-d.min()*1000:4.1f} mm, sunk in {(d<-.0025).sum():3d} points, gaps '+' '.join('%.0f'%q for q in c),' bends',x[6:27].round().astype(int).tolist(),' wrist moved',(x[3:6]*1000).round().astype(int).tolist(),x[:3].round().astype(int).tolist())
    return dict(R=R,t=t,q=hand.joints(x[6:]),x=x)
def posed(hand,h): G,P=hand.matrices(h['R'],h['t'],h['q']); return hand.skin(G,P)

# ---------------------------------------------------------------- what every hand holds. gun space: barrel -z, up +y, right +x
RF=(-.90,0,-.42); RP=(-.42,.10,-.90); UP=(.35,.94,0); FW=(.62,0,-.78)
def rgrip(at,trigger,thumb,**k): x,y,z=trigger; return dict(at=at,face=RF,point=RP,targets={2:((-.003,y-.002,z-.0075),130),1:(thumb,60)},thumb0=(0,0,0,10,20),index0=((5,30,20,0),(25,55,20,-6),(0,55,35,6)),**k)
HOLDS={
 'rifle/r':(('rifle','rifle_mag'),(0,-.05,0),rgrip((.017,-.045,.030),(0,-.014,-.045),(-.027,-.001,-.012))),
 'smg/r':(('smg',),(0,-.05,0),rgrip((.017,-.045,.028),(0,-.010,-.042),(-.027,-.003,-.010))),
 'shotgun/r':(('shotgun',),(0,-.04,0),rgrip((.018,-.038,.028),(0,-.008,-.050),(-.028,-.010,-.008))),
 'sniper/r':(('sniper','sniper_bolt'),(0,-.05,0),rgrip((.018,-.042,.032),(0,-.008,-.048),(-.028,-.008,-.008))),
 'pistol/r':(('pistol','pistol_slide','pistol_mag'),(0,-.04,0),dict(rgrip((.015,-.044,.034),(0,-.004,-.044),(-.024,.012,-.020)),targets={2:((-.001,-.008,-.0525),260),1:((-.024,.012,-.020),60)},index0=((-12,70,10,-9),(10,60,30,-9),(-5,40,60,-9),(20,40,20,-9)))),
 'rifle/l':(('rifle',),(0,.05,-.29),dict(at=(-.004,.030,-.285),face=UP,point=FW,targets={1:((-.034,.060,-.345),60)})),
 'shotgun/l':(('shotgun','shotgun_pump'),(0,.03,-.34),dict(at=(-.004,.001,-.330),face=UP,point=FW,targets={1:((-.036,.036,-.392),60)})),
 'sniper/l':(('sniper',),(0,.03,-.31),dict(at=(-.003,.0215,-.31),face=UP,point=FW,targets={1:((-.033,.046,-.368),60)})),
 'smg/l':(('smg',),(0,-.01,-.17),dict(at=(-.015,-.036,-.163),face=(1,0,-.10),point=(-.03,.06,-1),targets={1:((-.034,.032,-.208),75)},free=(8,.008))),
 'pistol/l':(('pistol','pistol_slide','pistol_mag','+r'),(0,-.02,-.01),dict(at=(-.028,-.052,.006),face=(.95,.12,-.22),point=(.24,-.34,-.90),targets={1:((-.026,.020,-.058),75),2:((.030,-.046,-.030),45)},free=(10,.018))),
 'controller/r':(('controller',),(.06,0,0),dict(at=(.108,-.044,.034),face=(-.45,.86,-.12),point=(-.52,-.12,-.84),targets={1:((.052,.052,.004),130)},free=(14,.02),start=(18,25,14))),
 'controller/l':(('controller',),(-.06,0,0),dict(at=(-.108,-.044,.034),face=(.45,.86,-.12),point=(.52,-.12,-.84),targets={1:((-.052,.052,.004),130)},free=(14,.02),start=(18,25,14))),
 'rifle_mag/l':(('rifle','rifle_mag'),(0,-.09,-.11),dict(at=(-.014,-.092,-.105),face=(1,.05,-.12),point=(-.08,.42,-.90),targets={1:((-.026,-.046,-.092),45)},free=(12,.016))),
 'smg_mag/l':(('smg','smg_mag'),(0,-.18,.01),dict(at=(-.011,-.180,.022),face=(1,.05,-.12),point=(-.08,.35,-.93),targets={1:((-.022,-.132,.012),45)},free=(12,.016))),
 'sniper_mag/l':(('sniper','sniper_mag'),(0,-.04,-.11),dict(at=(-.002,-.052,-.108),face=(.25,.96,0),point=(.52,0,-.85),targets={1:((-.024,-.026,-.128),70)},free=(12,.016))),
 'pistol_mag/l':(('pistol_mag',),(0,-.08,.03),dict(at=(-.003,-.100,.030),face=(.25,.96,0),point=(.52,0,-.85),targets={1:((-.022,-.066,.014),70)},free=(12,.016))),
 'shell/l':(('shotgun','@shell'),(0,-.04,-.06),dict(at=(-.010,-.062,-.040),face=(.20,.95,-.20),point=(.42,.12,-.90),palm=0.0,free=(16,.03),targets={1:((-.0175,-.013,-.064),150),2:((.0165,-.010,-.080),150),3:((.0170,-.013,-.064),130)},start=(38,42,20))),
 'bolt/r':(('sniper','sniper_bolt'),(.05,.03,0),dict(at=(.085,.020,.035),face=(-.80,.35,-.45),point=(-.35,.30,-.88),palm=0.0,free=(18,.03),targets={1:((.044,.030,-.004),130),2:((.060,.058,-.018),130),3:((.066,.046,-.012),110)},start=(40,45,22))),
}
# 0.7.0: (which hands need it, parts, field middle, spec). "@x": x pointing forward in front of the fingers, like a shell
BATP=(0,-.91,-.42); SIDE=(1,.05,-.12); SIDEP=(-.08,.42,-.90)
def pinch(w,z=-.064,**k): return dict(at=(-.010,-.062,-.040),face=(.20,.95,-.20),point=(.42,.12,-.90),palm=0.0,free=(16,.03),targets={1:((-w,-.013,z),150),2:((w-.001,-.010,z-.016),150),3:((w,-.013,z),130)},start=(38,42,20),**k)
# one round on its way into a gun that's folded open: the fingers go around it and the thumb is on its bottom, ready to
# push. The forearm comes from the left (see LOAD_SHOULDER in the game). w: half as thick as the round, z: where the
# index and middle finger are (the bottom is at -.045)
OPEN=((0.925,0.029,-0.378),(0.025,-1.000,-0.014)); DRUM=((0.773,0.524,-0.358),(0.603,-0.782,0.157))
def feed(w,how,z=(-.053,-.069),thumb=.4,back=.050,start=(35,45,25)):
    p,f=(unit(q) for q in how); c=np.array([0,-.0125,0]); side=lambda k,z,a,b: ((k,((c+np.array([0,0,z])+(p*np.array([1,1,0]))*w*a+(f*np.array([1,1,0]))*w*b)).tolist()))
    tips=dict([side(2,z[0],.55,.95),side(3,z[1],.55,.95)]); t=c+np.array([0,0,-.041])-(p*np.array([1,1,0]))*w*thumb
    return dict(at=(c+np.array([0,0,(z[0]+z[1])/2])-p*back-f*(w+.012)).tolist(),face=f,point=p,palm=0.0,free=(18,.03),targets={1:(t.tolist(),150),2:(tips[2],150),3:(tips[3],140)},start=start)
MORE={
 'rifle_heavy/r':('jim',('rifle_heavy','rifle_heavy_mag'),(0,-.05,0),rgrip((.017,-.045,.030),(0,-.016,-.045),(-.027,-.003,-.012))),
 'rifle_heavy/l':('jim',('rifle_heavy',),(0,.05,-.29),dict(at=(-.004,.027,-.288),face=UP,point=FW,targets={1:((-.036,.058,-.348),60)})),
 'rifle_heavy_mag/l':('jim',('rifle_heavy','rifle_heavy_mag'),(0,-.08,-.11),dict(at=(-.016,-.082,-.106),face=SIDE,point=SIDEP,targets={1:((-.028,-.036,-.092),45)},free=(12,.016))),
 'double/r':('bob',('double',),(0,-.04,0),rgrip((.018,-.038,.028),(0,-.010,-.048),(-.028,-.010,-.008))),
 'double/l':('bob',('double','double_tilt'),(0,.03,-.22),dict(at=(-.004,.006,-.214),face=UP,point=FW,targets={1:((-.036,.040,-.272),60)})),
 'double_round/l':('bob',('@double_round',),(0,-.03,-.06),dict(feed(.0104,OPEN,(-.056,-.074),back=.060,start=(70,30,20)),free=(20,.012),most=38,want=[60,30,20,0]*2+[62,38,28,0]*2+[0,0,0,10,20])),
 'autoshot/r':('bob',('autoshot','autoshot_mag'),(0,-.05,0),rgrip((.017,-.045,.030),(0,-.016,-.045),(-.027,-.003,-.012))),
 'autoshot/l':('bob',('autoshot',),(0,.04,-.27),dict(at=(-.004,.017,-.262),face=UP,point=FW,targets={1:((-.037,.050,-.322),60)})),
 'autoshot_mag/l':('bob',('autoshot','autoshot_mag'),(0,-.10,-.12),dict(at=(-.003,-.134,-.112),face=UP,point=FW,targets={1:((-.037,-.100,-.150),60)},free=(12,.016))),
 'smg_light/r':('tucker',('smg_light',),(0,-.05,0),rgrip((.017,-.045,.028),(0,-.012,-.038),(-.027,-.003,-.010))),
 'smg_light/l':('tucker',('smg_light','smg_light_mag'),(0,-.01,-.165),dict(at=(-.013,-.026,-.162),face=(1,0,-.10),point=(-.03,.06,-1),targets={1:((-.030,.034,-.204),75)},free=(8,.008))),
 'smg_light_mag/l':('tucker',('smg_light','smg_light_mag'),(0,-.10,-.10),dict(at=(-.010,-.110,-.106),face=SIDE,point=SIDEP,targets={1:((-.020,-.062,-.090),45)},free=(12,.016))),
 'smg_heavy/r':('tucker',('smg_heavy',),(0,-.05,0),rgrip((.017,-.045,.030),(0,-.014,-.046),(-.027,-.002,-.012))),
 'smg_heavy/l':('tucker',('smg_heavy','smg_heavy_mag'),(0,.02,-.20),dict(at=(-.004,.013,-.198),face=UP,point=FW,targets={1:((-.035,.046,-.246),60)},free=(8,.010))),
 'smg_heavy_mag/l':('tucker',('smg_heavy','smg_heavy_mag'),(0,-.10,-.11),dict(at=(-.0145,-.118,-.110),face=SIDE,point=SIDEP,targets={1:((-.026,-.068,-.096),45)},free=(12,.016))),
 'sniper_light/r':('james',('sniper_light',),(0,-.05,0),rgrip((.017,-.042,.032),(0,-.008,-.048),(-.027,-.008,-.008))),
 'sniper_light/l':('james',('sniper_light',),(0,.03,-.28),dict(at=(-.003,.0205,-.276),face=UP,point=FW,targets={1:((-.031,.046,-.336),60)})),
 'sniper_light_mag/l':('james',('sniper_light','sniper_light_mag'),(0,-.04,-.11),dict(at=(-.002,-.060,-.106),face=(.25,.96,0),point=(.52,0,-.85),targets={1:((-.023,-.032,-.126),70)},free=(12,.016))),
 'dmr/r':('james',('dmr','dmr_mag'),(0,-.05,0),rgrip((.017,-.045,.030),(0,-.016,-.045),(-.027,-.003,-.012))),
 'dmr/l':('james',('dmr',),(0,.05,-.305),dict(at=(-.004,.0275,-.302),face=UP,point=FW,targets={1:((-.034,.058,-.362),60)})),
 'dmr_mag/l':('james',('dmr','dmr_mag'),(0,-.06,-.11),dict(at=(-.0145,-.064,-.104),face=SIDE,point=SIDEP,targets={1:((-.027,-.020,-.090),45)},free=(12,.016))),
 'smg_old/r':('carl',('smg_old',),(0,-.05,0),rgrip((.0155,-.042,.028),(0,-.003,-.050),(-.026,-.004,-.008))),
 'smg_old/l':('carl',('smg_old','smg_old_mag'),(0,-.01,-.125),dict(at=(-.0175,-.026,-.120),face=(1,0,-.10),point=(.08,.14,-1),targets={1:((-.032,.044,-.160),75)},free=(8,.010))),
 'smg_old_mag/l':('carl',('smg_old','smg_old_mag'),(0,-.11,-.12),dict(at=(-.012,-.122,-.122),face=SIDE,point=SIDEP,targets={1:((-.023,-.074,-.108),45)},free=(12,.016))),
 'launcher/r':('carl',('launcher',),(0,-.04,0),rgrip((.018,-.038,.028),(0,-.012,-.050),(-.028,-.010,-.008))),
 'launcher/l':('carl',('launcher','launcher_tilt'),(0,.03,-.21),dict(at=(-.004,.002,-.204),face=UP,point=FW,targets={1:((-.039,.036,-.262),60)})),
 'launcher_round/l':('carl',('@launcher_round',),(0,-.03,-.07),feed(.0195,OPEN,(-.066,-.086))),
 'revolver/r':('',('revolver','revolver_tilt'),(0,-.04,0),dict(rgrip((.0155,-.040,.036),(0,-.002,-.042),(-.025,.010,-.016)),targets={2:((-.001,-.005,-.0505),260),1:((-.025,.010,-.016),60)},index0=((-12,70,10,-9),(10,60,30,-9),(-5,40,60,-9),(20,40,20,-9)))),
 'revolver/l':('',('revolver','revolver_tilt','+r'),(0,-.02,-.01),dict(at=(-.028,-.050,.008),face=(.95,.12,-.22),point=(.24,-.34,-.90),targets={1:((-.028,.012,-.052),75),2:((.030,-.044,-.028),45)},free=(10,.018))),
 'revolver_round/l':('',('@revolver_round',),(0,-.03,-.055),feed(.0050,DRUM,(-.050,-.060),back=.098,start=(38,28,12))),
 'bat/r':('',('bat',),(0,0,-.01),dict(at=(.0145,0,-.012),face=(-1,0,0),point=BATP,targets={1:((-.018,-.004,-.044),60)},start=(62,70,40),free=(10,.012))),
 'bat/l':('',('bat',),(0,0,.075),dict(at=(-.0145,0,.076),face=(1,0,0),point=BATP,targets={1:((.018,-.004,.044),60)},start=(62,70,40),free=(10,.012))),
 'claymore/r':('',('claymore',),(.07,.08,0),dict(at=(.108,.070,.006),face=(-1,.10,-.05),point=(-.12,.22,-.95),targets={1:((.066,.112,.036),70)},free=(14,.02),start=(30,60,40))),
 'claymore/l':('',('claymore',),(-.07,.08,0),dict(at=(-.108,.070,.006),face=(1,.10,-.05),point=(.12,.22,-.95),targets={1:((-.066,.112,.036),70)},free=(14,.02),start=(30,60,40))),
}
# 0.8.1: a closed fist (the bar of the brass knuckles goes through its middle), a hand that is about to throw
# something, and the short shotgun
def nade(w,**k): return dict(at=(w*.94,-.006,.010),face=(-1,.02,-.22),point=(-.10,.22,-.95),targets={1:((-w*.62,.012,w*.98),60)},start=(48,48,26),free=(12,.014),**k)
STUB=dict(feed(.0104,OPEN,(-.056,-.074),back=.060,start=(70,30,20)),free=(20,.012),most=38,want=[60,30,20,0]*2+[62,38,28,0]*2+[0,0,0,10,20])
MORE|={
 'fists/r':('',(),(0,0,0),'fist'),
 'fists/l':('',(),(0,0,0),'fist'),
 'grenade/r':('',('grenade',),(0,0,0),nade(.0330)),
 'nade_conc/r':('',('nade_conc',),(0,0,0),nade(.0285)),
 'nade_ping/r':('',('nade_ping',),(0,0,0),nade(.0335)),
 'sawedoff/r':('',('sawedoff',),(0,-.04,0),dict(rgrip((.018,-.042,.035),(0,-.010,-.044),(-.028,-.010,-.004)),targets={2:((-.002,-.014,-.0520),240),1:((-.028,-.010,-.004),60)},index0=((-12,70,10,-9),(10,60,30,-9),(-5,40,60,-9),(20,40,20,-9)))),
 'sawedoff/l':('',('sawedoff','sawedoff_tilt'),(0,.03,-.150),dict(at=(-.004,.001,-.152),face=UP,point=(.74,0,-.67),targets={1:((-.037,.036,-.206),60)},free=(10,.012))),
 'sawedoff_round/l':('',('@double_round',),(0,-.03,-.06),STUB),
}
def fist(hand,bend=(78,94,40),thumb=(35,50),low=.75,across=(0,-.6,-.75)):
    """no gun to hold on to: the fingers close all the way, and the thumb lies across them. The origin is where the bar
    of the brass knuckles goes"""
    q=-1 if hand.side=='l' else 1; face,point=np.array([-q,0,0.]),unit([0,.04,-1]); point=unit(point-face*(point@face)); A=np.stack([hand.N,hand.D,np.cross(hand.N,hand.D)],1); B=np.stack([face,point,np.cross(face,point)],1); R=B@A.T
    x=np.zeros(27); x[6:22]=np.array([[bend[0]+a,bend[1],bend[2],0] for a in (-3,0,1,2)]).reshape(-1); x[25:27]=thumb
    G,P=hand.matrices(R,np.zeros(3),hand.joints(x[6:])); X=hand.skin(G,P); mine=np.isin((hand.dom-1)//3+1,(2,3,4,5))&(hand.dom>0)
    mid=np.mean([P[hand.k(f,j)] for f in (2,3,4,5) for j in (1,2,3)]+[P[hand.k(f,3)]+G[hand.k(f,3)]@(hand.tail[f]-hand.J[hand.k(f,3)]) for f in (2,3,4,5)],0); t=-mid   # the middle of the curled fingers
    F=hand.T[mine[hand.T].all(1)]; field=Field(X+t,F,(0,0,0),half=(.09,.09,.10)); idx=np.flatnonzero(np.isin(hand.dom,(2,3)))
    q2=lambda f,w: P[hand.k(f,2)]*(1-w)+P[hand.k(f,3)]*w+t; goal=q2(2,.5)*(1-low)+q2(3,.5)*low   # over the middle bones of the index and the middle finger
    def tip(y): xx=x.copy(); xx[22:27]=y; G,P=hand.matrices(R,t,hand.joints(xx[6:])); return hand.skin(G,P,idx),P[3]+G[3]@(hand.tail[1]-hand.J[3]),unit(G[3]@(hand.tail[1]-hand.J[3]))
    end=np.isin(idx,np.flatnonzero(hand.dom==3)); out=np.array([-q,0,0.]); size=np.linalg.norm(hand.J[7]-hand.J[0])/.095   # on the side of the palm, not over the back of the fingers
    def res(y): p,e,along=tip(y); d=field(p); near=np.sort(d[end])[:14]; return np.concatenate([np.maximum(.0002-d,0)*500,[near.mean()*240,np.sort(d[~end])[:20].mean()*150,max(0,.013*size-(e-goal)@out)*200],(e-goal)[1:]*75,(along-unit(across))*2.2,(y-np.array([0,0,0,*thumb]))/np.array([60,60,60,70,70])])
    best=min((least_squares(res,np.array([*s,*thumb],float),bounds=([-65,-65,-65,-10,-10],[65,65,65,68,80]),x_scale=25,diff_step=1e-3,max_nfev=90) for s in (np.array([-41,-27*q,-49*q]),np.array([-46,-20*q,-40*q]))),key=lambda r:r.cost)
    x[22:27]=best.x; p,e,_=tip(best.x); d=field(p); print(f'   {hand.name} {hand.side}: fist, thumb sinks in {max(0,-d.min())*1000:.1f} mm, is {np.sort(d[end])[:14].mean()*1000:.1f} mm away, {np.abs(e-goal)[1:].max()*1000:.0f} mm from its place',best.x.round().astype(int).tolist()); return dict(R=R,t=t,q=hand.joints(x[6:]),x=x)
FISTS={'bob':((62,55,35),(20,30))}
def forward_(n):   # something small on its way into a gun, pointing forward
    P,T=gun(n); return P@Rn.from_euler('x',-90,degrees=True).as_matrix().T+np.array([0,-.0125,-.045]),T
def shell_at():   # a shell on its way into the bottom of the shotgun: pointing forward
    P,T=gun('shell_red'); R=Rn.from_euler('x',-90,degrees=True).as_matrix(); P=P@R.T; return P+np.array([0,-.0125,-.045]),T
_f={}
def field_for(name,key,parts,mid,holds):
    mine='+r' in parts; k=(key,name if mine else '')
    if k not in _f:
        P,T=gun(*[q for q in parts if q[0] not in '+@']) if any(q[0] not in '+@' for q in parts) else (np.zeros((0,3)),np.zeros((0,3),int))
        for q in parts:
            if q[0]=='@': p,t=shell_at() if q=='@shell' else forward_(q[1:]); T=np.concatenate([T,t+len(P)]); P=np.concatenate([P,p])
        if mine: h=Hand(name,'r'); p=posed(h,holds[key[:-1]+'r']); T=np.concatenate([T,h.T+len(P)]); P=np.concatenate([P,p])
        _f[k]=Field(P,T,mid)
    return _f[k]
def everything(name,more=True,old=True,only=None):
    print(name); H={q:Hand(name,q) for q in 'lr'}; out={}; todo=dict(HOLDS) if old else {}
    if more: todo.update({k:v[1:] for k,v in MORE.items() if v[0] in ('',name)})
    if only: todo={k:v for k,v in todo.items() if k in only}
    for key,(parts,mid,spec) in todo.items():
        if spec=='fist': print('  ',key,end=' '); out[key]=fist(H[key[-1]],*FISTS.get(name,())); continue
        if name=='bob' and '_round/' in key: spec={'most':40,**spec}
        print('  ',key,end=' '); out[key]=solve(H[key[-1]],field_for(name,key,parts,mid,out),**spec); sys.stdout.flush()
    return H,out
def save(name,H,out,keep=False):
    d=json.load(open(OUT+f'holds_{name}.json')) if keep else {}; d|={k:[*h['R'].reshape(-1).tolist(),*h['t'].tolist(),*[float(v) for q in h['q'] for v in Rn.from_matrix(q).as_quat()]] for k,h in out.items()}
    d['size']={s:float(np.linalg.norm(H[s].J[7]-H[s].J[0])) for s in 'lr'}; json.dump(d,open(OUT+f'holds_{name}.json','w'))
if __name__=='__main__':
    # grips.py [names] [new] [only=hold,hold]: "new" works out only what came with 0.7.0 and keeps the rest
    a=sys.argv[1:]; only=[q[5:].split(',') for q in a if q.startswith('only=')]; new='new' in a; who=[q for q in a if q!='new' and '=' not in q] or ['jim','bob','tucker','james','carl']
    for n in who: save(n,*everything(n,old=not new or bool(only),only=only[0] if only else None),keep=new or bool(only))
