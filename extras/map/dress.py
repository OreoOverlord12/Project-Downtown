"""Dresses the four players. Clothes are cut out of a loose body suit along smooth lines, so every hem, cuff and hairline is clean."""
from people import *
import kit
from kit import M
SK=(1.0,1.0,1.0)  # skin parts are painted white and tinted in the game
SPECS=dict(jim=(1.84,.15,.05),bob=(1.92,.50,1.65),tucker=(1.79,-.05,-.45),james=(1.88,-.25,-.30),carl=(1.81,.40,.38))
I_=lambda n:BONES.index(n)
def cut(p,f,w,s):
    """splits a surface where s changes sign -> (part above, part below), each (points, triangles, weights)"""
    s=np.where(np.abs(s)<1e-7,1e-7,s); pos=s>0; P=[*p]; W=[*w]; ed={}; up=[]; dn=[]
    def mid(a,b):
        k=(a,b) if a<b else (b,a)
        if k not in ed: a,b=k; t=s[a]/(s[a]-s[b]); ed[k]=len(P); P.append(p[a]+(p[b]-p[a])*t); W.append(w[a]+(w[b]-w[a])*t)
        return ed[k]
    for t in f:
        c=pos[t]; k=int(c.sum())
        if k==3: up.append(tuple(t)); continue
        if k==0: dn.append(tuple(t)); continue
        i=int(np.argmax(c if k==1 else ~c)); a,b,d=int(t[i]),int(t[(i+1)%3]),int(t[(i+2)%3]); ab,ad=mid(a,b),mid(a,d); one,two=(up,dn) if k==1 else (dn,up); one.append((a,ab,ad)); two+=[(ab,b,d),(ab,d,ad)]
    P=np.array(P); W=np.array(W); o=[]
    for q in (up,dn):
        if not q: o.append(None); continue
        q=np.array(q); u,inv=np.unique(q,return_inverse=True); o.append((P[u],inv.reshape(q.shape),W[u]))
    return o
def open_edges(f):
    e=edges(f); c={}
    for a,b in e: k=(min(a,b),max(a,b)); c[k]=c.get(k,0)+1
    return [(int(a),int(b)) for a,b in e if c[(min(a,b),max(a,b))]==1]
def relax(p,f,it,lam=.5):
    """smooths cloth; open edges only follow their own line, so they stay put and get even"""
    e=np.unique(np.sort(edges(f),1),axis=0); b=np.array(open_edges(f)).reshape(-1,2); isb=np.zeros(len(p),bool); isb[b.reshape(-1)]=True; e=e[~(isb[e[:,0]]&isb[e[:,1]])]; 
    def step(q,e,m,l): s=np.zeros_like(q); c=np.zeros(len(q)); [np.add.at(s,e[:,i],q[e[:,1-i]]) for i in (0,1)]; [np.add.at(c,e[:,i],1) for i in (0,1)]; m=m&(c>0); q=q.copy(); q[m]+=(s[m]/c[m,None]-q[m])*l; return q
    for _ in range(it): p=step(p,e,~isb,lam); p=step(p,np.unique(np.sort(b,1),axis=0),isb,lam) if len(b) else p
    return p
def loops(f):
    """open edges as closed chains of points"""
    nx={}; [nx.setdefault(a,[]).append(b) for a,b in open_edges(f)]; out=[]
    while nx:
        a=next(iter(nx)); L=[a]
        while a in nx: b=nx[a].pop(); (nx.pop(a) if not nx[a] else None); a=b; L.append(a)
        out.append(L[:-1] if L[0]==L[-1] else L)
    return out
def hem(p,f,w,depth=.012,inn=.010):
    """folds every open edge inward so cloth looks thick"""
    n=normals(p,f); P=[p]; W=[w]; Fq=[f]; k=len(p)
    for L in loops(f):
        L=np.array(L); m=len(L); q=p[L]; adj=np.zeros((m,3)); c=q.mean(0)
        nb={int(a):[] for a in L}; [nb[int(v)].extend(p[t] for t in f_[f_!=v]) for v in L for f_ in f[(f==v).any(1)]]; adj=np.array([np.mean(nb[int(a)],0) for a in L]); d=adj-q; d/=np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-9)
        r=np.arange(m); rn=(r+1)%m
        for s,(a,b) in enumerate(((.35,.0),(.95,1.0))): P.append(q-n[L]*depth*a+d*inn*b); W.append(w[L]); i0=L if s==0 else k-m+r; i1=k+r; Fq.append(np.concatenate([np.stack([i0[rn],i0,i1],1),np.stack([i0[rn],i1,i1[rn]],1)])); k+=m
    return np.concatenate(P),np.concatenate(Fq),np.concatenate(W)
SUIT=tri([q for q in F['helper-tights']]); BODY=tri(F_BODY)
def piece(v,f,s):
    """cuts by a field given for every point of the full body mesh"""
    p,f,w=sub(v,f[(FULLW[f].sum(1).max(1)>0)]); u=np.unique(f); 
    return cut(p,f,w,s(p,w))[0]
def armt(p,w,J):
    """0 at the shoulder, 1 at the elbow, 2 at the wrist; -1 off the arms"""
    t=np.full(len(p),-1.0)
    for q in 'lr':
        a,e,h=(J[I_(b+q)] for b in ('arm_','fore_','hand_')); wa,wf,wh=(w[:,I_(b+q)] for b in ('arm_','fore_','hand_')); m=(wa+wf+wh)>.35; lo=wf+wh>wa; t=np.where(m&~lo,((p-a)@(e-a))/((e-a)@(e-a)),t); t=np.where(m&lo,1+((p-e)@(h-e))/((h-e)@(h-e)),t)
    return t
