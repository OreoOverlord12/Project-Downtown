"""Ground that isn't made of right angles: lawns, roads with bends, sidewalks, a creek with banks and water, bridges over it.

Everything flat is cut along the same lines (see Land.cut), so two neighbours always share their corners and no gaps show.
Two heights: roads are at 0, everything else is at G. People, bullets and bots get pieces without dents (Scene.hull), with
exactly the same shape as what you see."""
from kit import *
import shapely
from shapely.geometry import Polygon, LineString, Point, box
from shapely.ops import unary_union, polygonize, substring
G=.12          # how much higher the lawns are than the roads
DEEP=.6        # how thick the ground is
CLIP=4
def bend(pts,n=24):
    """a line through all these points without corners"""
    p=[np.array(a,float) for a in pts]
    if len(p)==2: return LineString(pts)
    q=[2*p[0]-p[1]]+p+[2*p[-1]-p[-2]]; out=[]
    for i in range(1,len(q)-2):
        a,b,c,d=q[i-1:i+3]
        for k in range(n): t=k/n; out.append(tuple(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3)))
    return LineString(out+[tuple(p[-1])])
def polys(g):
    """the areas in whatever shapely gives back"""
    if g.is_empty: return []
    if g.geom_type=='Polygon': return [g]
    return [p for q in getattr(g,'geoms',[]) for p in polys(q)]
def lines(g):
    if g.is_empty: return []
    if g.geom_type in('LineString','LinearRing'): return [g]
    return [p for q in getattr(g,'geoms',[]) for p in lines(q)]
def triangles(poly):
    """counter-clockwise in x and z, with no other corners than the outline has"""
    out=[]
    for t in shapely.constrained_delaunay_triangles(poly).geoms:
        a,b,c=[(p[0],p[1]) for p in t.exterior.coords[:3]]
        if abs(_cross(a,b,c))>1e-7: out.append((a,b,c) if _cross(a,b,c)>0 else (a,c,b))
    return out
def _cross(a,b,c): return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
def convex(poly):
    """cuts an area into pieces without dents, as few as is easy: triangles, put together again wherever that makes no dent"""
    ids={}; at=[]
    def vid(p):
        k=(round(p[0],3),round(p[1],3))
        if k not in ids: ids[k]=len(at); at.append(p)
        return ids[k]
    P=[]; edge={}
    for t in triangles(poly):
        v=[vid(p) for p in t]
        if len(set(v))<3: continue
        for a,b in zip(v,v[1:]+v[:1]): edge[(a,b)]=len(P)
        P.append(v)
    own=list(range(len(P)))
    def find(i):
        while own[i]!=i: own[i]=own[own[i]]; i=own[i]
        return i
    inner=sorted([(a,b) for a,b in edge if a<b and (b,a) in edge],key=lambda e:-math.dist(at[e[0]],at[e[1]]))
    for a,b in inner:
        p,q=find(edge[(a,b)]),find(edge[(b,a)])
        if p==q: continue
        A,B=P[p],P[q]
        if (a not in A) or (b not in A) or A[(A.index(a)+1)%len(A)]!=b or B[(B.index(b)+1)%len(B)]!=a: continue
        i=A.index(b); j=B.index(a); A=A[i:]+A[:i]; B=B[j:]+B[:j]     # b ... a  and  a ... b
        if _cross(at[A[-2]],at[a],at[B[1]])<-1e-6 or _cross(at[B[-2]],at[b],at[A[1]])<-1e-6: continue
        P[p]=A+B[1:-1]; own[q]=p; P[q]=[]
    out=[]
    for v in P:
        if len(v)<3: continue
        q=[at[i] for i in v]; q=[c for a,c,b in zip(q[-1:]+q[:-1],q,q[1:]+q[:1]) if abs(_cross(a,c,b))>1e-6]
        if len(q)>2 and Polygon(q).area>.002: out.append(q)
    return out
