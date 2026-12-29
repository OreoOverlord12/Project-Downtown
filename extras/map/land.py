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
    def __init__(l,s): l.s=s; l.charts={}; l.kinds=[]; l.gone=[]; l.creek=None; l.tile=12.0; l.off=None      # off: where nothing can be painted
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
        if l.off is not None: area=area.difference(l.off)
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
    """a creek with sloping banks, too deep to stand in. Where the bed comes up ("fords") people can wade through. Seen from the
    side, a bank bends over gently at the top, goes down straight, and flattens out again into the bed"""
    WATER=-.95     # GameMap.water in the game. Swimmers have to fit under the bridges, which end at -.25
    SHORE=-1.10    # a hand below the water: about where the ground gets muddy, and what stands in the water begins
    BED=-2.85; FORD=-1.45; TOP=6.65; SPAN=4.75; ROUND=.25     # SPAN: how wide a bank is where the creek is deep. ROUND: this share of it bends, at both ends
    LIP=.35        # so far from where the ground begins to bend, the bank looks like it begins: things that stand on it are placed from there
    def __init__(c,line,fords=(),seed=5,step=.75):
        c.line=line; n=int(line.length/step)+1; d=np.linspace(0,line.length,n); g=np.random.default_rng(seed)
        P=np.array([line.interpolate(q).coords[0] for q in d]); t=np.gradient(P,axis=0); t/=np.linalg.norm(t,axis=1,keepdims=True); c.P,c.t,c.d=P,t,d; c.n=np.stack([-t[:,1],t[:,0]],1)   # n = to the right, looking down the creek with x to the right and z towards you
        wave=lambda amp,k: sum(amp/(i+1)*np.sin(d/line.length*2*np.pi*q+g.uniform(0,6.28)) for i,q in enumerate(k))
        c.top=[c.TOP+wave(.30,(3,7,13)) for _ in range(2)]; c.grass=[np.clip(.70+wave(.07,(11,23,41)),.5,.86) for _ in range(2)]
        c.fords=[line.project(Point(*q)) for q in fords]; up=np.zeros(n)
        for q in c.fords: k=np.clip(1-(np.abs(d-q)-1.9)/4.2,0,1); up=np.maximum(up,k*k*(3-2*k))
        c.bed=c.BED+(c.FORD-c.BED)*up; c.up=up
        c.span=c.SPAN*(G-c.bed)/(G-c.BED)                 # equally steep everywhere, so a bank is narrower where the bed is higher
        c.foot=[c.top[k]-c.span for k in (0,1)]           # here the bed begins
        c.edge=[c.wide(k,c.SHORE) for k in (0,1)]
        c.area=Polygon([tuple(q) for q in P+c.n*c.top[0][:,None]]+[tuple(q) for q in (P-c.n*c.top[1][:,None])[::-1]])
    @classmethod
    def drop(c,f):
        """how much of the height is gone after this share of the width"""
        f=np.clip(f,0,1); a=c.ROUND; h=1/(1-a); return np.where(f<a,h*f*f/(2*a),np.where(f>1-a,1-h*(1-f)**2/(2*a),h*(f-a/2)))
    @classmethod
    def share(c,d):
        """the other way round"""
        d=np.clip(d,0,1); a=c.ROUND; h=1/(1-a); return np.where(d<h*a/2,np.sqrt(2*a*d/h),np.where(d>1-h*a/2,1-np.sqrt(2*a*(1-d)/h),d/h+a/2))
    @classmethod
    def steep(c,f):
        f=np.clip(f,0,1); a=c.ROUND; return np.minimum(np.minimum(f/a,1),(1-f)/a)/(1-a)
    def wide(c,k,y):
        """how far from the middle the bank on side k has this height"""
        return c.top[k]-c.span*c.share((G-y)/(G-c.bed))
    def height(c,k,i,w):
        """how high the ground is there"""
        return float(G-(G-c.bed[i])*c.drop((c.top[k][i]-abs(w))/c.span[i]))
    def at(c,k,w,y):
        """points at this distance from the middle on side k (0 = right), at these heights"""
        q=c.P+c.n*np.broadcast_to(w if k==0 else -np.asarray(w),(len(c.P),))[:,None]; return np.stack([q[:,0],np.broadcast_to(y,(len(q),)),q[:,1]],1)
    def bank(c,d,k):
        """the place at that distance along the creek where the bank on side k begins to go down, and which way the water is from there"""
        i=int(np.abs(c.d-d).argmin()); w=(1,-1)[k]; return c.P[i]+c.n[i]*(c.top[k][i]-c.LIP)*w,math.degrees(math.atan2(-c.n[i][0]*w,-c.n[i][1]*w))
    def deep(c,limit=1.3):
        """where the water is deeper than that, as an area"""
        w=[c.wide(k,c.WATER-limit) for k in (0,1)]; out=[]; ok=c.WATER-c.bed>limit
        for i in range(len(c.P)-1):
            if ok[i] and ok[i+1]: out.append(Polygon([tuple(c.P[i]+c.n[i]*w[0][i]),tuple(c.P[i+1]+c.n[i+1]*w[0][i+1]),tuple(c.P[i+1]-c.n[i+1]*w[1][i+1]),tuple(c.P[i]-c.n[i]*w[1][i])]))
        return unary_union(out)
    def build(c,s,chunk,clip,under,solid_step=3):
        """clip: hit boxes only between these two distances along the creek. under: where a road goes over it; the banks end lower there"""
        side=lambda k: c.at(k,c.top[k],0)[:,[0,2]]
        hid=shapely.prepared.prep(under.buffer(-.45)); yt=[np.array([-.30 if hid.contains(Point(*q)) else G for q in side(k)]) for k in (0,1)]
        n=len(c.P); grass=M('grass'); dirt=M('dirt','b4bcc0'); mud=M('dirt','a9afae')
        dark=lambda y: np.clip(np.exp(-.42*np.maximum(c.WATER-y,0)),.3,1)*np.where((y<c.WATER+.12)&(y>c.WATER-.5),.80,1)   # wet, and less and less light further down
        def rows(k):
            """the bank from top to bottom as lines of points, with where each of them faces. The first four pieces are grass"""
            g=c.share(c.grass[k]*(G-c.SHORE)/(G-c.bed)); mid=(g+1-c.ROUND)/2; F=[g*q for q in (0,.24,.47,.72,1)]+[mid,np.full(n,1-c.ROUND)]+[np.full(n,q) for q in (.84,.92,1)]; out=[]
            for f in F:
                w=c.top[k]-c.span*f; y=yt[k]-(yt[k]-c.bed)*c.drop(f); s_=(yt[k]-c.bed)/c.span*c.steep(f); along=np.gradient(y,c.d)-s_*np.gradient(w,c.d); o=c.n*(1,-1)[k]
                N=np.stack([-s_*o[:,0]-along*c.t[:,0],np.ones(n),-s_*o[:,1]-along*c.t[:,1]],1); out.append((c.at(k,w,y),N/np.linalg.norm(N,axis=1,keepdims=True)))
            return out
        def strip(a,b,mat):
            """between two such lines"""
            (pa,na),(pb,nb)=a,b; sg=1 if np.cross(pb[:-1]-pa[:-1],pa[1:]-pa[:-1])[:,1].mean()>0 else -1
            for i0 in range(0,n-1,24):
                i1=min(i0+24,n-1); q=np.concatenate([pa[i0:i1+1],pb[i0:i1+1]]); nn=np.concatenate([na[i0:i1+1],nb[i0:i1+1]]); k=i1-i0+1; T=[]
                for i in range(k-1): T+=[(i,k+i,k+i+1),(i,k+i+1,i+1)] if sg>0 else [(i,k+i+1,k+i),(i,i+1,k+i+1)]
                pale=np.tile(1+.75*c.up[i0:i1+1],2)
                with s.into(chunk(*q[:,[0,2]].mean(0))): s.tris(q,nn,q[:,[0,2]]/mat.m,T,mat,tint=mat.tint*((dark(q[:,1])*np.where(q[:,1]<c.SHORE+.01,pale,1))[:,None] if mat is not grass else 1))
        sides=[rows(k) for k in (0,1)]
        for k in (0,1):
            r=sides[k]; strip((c.at(k,c.top[k]+.10,yt[k]-.012),r[0][1]),r[0],grass)
            for i in range(9): strip(r[i],r[i+1],grass if i<4 else (dirt if i<7 else mud))
        L,R=sides[0][9][0],sides[1][9][0]; cols=5; flat=np.stack([-np.gradient(c.bed,c.d)*c.t[:,0],np.ones(n),-np.gradient(c.bed,c.d)*c.t[:,1]],1); flat/=np.linalg.norm(flat,axis=1,keepdims=True)
        for i in range(cols): strip((L+(R-L)*i/cols,flat),(L+(R-L)*(i+1)/cols,flat),mud)
        # water: a flat ribbon that ends in the banks. Its pattern runs along the creek; how deep it is goes along as a color (0..2 m)
        def wet(k):
            """from the edge of the water to the bed: how far from the middle, and how deep. Under a road the bank is lower, but only a little"""
            y=[np.full(n,c.SHORE),c.SHORE+(c.bed-c.SHORE)*.4,c.SHORE+(c.bed-c.SHORE)*.8]; f=lambda y: c.top[k]-c.span*c.share((yt[k]-y)/(yt[k]-c.bed))
            return [(f(np.full(n,c.WATER))+.05,np.zeros(n))]+[(f(q),c.WATER-q) for q in y]+[(c.foot[k],c.WATER-c.bed)]
        wide=[wet(0),wet(1)]
        cols=[(c.at(0,w,c.WATER),q,-w) for w,q in wide[0]]+[(c.at(0,0,c.WATER),c.WATER-c.bed,np.zeros(n))]+[(c.at(1,w,c.WATER),q,w) for w,q in wide[1][::-1]]
        for i0 in range(0,n-1,24):
            i1=min(i0+24,n-1); r=slice(i0,i1+1); k=i1-i0+1; q=np.concatenate([a[r] for a,_,_ in cols]); uv=np.concatenate([np.stack([c.d[r],v[r]],1) for _,_,v in cols]); de=np.clip(np.concatenate([b[r] for _,b,_ in cols])/2,0,1); T=[]
            for j in range(len(cols)-1):
                for i in range(k-1): o=j*k; T+=[(o+i,o+k+i,o+k+i+1),(o+i,o+k+i+1,o+i+1)]
            t=np.array(T); g=np.cross(q[t[:,1]]-q[t[:,0]],q[t[:,2]]-q[t[:,0]])[:,1]; t[g<0]=t[g<0][:,::-1]
            with s.into(chunk(*q[:,[0,2]].mean(0))): s.bucket('water').add(q,np.tile([0,1.,0],(len(q),1)),uv,np.stack([de,np.ones(len(q)),np.ones(len(q))],1),0,1,0,t)
        # what people stand on, and swim above: exactly the same shape. Where it bends over there are no dents, so that is one piece
        I=[i for i in range(0,n-1,solid_step)]+[n-1]; P=[[q for q,_ in r] for r in sides]
        for i,j in zip(I[:-1],I[1:]):
            if c.d[j]<clip[0] or c.d[i]>clip[1]: continue
            for some,surf in [([P[k][m] for m in M_],surf) for k in (0,1) for M_,surf in (((0,1,2,3,4),'grass'),((4,5,6),'dirt'),((6,7),'dirt'),((7,8),'dirt'),((8,9),'dirt'))]+[([P[0][9],P[1][9]],'dirt')]:
                s.hull([tuple(q[e]) for q in some for e in (i,j)]+[(q[e][0],q[e][1]-DEEP,q[e][2]) for q in (some[0],some[-1]) for e in (i,j)],surf=surf)
        s.water=c.WATER
        # the same water for bots: pieces from bank to bank, and whether people have to swim there
        for i in range(0,n-1,2):
            j=min(i+2,n-1)
            if c.d[j]<clip[0] or c.d[i]>clip[1]: continue
            w=[c.wide(k,c.SHORE-.05) for k in (0,1)]; q=[c.P[i]+c.n[i]*w[0][i],c.P[j]+c.n[j]*w[0][j],c.P[j]-c.n[j]*w[1][j],c.P[i]-c.n[i]*w[1][i]]
            s.wet.append([round(float(v),3) for p in q for v in p]+[int(c.WATER-min(c.bed[i],c.bed[j])>1.3)])
    def no_room(c,s,low,bridges,rocks,lying):
        """outlines of the places in the water where people don't fit, for bots. low = where a bridge is above, so there's only
        room in the middle; bridges = lines, their posts stand in the water; rocks = (x, z, size); lying = outlines of other things"""
        s.no_room=[[(x+(r+.40)*math.cos(k*math.pi/4),z+(r+.40)*math.sin(k*math.pi/4)) for k in range(8)] for x,z,r in rocks]; low=low.buffer(.45)
        for l in bridges:
            for f in (1/3,2/3):
                m=np.array(l.interpolate(f,True).coords[0]); u=(np.array(l.coords[-1])-np.array(l.coords[0]))/l.length; v=np.array([-u[1],u[0]]); s.no_room.append([tuple(m+u*x+v*z) for x,z in ((-.55,-1.3),(.55,-1.3),(.55,1.3),(-.55,1.3))])
        s.no_room+=[list(q.buffer(.35,join_style=2).exterior.coords)[:-1] for q in lying]
        for i in range(len(c.P)-1):
            j=i+1
            if not LineString([tuple(c.P[i]-c.n[i]*c.edge[1][i]),tuple(c.P[i]+c.n[i]*c.edge[0][i])]).union(LineString([tuple(c.P[j]-c.n[j]*c.edge[1][j]),tuple(c.P[j]+c.n[j]*c.edge[0][j])])).intersects(low): continue
            for k,m in ((0,1),(1,-1)):
                q=Polygon([tuple(c.P[i]+c.n[i]*2.9*m),tuple(c.P[j]+c.n[j]*2.9*m),tuple(c.P[j]+c.n[j]*(c.edge[k][j]+1)*m),tuple(c.P[i]+c.n[i]*(c.edge[k][i]+1)*m)]).buffer(0)
                s.no_room+=[list(p.exterior.coords)[:-1] for p in polys(q.intersection(low)) if p.area>.02]
        s.no_room=[[round(float(v),3) for p in q for v in p] for q in s.no_room]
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