def armband(p,J,lo,hi):
    """a clean ring around the upper arms, from lo to hi (0 = shoulder, 1 = elbow)"""
    out=np.full(len(p),-9.0)
    for q in 'lr': a,e=J[I_('arm_'+q)],J[I_('fore_'+q)]; L=np.linalg.norm(e-a); d=(e-a)/L; x=(p-a)@d; r=np.linalg.norm(p-a-np.outer(x,d),axis=1); out=np.maximum(out,np.minimum(np.minimum(x-lo*L,hi*L-x),.135-r))
    return out
def legw(w): return w[:,B('thigh_l','thigh_r','shin_l','shin_r','foot_l','foot_r','toe_l','toe_r')].sum(1)
class Cloth:
    def __init__(s,per,p,f,w): s.per,s.p,s.f,s.w=per,p,f,w
    def color(s,bands,col,kind=1.0,close=True):
        """bands: [(field, color, kind)] claim everything above 0, in order; the rest gets col"""
        n=normals(s.p,s.f); T_=cKDTree(s.p); rest=(s.p,s.f,s.w)
        def put(q,c,k): 
            if q is None: return
            p,f,w=q; d,i=T_.query(p,k=3); g=1/(d+1e-6); nn=(n[i]*g[...,None]).sum(1); nn/=np.linalg.norm(nn,axis=1,keepdims=True); s.per.add(p,f,w,c,k,n=nn)
        for fld,c,k in bands:
            if rest is None: break
            a,rest=cut(*rest,fld(rest[0],rest[2])); put(a,c,k)
        put(rest,col,kind)
        if close: # the folded-in edge, a bit darker
            p,f,w=hem(s.p,s.f,s.w); m=len(s.f); c=np.array(col if bands==[] else bands[0][1],float)*.55; q=f[m:]; u,inv=np.unique(q,return_inverse=True); s.per.add(p[u],inv.reshape(q.shape),w[u],np.broadcast_to(c,(len(u),3)),kind if bands==[] else bands[0][2])
        return s
def garment(per,v,field,off,it,src=None):
    q=piece(v,SUIT if src is None else src,field); p,f,w=q; n=normals(p,f); p=p+n*np.asarray(off(p,w)).reshape(-1,1); return Cloth(per,relax(p,f,it),f,w)
def top(per,v,J,low=.07,sleeve=1.97,off=.018,it=5,pads=0.0,flare=0.0,puff=.008,neck=(-.035,.030)):
    hy=J[0][1]; nx,ny,nz=J[3]
    def neckline(p): return ny+np.interp(p[:,2]-nz,[-.09,.07],neck)-p[:,1]
    def field(p,w): t=armt(p,w,J); return np.minimum(np.minimum(neckline(p),np.where(t>-1,.3,p[:,1]-(hy-low))),np.where(t>-1,(sleeve-t)*.25,.3))
    def of(p,w):
        o=np.full(len(p),off)+puff*(w[:,B('fore_l','fore_r')].sum(1))+flare*ss(hy+.05,hy-low,p[:,1])
        if pads:
            for q in 'lr': a=J[I_('arm_'+q)]+np.array([0,.035,0]); o+=pads*np.exp(-((p-a)**2).sum(1)/.0125)
        return o
    y0=hy-.030; low0=low; low=.030; c=garment(per,v,field,of,it); skirt(c,J,hy-low0,flare); c.neckline=neckline; return c
def skirt(c,J,bottom,flare,rows=4):
    """below the hips clothes hang around both legs together"""
    L=min(loops(c.f),key=lambda L:c.p[L][:,1].mean()); L=np.array(L); m=len(L); q=c.p[L].copy(); cen=q.mean(0); o=(q-cen)*np.array([1,0,1]); r=np.linalg.norm(o,axis=1,keepdims=True); o/=r; a=np.arctan2(o[:,2],o[:,0]); P=[c.p]; W=[c.w]; F_=[c.f]; k=len(c.p); prev=L
    # follow a smooth oval instead of the dip between the legs
    rs=r[:,0]; order=np.argsort(a); rr=rs[order]; 
    for _ in range(10): rr=np.maximum(rr,(np.roll(rr,1)+np.roll(rr,-1))/2)
    tgt=np.empty(m); tgt[order]=rr
    for i in range(1,rows+1):
        t=i/rows; y=q[:,1]*(1-t)+bottom*t; rad=rs+(tgt-rs)*min(1,t*1.6)+flare*.6*t+.012*min(1,t*2); g=cen+o*rad[:,None]; g[:,1]=y; w=np.zeros((m,21)); right=ss(-.09,.09,g[:,0]); k_=.86*t**.7; w[:,0]=1-k_; w[:,I_('thigh_r')]=k_*right; w[:,I_('thigh_l')]=k_*(1-right); P.append(g); W.append(w); new=np.arange(k,k+m); n=(np.arange(m)+1)%m; F_.append(np.concatenate([np.stack([prev[n],prev,new],1),np.stack([prev[n],new,new[n]],1)])); prev=new; k+=m
    c.p=np.concatenate(P); c.f=np.concatenate(F_); c.w=np.concatenate(W); c.p=relax(c.p,c.f,2)