class Land:
    def __init__(l,s): l.s=s; l.charts={}; l.kinds=[]; l.gone=[]; l.creek=None; l.tile=12.0
    def add(l,area,mat,level=1,surf='grass',along=None):
        """a kind of ground. What was added first lies on top. along: a line that the pattern follows"""
        l.kinds.append(dict(area=area,mat=mat,level=level,surf=surf,along=along)); return area
    def cut(l,rect,tile,density,chunk,block=24.0,solid=True):
        """lays the ground inside "rect". tile = size of the pieces of the light map, chunk = what the piece of the map at x,z is called"""
        s=l.s; x0,z0,x1,z1=rect; whole=box(*rect); L=[whole.boundary]
        L+=[LineString([(x,z0),(x,z1)]) for x in np.arange(math.ceil(x0/tile)*tile,x1,tile)]+[LineString([(x0,z),(x1,z)]) for z in np.arange(math.ceil(z0/tile)*tile,z1,tile)]
        for k in l.kinds: L+=[q.boundary for q in polys(k['area'].intersection(whole))]
        if l.creek is not None: L+=[q.boundary for q in polys(l.creek.intersection(whole))]
        L+=[q.boundary for q in l.gone if q.intersects(whole)]
        faces=list(polygonize(shapely.unary_union(L,grid_size=.002).intersection(whole.buffer(.001)))); gone=shapely.STRtree(l.gone) if l.gone else None; prep=[shapely.prepared.prep(k['area']) for k in l.kinds]; cr=shapely.prepared.prep(l.creek) if l.creek is not None else None
        got={}; hit={}; decks=[]
        for f in faces:
            if f.area<1e-4: continue
            p=f.representative_point(); k=next((i for i,q in enumerate(prep) if q.contains(p)),None); wet=cr is not None and cr.contains(p)
            if k is None or (gone is not None and any(l.gone[i].contains(p) for i in gone.query(p))): continue
            K=l.kinds[k]
            if wet:
                if not K.get('bridge'): continue
                decks.append((f,K))
            i,j=math.floor(p.x/tile),math.floor(p.y/tile); got.setdefault((i,j,K['level']),[]).append((f,K)); hit.setdefault((math.floor(p.x/block),math.floor(p.y/block),K['level'],K['surf'],wet),[]).append(f)
        for (i,j,lv),some in got.items():
            b=np.array([f.bounds for f,_ in some]); ax,az,bx,bz=b[:,0].min(),b[:,1].min(),b[:,2].max(),b[:,3].max(); y=G*lv; ch={'id':len(s.charts),'o':np.array([ax,y,bz]),'u':np.array([1.,0,0]),'v':np.array([0,0,-1.]),'n':np.array([0,1.,0]),'w':bx-ax,'h':bz-az,'d':density,'chunk':chunk((ax+bx)/2,(az+bz)/2)}
            s.charts.append(ch); l.charts.setdefault((i,j,lv,tile),ch)
            for f,K in some: l._flat(ch,f,K)
        if solid:
            for (i,j,lv,surf,wet),fs in hit.items():
                for q in polys(unary_union(fs).buffer(.012,join_style=2).simplify(.02)):   # a tiny bit bigger, so there are no gaps between them
                    for c in convex(q): top=G*lv; low=-.25 if wet else -DEEP; s.hull([(x,y,z) for y in (low,top) for x,z in c],surf=surf)
        l._kerbs([f for v in got.values() for f,K in v if K['level']==0],[f for v in got.values() for f,K in v if K['level']==1],chunk)
        return decks
    def _flat(l,ch,f,K,lift=0.0):
        T=triangles(f)
        if not T: return
        q=np.array(T,float).reshape(-1,2); m=K['mat']; y=ch['o'][1]+lift; u,ix=np.unique(np.round(q,4),axis=0,return_inverse=True); ix=ix.reshape(-1,3)
        if K['along'] is not None: a=[K['along'].project(Point(*p)) for p in u]; uv=np.array([(d/m.m,K['along'].distance(Point(*p))/m.m) for d,p in zip(a,u)])
        else: uv=u/m.m
        p3=np.stack([u[:,0],np.full(len(u),y),u[:,1]],1); l2=np.stack([np.full(len(u),ch['id']),u[:,0]-ch['o'][0],ch['o'][2]-u[:,1]],1)
        with l.s.into(ch['chunk']): l.s.bucket('wall').add(p3,np.tile([0,1.,0],(len(u),1)),uv,m.tint,m.layer,m.gloss,m.glow,ix[:,[0,2,1]],l2,wind=1.0 if lift else 0.0)
    def paint(l,area,mat,level=0,lift=.006,tile=None):
        """lines on a road and the like; they use the light of the ground below"""
        t=tile or l.tile
        for q in polys(area):
            ax,az,bx,bz=q.bounds
            for i in range(math.floor(ax/t),math.floor(bx/t)+1):
                for j in range(math.floor(az/t),math.floor(bz/t)+1):
                    ch=l.charts.get((i,j,level,t))
                    if ch is None: continue
                    o=ch['o']; r=box(max(i*t,o[0]),max(j*t,o[2]-ch['h']),min((i+1)*t,o[0]+ch['w']),min((j+1)*t,o[2]))
                    for f in polys(q.intersection(r)): l._flat(ch,f,dict(mat=mat,along=None),lift)
    def _kerbs(l,low,high,chunk):
        """the little step from the road up to the sidewalk"""
        s=l.s; m=M('concrete','c9c4b8'); up={}
        for f in high:
            for r in (f.exterior,*f.interiors):
                c=[(round(a,3),round(b,3)) for a,b in r.coords]
                for a,b in zip(c[:-1],c[1:]): up[(a,b)]=1; up[(b,a)]=1
        for f in low:
            for r in (shapely.geometry.polygon.orient(f,1.0).exterior,*shapely.geometry.polygon.orient(f,1.0).interiors):
                c=[(round(a,3),round(b,3)) for a,b in r.coords]
                for a,b in zip(c[:-1],c[1:]):
                    if (a,b) not in up: continue
                    d=math.dist(a,b)
                    if d<.002: continue
                    # the road is on the left of a->b here (counter-clockwise in x and z), so the step faces that way
                    n=(-(b[1]-a[1])/d,0,(b[0]-a[0])/d)
                    with s.into(chunk((a[0]+b[0])/2,(a[1]+b[1])/2)): s.tris([(a[0],0,a[1]),(b[0],0,b[1]),(b[0],G,b[1]),(a[0],G,a[1])],[n]*4,[(0,0),(d/m.m,0),(d/m.m,-G/m.m),(0,-G/m.m)],[(0,1,2),(0,2,3)] if _faces(a,b,n) else [(0,2,1),(0,3,2)],m)
