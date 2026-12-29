"""Building blocks for the city: walls with openings, rounded boxes, turned shapes, lamps, solid boxes.
Same axes as the game: x right, y up, z towards the viewer. Units are meters."""
import numpy as np, json, math, contextlib
META=json.load(open('/home/claude/art/tex/meta.json'))
LAYER={l['name']:i for i,l in enumerate(META['layers'])}
METERS=[l['meters'] for l in META['layers']]; GLOSS=[l['gloss'] for l in META['layers']]; AVG=np.array([l['avg'] for l in META['layers']])
SURF=dict(concrete=0,wood=1,tile=2,carpet=3,grass=4,metal=5,glass=6,dirt=7,soft=8)
def lin(c): c=np.asarray(c,float); return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def hexc(h): return np.array([int(h[i:i+2],16)/255 for i in (0,2,4)])
def rot(yaw=0,pitch=0,roll=0):
    cy,sy=math.cos(yaw),math.sin(yaw); cp,sp=math.cos(pitch),math.sin(pitch); cr,sr=math.cos(roll),math.sin(roll)
    return np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])@np.array([[1,0,0],[0,cp,-sp],[0,sp,cp]])@np.array([[cr,-sr,0],[sr,cr,0],[0,0,1]])
class Mat:
    """what a surface looks like: texture, tint, shine, glow"""
    def __init__(s,tex='plain',tint='ffffff',gloss=None,glow=0.0,turn=False,scale=1.0):
        s.layer=LAYER[tex]; s.tint=lin(hexc(tint)) if isinstance(tint,str) else np.asarray(tint,float); s.gloss=GLOSS[s.layer] if gloss is None else gloss; s.glow=glow; s.turn=turn; s.m=METERS[s.layer]*scale; s.name=tex
    def but(s,**k): m=Mat.__new__(Mat); m.__dict__.update(s.__dict__); [setattr(m,a,(lin(hexc(b)) if a=='tint' and isinstance(b,str) else b)) for a,b in k.items()]; return m
_m={}
def M(tex='plain',tint='ffffff',**k):
    key=(tex,tint,tuple(sorted(k.items())))
    if key not in _m: _m[key]=Mat(tex,tint,**k)
    return _m[key]
# how strong lamps are per interior (ground floor, upstairs), tuned with lamps_check.py so every room is bright enough to play in
LAMPK={'redhouse_in':(15.5,15.5),'bluehouse_in':(15.5,15.5),**{q+'_in':(15.5,15.5) for q in ('redleft','redright','blueleft','blueright')},'diner_in':(4.0,4.0),'market_in':(4.0,4.0),'books_in':(8.6,7.2),'records_in':(10.0,3.3),'coffee_in':(9.8,9.8)}
PART=2048      # a hit box that only stops bullets, GameConst.LAYER_PART
class Bucket:
    owner=0        # which thing the next corners belong to, see Scene.thing
    def __init__(s): s.who=[];s.obj=[];s.p=[];s.n=[];s.uv=[];s.l2=[];s.tint=[];s.data=[];s.idx=[];s.count=0
    def add(s,p,n,uv,tint,layer,gloss,glow,tris,l2=None,wind=0.0):
        k=len(p); s.who.append((s.owner,s.count,k)); s.obj.append(np.full(k,len(s.obj),np.int32)); s.p.append(np.asarray(p,np.float32)); s.n.append(np.asarray(n,np.float32)); s.uv.append(np.asarray(uv,np.float32))
        s.tint.append(np.broadcast_to(np.asarray(tint,np.float32),(k,3)).copy()); d=np.zeros((k,4),np.float32); d[:,0]=layer; d[:,1]=gloss; d[:,2]=glow; d[:,3]=wind; s.data.append(d)
        s.l2.append(np.zeros((k,3),np.float32)-1 if l2 is None else np.asarray(l2,np.float32)); s.idx.append(np.asarray(tris,np.int32).reshape(-1,3)+s.count); s.count+=k