def collar(per,c,J,h,inw,col,kind=1.0,rows=3,flare=0.0,back=.012):
    """a standing collar that grows out of the neck opening"""
    ny=J[3][1]; L=max(loops(c.f),key=lambda L:c.p[L][:,1].mean()); q=c.p[L]; W=c.w[L].copy(); W[:]=0; W[:,2]=.62; W[:,3]=.38; cen=q.mean(0); m=len(L); P=[]; Ws=[]; F_=[]; seq=[(0,0),(.35,.30),(.72,.80),(.93,1.0),(1.0,.97),(1.0,.78),(.90,.62),(0.0,.15)]
    for t,(y,k) in enumerate(seq):
        o=(q-cen)*np.array([1,0,1]); o/=np.linalg.norm(o,axis=1,keepdims=True); in_=.0 if t<4 else (.004 if t==4 else .010); g=q.copy(); g+=np.outer(np.full(m,1),[0,1,0])*(h*y+back*y*ss(-.05,.06,q[:,2]-cen[2])[:,None]); g-=o*(inw*k*(1 if t<5 else 1.0)+in_)*1.0; g+=o*flare*y; P.append(g); Ws.append(W)
        if t: r=np.arange(m); rn=(r+1)%m; a=(t-1)*m; b=t*m; F_+= [np.stack([a+r,a+rn,b+rn],1),np.stack([a+r,b+rn,b+r],1)]
    P=np.concatenate(P); F_=np.concatenate(F_); n=normals(P,F_); mid=slice(m,2*m); o=(P[mid]-cen)*np.array([1,0,1]); F_=F_ if (n[mid]*o).sum()>0 else F_[:,::-1]; per.add(P,F_,np.concatenate(Ws),col,kind); return P[3*m:4*m]
def pants(per,v,J,off=.014,cuff=.055,it=4,loose=.010):
    hy=J[0][1]
    def field(p,w): return np.where((armt(p,w,J)>-1)|(w[:,B('hand_l','hand_r')].sum(1)>.01),-.3,np.minimum(hy-.012-p[:,1],p[:,1]-cuff))
    c=garment(per,v,field,lambda p,w:(off+loose*ss(.55,.12,p[:,1]))*(.10+.90*ss(hy-.02,hy-.17,p[:,1])),it)
    e=np.unique(np.sort(edges(c.f),1),axis=0); b=np.zeros(len(c.p),bool); b[np.array(open_edges(c.f)).reshape(-1)]=True # cloth hangs straight between the legs
    k=ss(.185,.10,np.abs(c.p[:,0]))*ss(hy-.42,hy-.30,c.p[:,1])*ss(hy-.03,hy-.09,c.p[:,1])*~b
    for _ in range(28 if per.name.startswith('bob') else 0):
        t=np.zeros_like(c.p); n=np.zeros(len(c.p))
        for i in (0,1): np.add.at(t,e[:,i],c.p[e[:,1-i]]); np.add.at(n,e[:,i],1)
        c.p=c.p+(t/np.maximum(n,1)[:,None]-c.p)*(.6*k)[:,None]
    return c
def shoes(per,v,J,col,sole,high=.0,toe=None,lace=(.95,.95,.93),thick=.031):
    for s in 'lr':
        a=J[I_('foot_'+s)]; to=J[I_('toe_'+s)]; own=B('foot_'+s,'toe_'+s,'shin_'+s)
        def field(p,w): return np.where(w[:,own].sum(1)<.5,-.3,.098+high+(p[:,2]-a[2])*.25-p[:,1])
        q=piece(v,SUIT,field); p,f,w=q; n=normals(p,f); p=relax(p+n*.013,f,7); p[:,1]=np.maximum(p[:,1]-.012,0); low=p[:,1]<thick; p[low,1]=np.where(p[low,1]<.016,0,p[low,1]); n=normals(p,f); p[low]+=np.stack([n[low,0],n[low,1]*0,n[low,2]],1)*.007
        c=Cloth(per,p,f,w); bands=[(lambda p,w:thick-p[:,1],sole,0.0)]; d=to-a; d[1]=0; ln=np.linalg.norm(d); d/=ln
        if toe is not None: bands.append((lambda p,w:((p-to)@d)-.030-.6*np.maximum(p[:,1]-.05,0),toe,0.0))
        c.color(bands,col,0.0); bv=BVHTree.FromPolygons([tuple(q) for q in p],[tuple(int(x) for x in t) for t in f]); side=np.cross([0,1,0],d)
        for i in range(5):
            m=a+d*(.052+i*.0185); pts=[]
            for k in np.linspace(-1,1,5):
                o=m+side*k*(.020-.0012*i); h=bv.ray_cast(mathutils.Vector((o[0],.25,o[2])),mathutils.Vector((0,-1,0)))
                if h[0] is not None: pts.append(np.array(h[0])+[0,.0018,0])
            if len(pts)==5: per.rigid(lambda q:q.tube(pts,.0030,M('plain','ffffff',tint=None) if False else M('plain','%02x%02x%02x'%tuple(int(255*x) for x in lace)),5,False),'foot_'+s)
def headfield(eye,hx,front=.062,side=.034,back=-.078):
    def f(c): a=np.abs(np.arctan2(c[:,0]-hx[0],-(c[:,2]-hx[2]-.01)))/np.pi; return c[:,1]-(eye+np.interp(a,[0,.12,.25,.40,.47,.53,.60,1.0],[front,front+.002,front-.012,side+.004,side-.040,side-.018,-.022,back]))
    return f
HEADF=BODY[np.isin(dom(FULLW,BODY),B('head'))]; HNF=BODY[np.isin(dom(FULLW,BODY),B('head','neck'))]
def hair(per,v,J,eye,col,off=.011,ratio=.62,rough=.0035,under=None,**k):
    fl=headfield(eye,J[4],**k); q=piece(v,HEADF,lambda p,w:np.minimum(fl(p),.3 if under is None else eye+under-p[:,1])); p,f,w=q; n=normals(p,f); r=np.random.default_rng(1); b=np.unique(np.array(open_edges(f)).reshape(-1)); o=np.full(len(p),off); o[b]=.0015; p=relax(p+n*o[:,None],f,3); P,t=decimate(p,f,ratio); n=normals(P,t); e=np.zeros(len(P),bool); e[np.unique(np.array(open_edges(t)).reshape(-1))]=True; P=P+n*(r.normal(0,rough,len(P))*~e)[:,None]; w=np.zeros((len(P),21)); w[:,4]=1; c=np.array(col)*(1+.12*r.normal(size=(len(P),1))); per.add(P,t,w,np.clip(c,0,1),0,'white')