def _faces(a,b,n):
    g=np.cross([b[0]-a[0],0,b[1]-a[1]],[b[0]-a[0],G,b[1]-a[1]]); return float(np.dot(g,n))>0
class Creek:
    """a creek with sloping banks, as deep as a bridge needs to be walked under. Ankle-deep water, no swimming"""
    BED=-2.25; WATER=-2.08; TOP=6.3; FLOOR=3.1
    def __init__(c,line,seed=5,step=.75):
        c.line=line; n=int(line.length/step)+1; d=np.linspace(0,line.length,n); g=np.random.default_rng(seed)
        P=np.array([line.interpolate(q).coords[0] for q in d]); t=np.gradient(P,axis=0); t/=np.linalg.norm(t,axis=1,keepdims=True); c.P,c.t,c.d=P,t,d; c.n=np.stack([-t[:,1],t[:,0]],1)   # n = to the right, looking down the creek with x to the right and z towards you
        wave=lambda amp,k: sum(amp/(i+1)*np.sin(d/line.length*2*np.pi*q+g.uniform(0,6.28)) for i,q in enumerate(k))
        c.top=[c.TOP+wave(.30,(3,7,13)) for _ in range(2)]; c.floor=[c.FLOOR+wave(.35,(4,9,15)) for _ in range(2)]; c.edge=[np.clip(.46+wave(.10,(11,23,41)),.2,.8) for _ in range(2)]
        c.area=Polygon([tuple(q) for q in P+c.n*c.top[0][:,None]]+[tuple(q) for q in (P-c.n*c.top[1][:,None])[::-1]])
    def side(c,k,f):
        """a line along the creek: f=0 at the top of bank k, f=1 where the bed begins"""
        w=c.top[k]+(c.floor[k]-c.top[k])*f; return c.P+c.n*(w if k==0 else -w)[:,None]
    def build(c,s,chunk,clip,under,solid_step=3):
        """clip: hit boxes only between these two distances along the creek. under: where a road goes over it; the banks end lower there"""
        hid=shapely.prepared.prep(under.buffer(-.45)); yt=[np.array([-.30 if hid.contains(Point(*q)) else G for q in c.side(k,0)]) for k in (0,1)]
        n=len(c.P); grass=M('grass'); dirt=M('dirt','b9ab93'); mud=M('dirt','8f8877')
        def strip(A,B,mat,up):
            """between two lines of points; "up" = roughly where it faces"""
            a=np.asarray(A); b=np.asarray(B); seg=np.cross(b[:-1]-a[:-1],a[1:]-a[:-1]); fn=np.zeros_like(a); fn[:-1]+=seg; fn[1:]+=seg; fn/=np.maximum(np.linalg.norm(fn,axis=1,keepdims=True),1e-9); sg=1 if (fn@np.array(up)).mean()>0 else -1; fn*=sg
            for i0 in range(0,n-1,24):
                i1=min(i0+24,n-1); q=np.concatenate([a[i0:i1+1],b[i0:i1+1]]); nn=np.concatenate([fn[i0:i1+1]]*2); k=i1-i0+1; T=[]
                for i in range(k-1): T+=[(i,k+i,k+i+1),(i,k+i+1,i+1)] if sg>0 else [(i,k+i+1,k+i),(i,i+1,k+i+1)]
                with s.into(chunk(*q[:,[0,2]].mean(0))): s.tris(q,nn,q[:,[0,2]]/mat.m,T,mat)
        at=lambda k,f,y: np.concatenate([c.side(k,f)[:,:1],np.full((n,1),0.0)+np.reshape(y,(-1,1)),c.side(k,f)[:,1:]],1)
        for k in (0,1):
            e=c.edge[k]
            def at_f(f,k=k): f=np.broadcast_to(np.asarray(f,float),(n,)); w=c.top[k]+(c.floor[k]-c.top[k])*f; p=c.P+c.n*(w if k==0 else -w)[:,None]; return np.stack([p[:,0],yt[k]+(c.BED-yt[k])*f,p[:,1]],1)
            lip=at_f(np.full(n,-.03)); lip[:,1]=yt[k]-.012
            rows=[(lip,at_f(0.0),grass),(at_f(0.0),at_f(e*.5),grass),(at_f(e*.5),at_f(e),grass),(at_f(e),at_f(e+(1-e)*.5),dirt),(at_f(e+(1-e)*.5),at_f(1.0),dirt)]
            for a,b,m in rows: strip(a,b,m,(0,1,0))
        L=at(0,1.0,c.BED); R=at(1,1.0,c.BED); cols=7
        for i in range(cols): strip(L+(R-L)*i/cols,L+(R-L)*(i+1)/cols,mud,(0,1,0))
        # water: a flat ribbon that ends in the banks. Its pattern runs along the creek
        w=[c.floor[k]+(c.top[k]-c.floor[k])*(c.WATER-c.BED)/(G-c.BED)+.05 for k in (0,1)]; a=c.P+c.n*w[0][:,None]; b=c.P-c.n*w[1][:,None]; mid=(a+b)/2
        for i0 in range(0,n-1,24):
            i1=min(i0+24,n-1); r=slice(i0,i1+1); k=i1-i0+1; q=np.concatenate([np.stack([p[r][:,0],np.full(k,c.WATER),p[r][:,1]],1) for p in (a,mid,b)]); uv=np.concatenate([np.stack([c.d[r],np.full(k,v)],1) for v in (-3.4,0,3.4)]); T=[]
            for j in (0,1):
                for i in range(k-1): o=j*k; T+=[(o+i,o+k+i,o+k+i+1),(o+i,o+k+i+1,o+i+1)]
            t=np.array(T); g=np.cross(q[t[:,1]]-q[t[:,0]],q[t[:,2]]-q[t[:,0]])[:,1]; t[g<0]=t[g<0][:,::-1]
            with s.into(chunk(*q[:,[0,2]].mean(0))): s.bucket('water').add(q,np.tile([0,1.,0],(len(q),1)),uv,(1,1,1),0,1,0,t)
        # what people stand on
        I=[i for i in range(0,n-1,solid_step)]+[n-1]
        for i,j in zip(I[:-1],I[1:]):
            if c.d[j]<clip[0] or c.d[i]>clip[1]: continue
            f=lambda k,q,m: c.side(k,q)[m]
            for k in (0,1):
                q=[(*f(k,0,i),yt[k][i]),(*f(k,0,j),yt[k][j]),(*f(k,1,j),c.BED),(*f(k,1,i),c.BED)]; s.hull([(x,y-o,z) for o in (0,DEEP) for x,z,y in q],surf='grass')
            q=[f(0,1,i),f(0,1,j),f(1,1,j),f(1,1,i)]; s.hull([(x,c.BED-o,z) for o in (0,DEEP) for x,z in q],surf='water')