class Scene:
    def __init__(s):
        s.chunks={}; s.chunk='main'; s.T=[np.eye(4)]; s.solids=[]; s.rails=[]; s.doors=[]; s.panes=[]; s.openings=[]; s.lamps=[]; s.charts=[]; s.leafcards=[]; s.spots={}; s.density=12.0; s.rng=np.random.default_rng(1); s.solid_on=True; s.sheet=META['signs']; s.hulls=[]; s.plain=False; s.water=None; s.wet=[]; s.no_room=[]; s.creek=[]; s.crossings=[]; s.lookouts=0.0; s.alike=False; s.things=[]; s.own=0; s.solid_own=[]; s.pane_own=[]; s.pools=[]; s.soot=[]; s.smolder=[]; s.burnt=None
    # --- where things go
    @contextlib.contextmanager
    def at(s,x=0,y=0,z=0,yaw=0,pitch=0,roll=0,scale=1.0):
        m=np.eye(4); m[:3,:3]=rot(math.radians(yaw),math.radians(pitch),math.radians(roll))*scale; m[:3,3]=(x,y,z); s.T.append(s.T[-1]@m)
        try: yield
        finally: s.T.pop()
    @contextlib.contextmanager
    def into(s,name):
        old=s.chunk; s.chunk=name
        try: yield
        finally: s.chunk=old
    @contextlib.contextmanager
    def ghost(s):
        old=s.solid_on; s.solid_on=False
        try: yield
        finally: s.solid_on=old
    def bucket(s,kind):
        c=s.chunks.setdefault(s.chunk,{}); b=c.setdefault(kind,Bucket()); b.owner=s.own; return b
    @contextlib.contextmanager
    def thing(s,kind,**info):
        """all that is made in here is one thing of its own: something that can break (see Breakable.KINDS in the game), or a vehicle.
        Inside of another thing it's just a part of that one"""
        if s.own: yield; return
        s.things.append(dict(kind=kind,T=s.T[-1].copy(),chunk=s.chunk,**info)); s.own=len(s.things)
        try: yield
        finally: s.own=0
    def tp(s,p): m=s.T[-1]; return np.asarray(p,float)@m[:3,:3].T+m[:3,3]
    def tn(s,n): r=s.T[-1][:3,:3]; v=np.asarray(n,float)@r.T; return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
    def yaw(s): r=s.T[-1][:3,:3]; return math.atan2(r[0,2],r[2,2])
    # --- raw triangles, lit per corner
    def tris(s,p,n,uv,tri,mat,kind='prop',tint=None,wind=0.0):
        if s.burnt is not None:      # whatever it was, now it's rust and soot
            v=np.asarray(p,float).reshape(-1,3)+s.burnt.uniform(-.2,.2); q=.5+.30*np.sin(v[:,0]*5.3+v[:,1]*3.1)*np.sin(v[:,2]*2.3+1.1)+.26*np.sin(v[:,2]*6.1+v[:,1]*4.7)*np.cos(v[:,0]*3.7)+s.burnt.uniform(-.14,.14); q=np.clip((q-.36)/.28,0,1)[:,None]; q=q*q*(3-2*q)
            a=np.clip((np.sin(v[:,0]*4.1+v[:,2]*2.9+2)*np.sin(v[:,2]*3.7-v[:,0]*2.2)-.05)*2.2,0,1)[:,None]*np.clip(np.broadcast_to(np.asarray(n,float).reshape(-1,3),v.shape)[:,1:2]*1.5-.5,0,1)      # ash on top
            c=np.array([.055,.050,.048])*(1-q)+np.array([.45,.29,.22])*q; c=c*(1-a)+np.array([.85,.78,.72])*a; w=M('metal_worn')
            if mat.gloss>=.8: c=np.full((len(v),3),.012)      # no glass anymore: it's dark in there
            s.bucket(kind).add(s.tp(p),s.tn(n),np.asarray(uv,float)*(mat.m/w.m),c,w.layer,.03,0.0,tri); return
        s.bucket(kind).add(s.tp(p),s.tn(n),uv,mat.tint if tint is None else tint,mat.layer,mat.gloss,mat.glow,tri,wind=wind or getattr(mat,'team',0.0))
    # --- big flat faces with their own piece of the light map
    def face(s,o,u,v,w,h,mat,holes=(),density=None,uvo=(0,0),kind='wall',split=None):
        """o = corner, u/v = unit directions, normal = u x v. holes = (u0,v0,u1,v1) cut out. Returns the chart so decals can share it."""
        if w<=.001 or h<=.001: return None
        o,u,v=(np.asarray(q,float) for q in (o,u,v)); d=density or s.density; O=s.tp(o); r=s.T[-1][:3,:3]; U=u@r.T; V=v@r.T; N=np.cross(U,V); N/=np.linalg.norm(N)
        chart={'id':len(s.charts),'o':O,'u':U,'v':V,'n':N,'w':w,'h':h,'d':d,'chunk':s.chunk}; s.charts.append(chart)
        s._cells(chart,mat,holes,uvo,kind); return chart
    def _cells(s,ch,mat,holes,uvo,kind,lift=0.0,area=None):
        w,h=ch['w'],ch['h']; a0,b0,a1,b1=area or (0,0,w,h); H=[(max(a0,x0),max(b0,y0),min(a1,x1),min(b1,y1)) for x0,y0,x1,y1 in holes]; H=[q for q in H if q[2]-q[0]>.001 and q[3]-q[1]>.001]
        us=sorted({round(q,4) for q in [a0,a1]+[q[0] for q in H]+[q[2] for q in H]}); vs=sorted({round(q,4) for q in [b0,b1]+[q[1] for q in H]+[q[3] for q in H]})
        P=[];T2=[];TR=[];
        for i in range(len(us)-1):
            j=0
            while j<len(vs)-1:
                def solid(jj): cu,cv=(us[i]+us[i+1])/2,(vs[jj]+vs[jj+1])/2; return not any(x0<cu<x1 and y0<cv<y1 for x0,y0,x1,y1 in H)
                if not solid(j): j+=1; continue
                k=j
                while k+1<len(vs)-1 and solid(k+1): k+=1
                b=len(P); P+=[(us[i],vs[j]),(us[i+1],vs[j]),(us[i+1],vs[k+1]),(us[i],vs[k+1])]; TR+=[(b,b+1,b+2),(b,b+2,b+3)]; j=k+1
        if not P: return
        q=np.array(P); p=ch['o']+q[:,:1]*ch['u']+q[:,1:]*ch['v']+ch['n']*lift; uv=(q+np.asarray(uvo))/mat.m
        if mat.turn: uv=uv[:,::-1]
        l2=np.concatenate([np.full((len(q),1),ch['id']),q],1)
        s.bucket(kind).add(p,np.broadcast_to(ch['n'],p.shape),np.stack([uv[:,0],-uv[:,1]],1),mat.tint,mat.layer,mat.gloss,mat.glow,TR,l2,wind=1.0 if lift else 0.0)
    def decal(s,ch,u0,v0,u1,v1,mat,lift=.006,uvo=(0,0)):
        """paint on an existing face; uses that face's light"""
        s._cells(ch,mat,(),uvo,'wall',lift,(u0,v0,u1,v1))
    def floor(s,x0,z0,x1,z1,y,mat,holes=(),density=None,uvo=(0,0)):
        return s.face((x0,y,z1),(1,0,0),(0,0,-1),x1-x0,z1-z0,mat,[(a-x0,z1-d,c-x0,z1-b) for a,b,c,d in holes],density,uvo)
    def ceil(s,x0,z0,x1,z1,y,mat,holes=(),density=None):
        return s.face((x0,y,z0),(1,0,0),(0,0,1),x1-x0,z1-z0,mat,[(a-x0,b-z0,c-x0,d-z0) for a,b,c,d in holes],density)
    # --- solid boxes players and bullets hit
    def solid(s,c,size,yaw=0,pitch=0,layer=1,surf='concrete'):
        if not s.solid_on: return
        s.solid_own.append(s.own); p=s.tp(c); s.solids.append([*p,size[0]/2,size[1]/2,size[2]/2,s.yaw()+math.radians(yaw),math.radians(pitch),layer,SURF[surf]])
    def hull(s,pts,layer=1,surf='concrete'):
        """a solid piece of any shape without dents, from its corners: ground with bends, roofs"""
        if s.solid_on: s.hulls.append((layer,SURF[surf],s.tp(np.asarray(pts,float).reshape(-1,3))))
    # --- rounded box with soft edges; long sides are split so light can change along them
    def box(s,size,c=(0,0,0),mat=None,bevel=.012,yaw=0,pitch=0,roll=0,solid=None,faces='xXyYzZ',cell=1.0):
        if s.plain or min(size)<.021 or max(size)<.10: bevel=0   # "plain": sharp edges, a fraction of the triangles
        H=[q/2 for q in size]; b=min(bevel,H[0]*.49,H[1]*.49,H[2]*.49); P=[];N=[];UV=[];TR=[]; key={}; m=mat.m; full=faces=='xXyYzZ' and b>1e-4
        I=[]
        for h in H: n=max(1,int(math.ceil((h-b)*2/cell-1e-6))); I.append(np.linspace(-(h-b),h-b,n+1))
        def vert(co,f,sg):  # co: value or None per axis (None = on face f)
            k=(tuple(-1 if q is None else round(q,5) for q in co),f,sg)
            if k in key: return key[k]
            p=[0,0,0]
            for a in range(3): p[a]=sg*H[a] if a==f else co[a]
            n=[0,0,0]; n[f]=sg
            uv=(-p[2]*sg,p[1]) if f==0 else ((p[0],-p[2]*sg) if f==1 else (p[0]*sg,p[1])); uv=(uv[1],uv[0]) if mat.turn else uv
            key[k]=len(P); P.append(p); N.append(n); UV.append((uv[0]/m,-uv[1]/m)); return key[k]
        for f in range(3):
            a,c2=[(1,2),(2,0),(0,1)][f]
            for sg in (-1,1):
                if ('xyz' if sg<0 else 'XYZ')[f] not in faces: continue
                A,B=I[a],I[c2]
                for i in range(len(A)-1):
                    for j in range(len(B)-1):
                        def v(u,w): co=[None]*3; co[a]=u; co[c2]=w; return vert(co,f,sg)
                        q=[v(A[i],B[j]),v(A[i+1],B[j]),v(A[i+1],B[j+1]),v(A[i],B[j+1])]; q=q if sg>0 else q[::-1]; TR+=[(q[0],q[1],q[2]),(q[0],q[2],q[3])]
        if full:
            for f,g in ((0,1),(1,2),(2,0)):
                e=3-f-g; E=I[e]
                for sf in (-1,1):
                    for sg in (-1,1):
                        for i in range(len(E)-1):
                            def v(face,w): co=[None]*3; co[f]=sf*I[f][-1]; co[g]=sg*I[g][-1]; co[e]=w; co[face]=None; return vert(co,face,sf if face==f else sg)
                            q=[v(f,E[i]),v(f,E[i+1]),v(g,E[i+1]),v(g,E[i])]; q=q[::-1] if sf*sg>0 else q; TR+=[(q[0],q[1],q[2]),(q[0],q[2],q[3])]
            for sx in (-1,1):
                for sy in (-1,1):
                    for sz in (-1,1):
                        S=(sx,sy,sz)
                        def v(face): co=[S[a]*I[a][-1] for a in range(3)]; co[face]=None; return vert(co,face,S[face])
                        q=[v(0),v(1),v(2)]; TR.append(tuple(q if sx*sy*sz>0 else q[::-1]))
        R=rot(math.radians(yaw),math.radians(pitch),math.radians(roll)); P=np.array(P,float)@R.T+np.asarray(c,float); N=np.array(N,float)@R.T
        s.tris(P,N,UV,TR,mat)
        if solid: s.solid(c,size,yaw,pitch,surf=solid)
    # --- shapes turned around an upright axis. profile = [(radius,height)...] from bottom to top
    def lathe(s,prof,c=(0,0,0),mat=None,seg=16,smooth=True,yaw=0,pitch=0,roll=0,squash=(1,1),kind='prop'):
        pr=np.asarray(prof,float); k=len(pr); a=np.linspace(0,2*np.pi,seg+1); ca,sa=np.cos(a),np.sin(a); P=[];N=[];UV=[];TR=[]; m=mat.m
        dr=np.diff(pr,axis=0); sn=np.stack([dr[:,1],-dr[:,0]],1); sn/=np.maximum(np.linalg.norm(sn,axis=1,keepdims=True),1e-9); L=np.concatenate([[0],np.cumsum(np.linalg.norm(dr,axis=1))]); rm=max(pr[:,0].max(),.01)
        def ring(r,y,nr,ny,v):
            b=len(P); 
            for i in range(seg+1): P.append((r*ca[i]*squash[0],y,r*sa[i]*squash[1])); N.append((nr*ca[i],ny,nr*sa[i])); UV.append((a[i]*rm/m,-v/m))
            return b
        if smooth:
            vn=np.zeros((k,2)); vn[:-1]+=sn; vn[1:]+=sn; vn/=np.maximum(np.linalg.norm(vn,axis=1,keepdims=True),1e-9)
            for i in range(1,k-1):
                if sn[i-1]@sn[i]<.5: vn[i]=0
            rows=[]
            for i in range(k):
                if 0<i<k-1 and not vn[i].any(): rows.append((ring(*pr[i],*sn[i-1],L[i]),ring(*pr[i],*sn[i],L[i])))
                else: b=ring(*pr[i],*vn[i],L[i]); rows.append((b,b))
            pairs=[(rows[i][1],rows[i+1][0]) for i in range(k-1)]
        else: pairs=[(ring(*pr[i],*sn[i],L[i]),ring(*pr[i+1],*sn[i],L[i+1])) for i in range(k-1)]
        for i,(b0,b1) in enumerate(pairs):
            for j in range(seg):
                if pr[i+1][0]>1e-5: TR.append((b0+j,b1+j,b1+j+1))
                if pr[i][0]>1e-5: TR.append((b0+j,b1+j+1,b0+j+1))
        R=rot(math.radians(yaw),math.radians(pitch),math.radians(roll)); s.tris(np.array(P)@R.T+np.asarray(c,float),np.array(N)@R.T,UV,TR,mat,kind)
    def cyl(s,r,h,c=(0,0,0),mat=None,seg=14,r2=None,bevel=.01,solid=None,**k):
        """upright cylinder standing on c"""
        r2=r if r2 is None else r2; b=min(bevel,r*.4,r2*.4+1e-6,h*.4); s.lathe([(0,0),(r-b,0),(r,b),(r2,h-b),(max(r2-b,0),h),(0,h)],c,mat,seg,**k)
        if solid: q=max(r,r2)*1.77; s.solid((c[0],c[1]+h/2,c[2]),(q,h,q),surf=solid)
    def ball(s,r,c=(0,0,0),mat=None,seg=14,rings=8,squash=1.0,**k):
        t=np.linspace(-np.pi/2,np.pi/2,rings+1); s.lathe([(max(0,r*math.cos(q)),r*math.sin(q)*squash) for q in t],c,mat,seg,**k)
    def tube(s,pts,r,mat,seg=8,caps=True,kind='prop'):
        """round bar along a list of points; r can be a number or one per point"""
        p=np.asarray(pts,float); k=len(p); r=np.broadcast_to(np.asarray(r,float),(k,)); t=np.gradient(p,axis=0) if k>2 else np.repeat((p[-1]-p[0])[None],k,0); t/=np.linalg.norm(t,axis=1,keepdims=True)
        up=np.array([0,1,0]) if abs(t[0][1])<.9 else np.array([1,0,0]); a=np.linspace(0,2*np.pi,seg+1); P=[];N=[];UV=[];TR=[]; L=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]); x=np.cross(up,t[0]); x/=np.linalg.norm(x)
        for i in range(k):
            x=x-t[i]*(x@t[i]); x/=np.linalg.norm(x); y=np.cross(t[i],x)
            for q in a: n=x*math.cos(q)+y*math.sin(q); P.append(p[i]+n*r[i]); N.append(n); UV.append((q*max(r)/mat.m,-L[i]/mat.m))
        w=seg+1
        for i in range(k-1):
            for j in range(seg): b=i*w+j; TR+=[(b,b+1,b+w+1),(b,b+w+1,b+w)]
        if caps:
            for i,g in ((0,-1),(k-1,1)):
                b=len(P); P.append(p[i]); N.append(t[i]*g); UV.append((0,0))
                for j in range(seg+1): P.append(P[i*w+j]); N.append(t[i]*g); UV.append((0,0))
                for j in range(seg): TR.append((b,b+1+j,b+2+j) if g>0 else (b,b+2+j,b+1+j))
        s.tris(P,N,UV,TR,mat,kind)
    def quad(s,p,mat,kind='prop',uv=None,two=False,n=None):
        """one flat patch from 4 corners (counter-clockwise from the front)"""
        p=np.asarray(p,float); n0=np.cross(p[1]-p[0],p[3]-p[0]) if n is None else np.asarray(n,float); n0=n0/np.linalg.norm(n0)
        if uv is None: w=np.linalg.norm(p[1]-p[0])/mat.m; h=np.linalg.norm(p[3]-p[0])/mat.m; uv=[(0,0),(w,0),(w,-h),(0,-h)]; uv=[(b,a) for a,b in uv] if mat.turn else uv
        s.tris(p,[n0]*4,uv,[(0,1,2),(0,2,3)],mat,kind)
        if two: s.tris(p,[-n0]*4,uv,[(0,2,1),(0,3,2)],mat,kind)
    def poly(s,pts,depth,mat,c=(0,0,0),yaw=0,pitch=0,roll=0,side=None):
        """flat outline (x,y, counter-clockwise) pushed out along z, centered"""
        import cv2
        q=np.asarray(pts,float); k=len(q); side=side or mat; tri=ear(q); z=depth/2; R=rot(math.radians(yaw),math.radians(pitch),math.radians(roll)); C=np.asarray(c,float)
        for sg in (1,-1):
            P=np.concatenate([q,np.full((k,1),sg*z)],1); t=[(a,b,d) if sg>0 else (a,d,b) for a,b,d in tri]; uv=np.stack([q[:,0]*sg,-q[:,1]],1)/mat.m; s.tris(P@R.T+C,np.tile([0,0,sg],(k,1))@R.T,uv[:,::-1] if mat.turn else uv,t,mat)
        P=[];N=[];UV=[];TR=[]; l=0
        for i in range(k):
            a,b=q[i],q[(i+1)%k]; e=b-a; w=np.linalg.norm(e); n=(e[1]/max(w,1e-9),-e[0]/max(w,1e-9),0); j=len(P); P+=[(*a,-z),(*b,-z),(*b,z),(*a,z)]; N+=[n]*4; UV+=[(l/side.m,0),((l+w)/side.m,0),((l+w)/side.m,-depth/side.m),(l/side.m,-depth/side.m)]; TR+=[(j,j+1,j+2),(j,j+2,j+3)]; l+=w
        s.tris(np.array(P)@R.T+C,np.array(N)@R.T,UV,TR,side)
    def card(s,c,size,yaw,pitch,mat,wind=1.0,center=None,roll=0):
        """a card of leaves; light comes from the direction away from the middle of the tree"""
        h=size/2; R=rot(yaw,pitch,roll); P=np.array([(-h,-h,0),(h,-h,0),(h,h,0),(-h,h,0)])@R.T+np.asarray(c,float)
        N=np.tile(R[:,2],(4,1)) if center is None else P-np.asarray(center,float); N=N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-6)
        if size>=.95 and center is not None: s.leafcards.append((s.chunk,s.bucket('leaf').count,s.tp(np.asarray(center,float).reshape(1,3))[0],s.tp(P)))
        s.tris(P,N,[(0,1),(1,1),(1,0),(0,0)],[(0,1,2),(0,2,3)],mat,'leaf',wind=wind)
    def sign(s,name,w,c=(0,0,0),yaw=0,pitch=0,h=None,glow=0.0,back=None,thick=.02,roll=0):
        """a picture from the sign sheet on a thin board, facing +z"""
        if s.burnt is not None: return
        x,y,sw,sh=s.sheet[name]; S=META['sheet']; h=h or w*sh/sw; R=rot(math.radians(yaw),math.radians(pitch),math.radians(roll)); C=np.asarray(c,float); z=thick/2+.002
        P=np.array([(-w/2,-h/2,z),(w/2,-h/2,z),(w/2,h/2,z),(-w/2,h/2,z)]); uv=[(x/S,(y+sh)/S),((x+sw)/S,(y+sh)/S),((x+sw)/S,y/S),(x/S,y/S)]
        s.bucket('sign').add(s.tp(P@R.T+C),s.tn(np.tile([0,0,1.],(4,1))@R.T),uv,(1,1,1),0,.15,glow,[(0,1,2),(0,2,3)])
        if back is not None: s.box((w+.03,h+.03,thick),c,back,.005,yaw,pitch,roll)
    def glass(s,p,tint=(.75,.86,.9),two=True):
        p=np.asarray(p,float); n=np.cross(p[1]-p[0],p[3]-p[0]); n/=np.linalg.norm(n); s.bucket('glass').add(s.tp(p),s.tn([n]*4),[(0,0),(1,0),(1,1),(0,1)],tint,0,1,0,[(0,1,2),(0,2,3)])
    def pane(s,c,w,h,nx=1,ny=1,kind=0,bar=None):
        """a window that can be shot out. kind: 0 window with bars, 1 shop window, 2 small one up high. +z points outside"""
        s.pane_own.append(s.own); s.panes.append([*map(float,s.tp(c)),s.yaw(),w,h,nx,ny,kind,*(np.sqrt(np.clip(bar.tint,0,1)) if bar is not None else (.9,.9,.9))])
    def lamp(s,c,size,color='fff0d8',power=3.0,seen=True,mat=None):
        """a flat light facing down. power = brightness of the panel"""
        y=float(s.tp(c)[1]); k=LAMPK.get(s.chunk,(3.6,3.6)); power*=k[1] if y>3.8 else k[0]
        s.lamps.append({'p':s.tp(c),'x':size[0],'z':size[1],'yaw':s.yaw(),'c':lin(hexc(color))*power})
        if seen: s.quad([(c[0]-size[0]/2,c[1]+.003,c[2]-size[1]/2),(c[0]+size[0]/2,c[1]+.003,c[2]-size[1]/2),(c[0]+size[0]/2,c[1]+.003,c[2]+size[1]/2),(c[0]-size[0]/2,c[1]+.003,c[2]+size[1]/2)],M('plain',color,glow=1.0))
    def spot(s,group,x,y,z,yaw=0): p=s.tp((x,y,z)); s.spots.setdefault(group,[]).append([*map(float,p),s.yaw()+math.radians(yaw)])
    def door(s,x,z,w,h=2.1,yaw=0,style='wood',double=False,color='8a5a3a',y=0,out=-1,right=False): p=s.tp((x,y,z)); s.doors.append({'p':[float(q) for q in p],'out':out,'right':right,'yaw':s.yaw()+math.radians(yaw),'w':w,'h':h,'style':style,'double':double,'color':color})