def skin_arm(per,v,J,s,ratio=.35,frm=0.0):
    q=piece(v,BODY,lambda p,w:np.where(w[:,B('arm_'+s,'fore_'+s,'hand_'+s)].sum(1)>.35,np.minimum(armt(p,w,J)-frm,(1.93-armt(p,w,J)))*.25,-.3)); p,f,w=q; P,t=decimate(p,f,ratio) if ratio<1 else (p,f); per.add(P,t,reweight(P,p,w),SK,.5,'white')
def tm(**k): m=M('plain','ffffff',glow=1.0,**k); return m
def cloth_bvh(c): return BVHTree.FromPolygons([tuple(q) for q in c.p],[tuple(int(x) for x in t) for t in c.f])
def on(bv,o,d,out=.006): h=bv.ray_cast(mathutils.Vector([float(x) for x in o]),mathutils.Vector([float(x) for x in d])); return None if h[0] is None else np.array(h[0])+np.array(d)*-out
HAIRC={'jim':(.23,.15,.09),'bob':(.30,.17,.08),'tucker':(.10,.08,.07),'james':(.42,.30,.16),'carl':(.37,.21,.11)}
GREY={'jim':(.55,.53,.51),'bob':(.66,.64,.61),'tucker':(.42,.41,.41),'james':(.74,.72,.69),'carl':(.60,.58,.55)}
BELLY=[('stomach/stomach-pregnant-incr',1.0),('torso/torso-scale-horiz-incr',.55),('hip/hip-scale-horiz-incr',.9)]
def make(name,old=False):
    H,mu,we=SPECS[name]; ex={'jim':[],'bob':[('head/head-fat-incr',.7)]+BELLY,'tucker':[('head/head-oval',.6)],'james':[('head/head-rectangular',.6)],'carl':[('head/head-square',.6)]}[name]; v=body(mu,we,ex,.80 if old else 0); v,J=frame(v,H); per=Person(name+('_old' if old else '')); at=Atlas({'jim':1,'bob':2,'tucker':3,'james':4,'carl':5}[name]); hx=J[4]; hy=J[0][1]; ny=J[3][1]
    mouth=(joint(v,RIG['bones']['oris05']['tail'])[1]+joint(v,RIG['bones']['oris01']['tail'])[1])/2
    P,t,w=head_part(v,.17); per.add(P,t,w,SK,.5,'face'); eyes=eye_parts(per,v,J,None); ey=eyes[0][1]; HC=(GREY if old else HAIRC)[name]
    at.face(J,eyes,mouth,(HC,.0080 if name in ('bob','carl') else .0068),beard=({'jim':.42,'james':.75,'tucker':.45,'carl':.70} if old else {'james':.30,'carl':.42}).get(name,0),hairc=HC,old=old); eye_paint(at,{'jim':(.28,.42,.55),'bob':(.36,.24,.13),'tucker':(.30,.20,.12),'james':(.30,.46,.34),'carl':(.38,.34,.20)}[name])
    for s in 'lr':
        P,t,w,fw=hand_part(v,s,.40); per.add(P,t,w,(.16,.17,.19) if name=='james' else SK,0 if name=='james' else .5,'white',fw=fw)
    T1=(1,1,1); at_=lambda t:(lambda p,w:np.where(armt(p,w,J)>-1,(armt(p,w,J)-t)*.25,-.3))
    if name=='jim':
        c=top(per,v,J,.075,1.95,.019,5,puff=.012,neck=(-.030,.030)); lowhem=lambda p,w:np.where(armt(p,w,J)>-1,-.3,hy-.075+.052-p[:,1]); c.color([(lambda p,w:np.maximum(lowhem(p,w),at_(1.72)(p,w)),(.56,.56,.56),1.0)],T1); collar(per,c,J,.050,.010,(.56,.56,.56))
        q=pants(per,v,J,.013); q.color([(lambda p,w:.055+.034-p[:,1],(.44,.53,.68),0.0)],(.27,.35,.50),0.0); shoes(per,v,J,(.90,.89,.86),(.97,.97,.95),toe=(.98,.98,.97),lace=(.55,.56,.60)); hair(per,v,J,ey,HC,.009,under=.050)
        at.line([(0,hy-.06),(0,ny+.02)],c=.35,w=2); at.line([(.012,hy-.06),(.012,ny+.02)],c=.75); at.line([(-.012,hy-.06),(-.012,ny+.02)],c=.75)
        for x in (-1,1): at.line([(x*.12,hy+.17),(x*.17,hy+.05)],c=.4,w=2); at.line([(x*.075,hy-.095),(x*.14,hy-.135)],c=.55); at.line([(x*.22,ny-.02),(x*.155,ny-.26)],back=True,c=.7); at.fill([(x*.10,hy-.18),(x*.17,hy-.18),(x*.19,hy-.42),(x*.13,hy-.42)],(1.22,1.20,1.16),1.0,blur=13)
        def cap(q):
            c=(hx[0],ey+.050,hx[2]-.006); R=.110; q.lathe([(R*.985,-.008),(R*1.0,.004),(R*.995,.022),(R*.94,.052),(R*.78,.080),(R*.48,.098),(R*.12,.105),(0,.106)],c,tm(),24,squash=(.93,1.10)); q.lathe([(0,.100),(.009,.104),(.009,.111),(0,.114)],c,tm(),8)
            rows=5; m=13; pts=[]; bot=[]; A=np.linspace(-1.32,1.32,m)
            for r in range(rows):
                u=r/(rows-1)
                for a in A: x=math.sin(a)*R*.93; z=-math.cos(a)*R*1.10; e=.074*max(0,math.cos(a*.98))**.62; pts.append((c[0]+x*(1+.05*u*abs(math.sin(a))),c[1]+.004-.010*u-.024*(x/(R*.93))**2*(.35+.65*u),c[2]+z*.985-e*u))
            pts=np.array(pts); tr=np.array([t for r in range(rows-1) for i in range(m-1) for t in ((r*m+i,r*m+i+1,(r+1)*m+i+1),(r*m+i,(r+1)*m+i+1,(r+1)*m+i))]); n=normals(pts,tr); tr=tr[:,::-1] if n[:,1].mean()<0 else tr; n=normals(pts,tr); q.tris(pts,n,[(0,0)]*len(pts),tr,tm()); lo=pts-n*.0055; q.tris(lo,-n,[(0,0)]*len(pts),tr[:,::-1],M('plain','2a2c30')); ed=[(rows-1)*m+i for i in range(m)]; k=len(ed); q.tris(np.concatenate([pts[ed],lo[ed]]),np.tile((pts[ed]-np.array([c[0],c[1],c[2]]))*[1,0,1]/.17,(2,1)),[(0,0)]*(2*k),[t for i in range(k-1) for t in ((i,k+i,k+i+1),(i,k+i+1,i+1))],tm()); q.tris(np.concatenate([pts[ed],lo[ed]]),np.tile((pts[ed]-np.array([c[0],c[1],c[2]]))*[1,0,1]/.17,(2,1)),[(0,0)]*(2*k),[t[::-1] for i in range(k-1) for t in ((i,k+i,k+i+1),(i,k+i+1,i+1))],tm())
        per.rigid(cap,'head')
    if name=='bob':
        c=top(per,v,J,.13,.70,.026,5,pads=.058,flare=.012,neck=(-.030,.036)); W1=(.93,.92,.89); rng=lambda a,b:(lambda p,w:armband(p,J,a,b)); nl=cKDTree(c.p[max(loops(c.f),key=lambda L:c.p[L][:,1].mean())]); c.color([(lambda p,w:.015-nl.query(p)[0],W1,0.0),(rng(.59,.81),W1,0.0)],T1)
        pants(per,v,J,.016,loose=.014).color([],(.20,.21,.24),0.0); shoes(per,v,J,(.13,.14,.16),(.88,.87,.84),lace=(.85,.85,.83)); hair(per,v,J,ey,HC,.014,rough=.0022,front=.074); [skin_arm(per,v,J,s,.30,.66) for s in 'lr']
        def bf(p,w):
            a=np.abs(np.arctan2(p[:,0]-hx[0],-(p[:,2]-hx[2]-.01)))/np.pi; tp=mouth+np.interp(a,[0,.07,.13,.20,.33,.42,.47,.56],[.0165,.0165,.0130,.014,.034,.072,.082,.080]); lo=mouth-np.interp(a,[0,.10,.25,.40,.50],[.066,.068,.060,.030,-.010]); hole=np.sqrt(((p[:,0]-hx[0])/.0265)**2+((p[:,1]-(mouth-.0035))/.0100)**2)-1; return np.minimum(np.minimum(np.minimum(tp-p[:,1],p[:,1]-lo),np.where(p[:,2]<hx[2]-.06,hole*.012,.3)),np.where(a>.485,-.3,.3))
        p,f2,w=piece(v,HNF,bf); n=normals(p,f2); b=np.unique(np.array(open_edges(f2)).reshape(-1)); o=np.full(len(p),.0125); o+=.010*ss(mouth-.02,mouth-.06,p[:,1]); o[b]=.002; p=relax(p+n*o[:,None],f2,4); P,t=decimate(p,f2,.34); r=np.random.default_rng(5); n=normals(P,t); P=P+n*(r.normal(0,.0016,len(P)))[:,None]; w=np.zeros((len(P),21)); w[:,4]=1; per.add(P,t,w,np.clip(np.array(HC)*(1+.13*r.normal(size=(len(P),1))),0,1),0,'white')
        per.rigid(lambda q:q.lathe([(.106,-.017),(.1115,-.015),(.1130,0),(.1115,.015),(.106,.017)],(hx[0],ey+.056,hx[2]-.004),tm(),24,squash=(.945,1.22),pitch=5),'head')
        at.text('BIG BOB',0,ny-.085,.062,'anton',(.96,.95,.92),0.0,True)
    if name=='tucker':
        c=top(per,v,J,.095,1.95,.024,6,puff=.014,flare=.006,neck=(-.020,.040)); c.color([(lambda p,w:np.maximum(np.where(armt(p,w,J)>-1,-.3,hy-.095+.050-p[:,1]),at_(1.74)(p,w)),(.70,.70,.70),1.0)],T1)
        pants(per,v,J,.015,cuff=.068,loose=.004).color([(lambda p,w:.068+.040-p[:,1],(.13,.14,.16),0.0)],(.19,.20,.23),0.0); shoes(per,v,J,(.86,.86,.88),(.95,.35,.20),toe=(.95,.95,.96),lace=(.95,.35,.20)); hair(per,v,J,ey,HC,.006,front=.066)
        at.fill([(-.15,hy+.155),(.15,hy+.155),(.19,hy+.005),(-.19,hy+.005)],(.86,.86,.86),1.0); at.line([(-.15,hy+.155),(.15,hy+.155)],c=.45,w=2); [at.line([(x*.15,hy+.155),(x*.19,hy+.005)],c=.45,w=2) for x in (-1,1)]
        cy=ey-.010; oval=lambda p,w:np.where(p[:,2]<hx[2]+.012,(np.sqrt(((p[:,0]-hx[0])/.080)**2+((p[:,1]-cy)/.112)**2)-1)*.08,.3); p,f2,w=piece(v,HNF,lambda p,w:np.minimum(oval(p,w),p[:,1]-(ny-.060))); n=normals(relax(p,f2,30),f2); up=ss(cy-.10,cy+.02,p[:,1]); o=.020+.020*up+.024*ss(hx[2]-.03,hx[2]+.05,p[:,2])+.016*np.exp(-((p[:,1]-(ey-.02))/.045)**2)*ss(.055,.080,np.abs(p[:,0]-hx[0])); p=relax(p+n*o[:,None],f2,34); p[:,2]+=.012*ss(hx[2]-.05,hx[2]+.06,p[:,2]); p,f2=decimate(p,f2,.16); w=np.zeros((len(p),21)); lo=ss(cy-.045,cy-.125,p[:,1]); w[:,4]=1-lo*.62; w[:,3]=lo*.30; w[:,2]=lo*.32
        L=max(loops(f2),key=lambda L:-p[L][:,2].mean()); q=p[L]; n=normals(p,f2); per.add(p,f2,w,T1,1.0,'white'); per.add(p-n*.010,f2[:,::-1],w,(.42,.42,.42),1.0,'white'); k=len(L); g=np.array([(q[(i-1)%k]+q[i]*2+q[(i+1)%k])/4 for i in range(k)]); g=np.array([(g[(i-1)%k]+g[i]*2+g[(i+1)%k])/4 for i in range(k)]); i0=len(per.parts); per.rigid(lambda s_:s_.tube(np.concatenate([g,g[:2]]),.0088,tm(),6,False),'head'); a=per.parts[-1]; lo=ss(cy-.045,cy-.125,a['p'][:,1]); W=np.zeros((len(a['p']),21)); W[:,4]=1-lo*.62; W[:,3]=lo*.30; W[:,2]=lo*.32; a['w']=W
        bv=cloth_bvh(c)
        for x in (-1,1): pts=[on(bv,(x*(.040+.006*i),ny-.035-.034*i,-.5),(0,0,1),.004) for i in range(6)]; pts=[q for q in pts if q is not None]; per.rigid(lambda q:(q.tube(pts,.0036,M('plain','e9e6de'),6),q.tube([pts[-1],pts[-1]-[0,.018,0]],.0048,M('metal','9a9a9a'),6)),'chest')
        fz=v[np.unique(HEADF)]; fz=fz[(np.abs(fz[:,1]-(ey+.004))<.012)&(np.abs(fz[:,0]-hx[0])<.06)][:,2].min()
        def shades(q):
            bk=M('plain','0b0c0f',gloss=1); fr=M('plain','17181c',gloss=.4); out=[(math.cos(a)*.0275*(1 if math.cos(a)>0 else 1),math.sin(a)*(.0195 if math.sin(a)<0 else .0165)) for a in np.linspace(0,2*np.pi,17)[:-1]]; out=[(math.copysign(abs(x/.0275)**.62*.0275,x),math.copysign(abs(y/.0185)**.62*.0185,y)) for x,y in out]
            for x in (-1,1): q.poly(out,.004,bk,(hx[0]+x*.0335,ey+.000,fz-.0035+.0075*0),yaw=-x*9); q.tube([(hx[0]+x*.059,ey+.010,fz+.004),(hx[0]+x*.083,ey+.010,fz+.040),(hx[0]+x*.087,ey+.006,hx[2]-.012)],.0028,fr,6)
            q.box((.018,.006,.005),(hx[0],ey+.009,fz-.004),fr,0); [q.box((.058,.0055,.006),(hx[0]+x*.0335,ey+.0175,fz-.0045),fr,0,yaw=-x*9) for x in (-1,1)]
        per.rigid(shades,'head')
    if name=='james':
        c=top(per,v,J,.20,1.95,.023,6,puff=.010,flare=.022,neck=(-.035,.030)); c.color([(at_(1.80),(.62,.62,.62),1.0)],T1); collar(per,c,J,.044,.004,(.80,.80,.80),flare=.010)
        pants(per,v,J,.014,cuff=.062,loose=.010).color([],(.55,.48,.36),0.0); shoes(per,v,J,(.36,.25,.17),(.16,.13,.11),.055,lace=(.62,.55,.40)); hair(per,v,J,ey,HC,.009,under=.046,back=-.095)
        for s in 'lr': k=1 if s=='r' else -1; a,b=J[I_('thigh_'+s)],J[I_('shin_'+s)]; per.rigid(lambda q:(q.box((.030,.150,.125),(a[0]*.42+b[0]*.58+k*.083,a[1]*.42+b[1]*.58,a[2]*.42+b[2]*.58+.004),M('plain','8c7a5b'),.010,roll=k*6),q.box((.036,.040,.130),(a[0]*.42+b[0]*.58+k*.078,a[1]*.42+b[1]*.58+.062,a[2]*.42+b[2]*.58+.004),M('plain','7d6d50'),.008,roll=k*6)),'thigh_'+s)
        at.line([(.018,hy-.19),(.018,ny+.02)],c=.4,w=2); [at.line([(x*.06,hy+.04),(x*.19,hy+.04),(x*.19,hy-.10),(x*.06,hy-.10),(x*.06,hy+.04)],c=.5,w=2) for x in (-1,1)]; [at.line([(x*.055,ny-.10),(x*.145,ny-.10),(x*.145,ny-.21),(x*.055,ny-.21),(x*.055,ny-.10)],c=.55,w=2) for x in (-1,1)]; [at.line([(x*.055,ny-.125),(x*.145,ny-.125)],c=.6,w=1) for x in (-1,1)]; at.line([(-.2,hy+.075),(.2,hy+.075)],c=.5,w=3); at.line([(-.2,hy+.075),(.2,hy+.075)],True,.5,3)
        for i in range(5): at.fill([(-.004,hy-.10+i*.13),(.016,hy-.10+i*.13),(.016,hy-.080+i*.13),(-.004,hy-.080+i*.13)],(.25,.22,.2),0.0)
        def hat(q): c=(hx[0],ey+.050,hx[2]-.004); cl=M('plain','6f6a52'); q.lathe([(.153,-.036),(.112,-.006),(.1085,.006),(.104,.052),(.092,.076),(.045,.084),(0,.085)],c,cl,26,squash=(.95,1.10)); q.lathe([(0,.0),(.108,-.007),(.152,-.039)],c,M('plain','4d4938'),26,squash=(.95,1.10)); q.lathe([(.1105,.002),(.1100,.019)],c,tm(),26,squash=(.95,1.10))
        per.rigid(hat,'head')
        def warmer(q):
            for i,(r,y,rr_) in enumerate(((.072,.030,.022),(.076,.004,.024),(.082,-.022,.024))): q.tube([(hx[0]+r*math.cos(a),ny+.018+y+.005*math.sin(a*2+i),J[3][2]-.010+r*1.12*math.sin(a)) for a in np.linspace(0,6.283,21)],rr_,M('plain',['39424a','414b54','39424a'][i]),8,False)
        per.rigid(warmer,'neck'); a=per.parts[-1]; a['w'][:]=0; a['w'][:,3]=.55; a['w'][:,2]=.45; bv=cloth_bvh(c)
        def pack(q):
            z=on(bv,(0,ny-.23,.6),(0,0,-1),0)[2]+.070; m=M('plain','5a5040'); q.box((.29,.38,.15),(hx[0],ny-.23,z),m,.045); q.box((.24,.17,.07),(hx[0],ny-.30,z+.095),M('plain','4d4536'),.028); q.box((.30,.10,.165),(hx[0],ny-.055,z),M('plain','4d4536'),.035); [q.box((.022,.05,.008),(hx[0]+x*.07,ny-.115,z+.083),M('plain','26221c'),.002) for x in (-1,1)]; q.tube([(hx[0]-.16,ny-.43,z),(hx[0]+.16,ny-.43,z)],.050,M('plain','6d7560'),12); q.box((.055,.030,.010),(hx[0],ny-.24,z+.133),tm(),.003)
            for x in (-1,1):
                o=np.array([x*.112,ny-.150,J[2][2]]); pts=[on(bv,o+np.array([x*.018*max(0,math.cos(math.radians(g)-1.2)),0,0])+np.array([0,math.sin(math.radians(g))*.5,-math.cos(math.radians(g))*.5]),(0,-math.sin(math.radians(g)),math.cos(math.radians(g))),.007) for g in np.linspace(-38,128,12)]; pts=[p for p in pts if p is not None]; k=len(pts); pts=np.array(pts); t=np.gradient(pts,axis=0); t/=np.linalg.norm(t,axis=1,keepdims=True); cn=pts-o; cn[:,0]=0; cn/=np.linalg.norm(cn,axis=1,keepdims=True); sd=np.cross(cn,t); sd/=np.linalg.norm(sd,axis=1,keepdims=True); mt=M('plain','3a3428'); V=np.concatenate([pts+sd*.021,pts-sd*.021]); tr=[t_ for i in range(k-1) for t_ in ((i,i+1,k+i+1),(i,k+i+1,k+i))]; n=np.concatenate([cn,cn]); q.tris(V,n,[(0,0)]*(2*k),tr,mt); q.tris(V,n,[(0,0)]*(2*k),[t_[::-1] for t_ in tr],mt)
        per.rigid(pack,'chest')
    if name=='carl':
        GR=(.36,.38,.42); sl=garment(per,v,lambda p,w:np.where(armt(p,w,J)>-1,np.minimum(armt(p,w,J)+.12,1.95-armt(p,w,J))*.25,-.3),lambda p,w:.016+.010*w[:,B('fore_l','fore_r')].sum(1),4); sl.color([(at_(1.76),(.24,.25,.28),0.0)],GR,0.0)
        c=top(per,v,J,.070,.02,.031,5,pads=.004,flare=.004,neck=(-.022,.036)); c.color([],T1); collar(per,c,J,.050,.012,(.72,.72,.72),flare=.0)
        pants(per,v,J,.015,cuff=.060,loose=.010).color([],(.25,.28,.22),0.0); shoes(per,v,J,(.46,.32,.19),(.15,.13,.12),.055,lace=(.80,.72,.52)); hair(per,v,J,ey,HC,.007,under=.030,back=-.088)
        for i in range(9): y=hy-.055+i*.072; [at.line([(-.196,y),(-.10,y-.004),(.10,y-.004),(.196,y)],b,.55,2) for b in (False,True)]
        at.line([(0,hy-.07),(0,ny+.04)],c=.25,w=3); [at.line([(x*.012,hy-.07),(x*.012,ny+.04)],c=.65) for x in (-1,1)]; [at.line([(x*.085,hy+.115),(x*.155,hy+.020)],c=.30,w=3) for x in (-1,1)]
        for s in 'lr': k=1 if s=='r' else -1; a,b=J[I_('thigh_'+s)],J[I_('shin_'+s)]; per.rigid(lambda q:(q.box((.026,.150,.125),(a[0]*.45+b[0]*.55+k*.090,a[1]*.45+b[1]*.55,a[2]*.45+b[2]*.55+.004),M('plain','3f4638'),.010,roll=k*6),q.box((.032,.040,.130),(a[0]*.45+b[0]*.55+k*.085,a[1]*.45+b[1]*.55+.062,a[2]*.45+b[2]*.55+.004),M('plain','363c30'),.008,roll=k*6)),'thigh_'+s)
        def beanie(q):
            c=(hx[0],ey+.052,hx[2]-.004); R=.1085; sq=(.94,1.10); q.lathe([(R*.98,-.024),(R*1.035,-.022),(R*1.065,-.012),(R*1.065,.014),(R*1.035,.024),(R*1.0,.025)],c,tm(),28,squash=sq); q.lathe([(R*1.005,.018),(R*1.0,.040),(R*.93,.070),(R*.74,.098),(R*.44,.116),(R*.14,.122),(0,.1225)],c,tm(),28,squash=sq)
            for i in range(28): a=(i+.5)*2*math.pi/28; q.box((.0035,.034,.003),(c[0]+R*1.066*sq[0]*math.cos(a),c[1]+.001,c[2]+R*1.066*sq[1]*math.sin(a)),M('plain','d8d8d8',glow=1.0),0,yaw=90-math.degrees(a))
        per.rigid(beanie,'head'); hb=BVHTree.FromPolygons([tuple(q) for q in v],[tuple(int(x) for x in t) for t in HEADF])
        def tash(q):
            for x in (-1,1):
                pts=[]
                for i,u in enumerate(np.linspace(.02,1,7)): xx=hx[0]+x*.036*u; yy=mouth+.0135-.0115*u**1.7; h=on(hb,(xx,yy,hx[2]-.4),(0,0,1),.0030); pts.append(h if h is not None else np.array([xx,yy,hx[2]-.10]))
                q.tube(pts,[.0066,.0074,.0076,.0070,.0058,.0042,.0018],M('plain','%02x%02x%02x'%tuple(int(255*z) for z in HC)),8)
        per.rigid(tash,'head')
        def belt(q):
            y=hy+.002; bv=cloth_bvh(c)
            for k,(x,z0) in enumerate(((-1,-.10),(-1,-.045))):   # two bottles on the left
                h=on(bv,(-.6,hy-.03,J[0][2]+z0),(1,0,0),.026); h=np.array([-.21,hy-.03,J[0][2]+z0]) if h is None else h; q.box((.050,.085,.052),(h[0],h[1]-.030,h[2]),M('plain','4a4033'),.010); q.lathe([(0,0),(.0205,0),(.0205,.040),(.0110,.066),(.0095,.090),(.0115,.092),(.0115,.098),(0,.099)],(h[0],h[1]-.008,h[2]),M('plain',['5c3f1a','2f4a30'][k],gloss=.8),12); q.tube([(h[0],h[1]+.088,h[2]),(h[0]-.004,h[1]+.104,h[2]),(h[0]-.013,h[1]+.102,h[2]+.004)],.0052,M('plain','cfc8b6'),6)
            for i in range(3):   # fat rounds on the right
                h=on(bv,(.6,hy-.030,J[0][2]-.105+i*.050),(-1,0,0),.020); h=np.array([.21,hy-.03,J[0][2]-.105+i*.05]) if h is None else h; q.box((.044,.050,.046),(h[0],h[1]-.012,h[2]),M('plain','3a3428'),.008); q.lathe([(0,0),(.0165,0),(.0165,.040),(.0120,.056),(.0050,.063),(0,.064)],(h[0],h[1]-.002,h[2]),M('plain','c9a227',gloss=.5),12)
        per.rigid(belt,'hips')
    return per.finish(J,at.img())