def bridge(s,decks,creek,edges,chunk):
    """road bridges: the road itself is laid by Land.cut; this adds what's below it and a low wall on both sides"""
    CO=M('concrete','cfcac0'); D=M('concrete','a9a499')
    whole=[q for q in polys(unary_union([f.buffer(.01) for f,_ in decks]))]
    for q in whole:
        x0,z0,x1,z1=q.bounds; ch={'id':len(s.charts),'o':np.array([x0,-.25,z0]),'u':np.array([1.,0,0]),'v':np.array([0,0,1.]),'n':np.array([0,-1.,0]),'w':x1-x0,'h':z1-z0,'d':5.0,'chunk':chunk((x0+x1)/2,(z0+z1)/2)}; s.charts.append(ch)
        T=np.array(triangles(q)).reshape(-1,2); u,ix=np.unique(np.round(T,4),axis=0,return_inverse=True); ix=ix.reshape(-1,3)
        with s.into(ch['chunk']): s.bucket('wall').add(np.stack([u[:,0],np.full(len(u),-.25),u[:,1]],1),np.tile([0,-1.,0],(len(u),1)),u/D.m,D.tint,D.layer,D.gloss,0,ix,np.stack([np.full(len(u),ch['id']),u[:,0]-x0,u[:,1]-z0],1))
    for e in edges:
        for l in lines(e.intersection(creek.area.buffer(1.3))):
            n=max(1,round(l.length/2.6)); p=[l.interpolate(l.length*i/n).coords[0] for i in range(n+1)]
            for a,b in zip(p[:-1],p[1:]):
                d=math.dist(a,b); yaw=math.degrees(math.atan2(-(b[1]-a[1]),b[0]-a[0])); mx,mz=(a[0]+b[0])/2,(a[1]+b[1])/2
                with s.into(chunk(mx,mz)): s.box((d+.06,1.16,.24),(mx,G+.95-.58,mz),CO,.02,yaw,solid='concrete'); s.box((d+.10,.10,.34),(mx,G+.98,mz),CO,.02,yaw)
            for a in (p[0],p[-1]):
                with s.into(chunk(*a)): s.box((.42,1.25,.42),(a[0],G+.60,a[1]),CO,.03,solid='concrete'); s.box((.50,.10,.50),(a[0],G+1.27,a[1]),CO,.03)