def tidy(s):
    """leaves that would poke through walls go away, and triangles that face the wrong way get turned"""
    import bpy,mathutils
    from mathutils.bvhtree import BVHTree
    P=[];T=[];k=0
    for ch in s.chunks.values():
        if 'wall' in ch and ch['wall'].count: b=ch['wall']; p=np.concatenate(b.p); t=np.concatenate(b.idx); P.append(p); T.append(t+k); k+=len(p)
    P=np.concatenate(P); T=np.concatenate(T); bv=BVHTree.FromPolygons([tuple(map(float,q)) for q in P],[tuple(map(int,q)) for q in T]); bad={}; n=0
    for ch,first,c,q in s.leafcards:
        for v in q:
            d=v-c; L=float(np.linalg.norm(d)); 
            if L<1e-3: continue
            h=bv.ray_cast(mathutils.Vector(c.astype(float)),mathutils.Vector((d/L).astype(float)),L+.03)
            if h[0] is not None: bad.setdefault(ch,set()).add(first); n+=1; break
    for ch,f in bad.items(): b=s.chunks[ch]['leaf']; b.idx=[t for t in b.idx if int(t.min()) not in f]
    turned=0
    for ch in s.chunks.values():
        for kind,b in ch.items():
            if kind in ('leaf','glass') or not b.count: continue
            p=np.concatenate(b.p).astype(float); nn=np.concatenate(b.n).astype(float)
            for i,t in enumerate(b.idx):
                g=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]); w=(g*nn[t].sum(1)).sum(1)<0
                if w.any(): t=t.copy(); t[w]=t[w][:,[0,2,1]]; b.idx[i]=t; turned+=int(w.sum())
    print('leaf cards removed',n,'of',len(s.leafcards),' triangles turned',turned)
def ear(q):
    """cut a simple outline into triangles"""
    k=len(q); I=list(range(k)); out=[]
    def area(a,b,c): return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
    g=0
    while len(I)>3 and g<4000:
        g+=1; ok=False
        for i in range(len(I)):
            a,b,c=I[i-1],I[i],I[(i+1)%len(I)]
            if area(q[a],q[b],q[c])<=1e-12: continue
            if any(area(q[a],q[b],q[p])>=-1e-12 and area(q[b],q[c],q[p])>=-1e-12 and area(q[c],q[a],q[p])>=-1e-12 for p in I if p not in (a,b,c)): continue
            out.append((a,b,c)); I.pop(i); ok=True; break
        if not ok: break
    if len(I)==3: out.append(tuple(I))
    return out