def arms(name):
    """the same sleeves and hands again, finer, for the first person view"""
    H,mu,we=SPECS[name]; v=body(mu,min(we,1.1),[]); v,J=frame(v,H); per=Person('arms_'+name); at=Atlas({'jim':1,'bob':2,'tucker':3,'james':4,'carl':5}[name])
    glove=(.16,.17,.19); on_=lambda t:(lambda p,w:(armt(p,w,J)-t)*.25)
    for s in 'lr': P,t,w,fw=hand_part(v,s,1.0); per.add(P,t,w,glove if name=='james' else SK,0 if name=='james' else .5,'white',fw=fw); np.savez('/home/claude/art/out/hand_%s_%s.npz'%(name,s),P=P,T=t,W=fw[:,:15] if s=='l' else fw[:,15:],J=J[[8 if s=='l' else 12]+list(range(21,36) if s=='l' else range(36,51))])
    if name=='bob':
        for s in 'lr': skin_arm(per,v,J,s,1.0,.2)
    else:
        off,puff,frm,c1={'jim':(.019,.012,1.72,.56),'tucker':(.024,.014,1.74,.70),'james':(.023,.010,1.80,.62),'carl':(.018,.010,1.76,.80)}[name]
        c=garment(per,v,lambda p,w:np.where(armt(p,w,J)>-1,np.minimum(armt(p,w,J)-.12,1.95-armt(p,w,J))*.25,-.3),lambda p,w:off+puff*w[:,B('fore_l','fore_r')].sum(1),4); c.color([(on_(frm),(c1,)*3,1.0)],(1,1,1)) if name!='carl' else c.color([(on_(frm),(.24,.25,.28),0.0)],(.36,.38,.42),0.0)
    return per.finish(J,at.img())
if __name__=='__main__':
    for n in (sys.argv[1:] or ['jim','bob','tucker','james','carl']):
        make(n); make(n,True); arms(n)