def footbridge(s,a,b,creek,chunk,w=2.0,wood=None,rails=True):
    """planks from bank to bank"""
    wd=wood or M('wood','b08a62'); l=LineString([a,b]); q=max(lines(l.intersection(creek.area)),key=lambda q:q.length); k=math.dist(*[q.coords[0],q.coords[-1]]); u=(np.array(q.coords[-1])-np.array(q.coords[0]))/k; L=k+1.5; m=(np.array(q.coords[0])+np.array(q.coords[-1]))/2; yaw=math.degrees(math.atan2(-u[1],u[0])); y=G+.12
    with s.into(chunk(*m)), s.at(m[0],0,m[1],yaw):
        n=int(L/.24); [s.box((L/n-.02,.06,w),(-L/2+L*(i+.5)/n,y-.03,0),wd.but(tint=wd.tint*(.86+.14*((i*7)%5)/4)),.006) for i in range(n)]
        [s.box((L,.20,.12),(0,y-.16,z),M('wood','8a6a48'),.01) for z in (-w/2+.18,w/2-.18)]; s.solid((0,y-.07,0),(L,.14,w),surf='wood')
        if rails:
            from parts import rail
            for z in (-w/2+.05,w/2-.05): rail(s,[(-L/2+.05,z),(L/2-.05,z)],y,wd,1.0,gap=1.4,post=.05)
    return m,yaw
