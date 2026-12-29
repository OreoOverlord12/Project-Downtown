"""What can break and burn on a map, for maps whose script says so itself: everything it makes inside of Scene.thing('chair') is
one breakable thing, everything inside of Scene.thing('car:sedan') one vehicle. This writes out/NAME.things.json and .things.bin
with their hit boxes, corners and shadows, and import_map.gd turns that into props.res, pieces.res, bare.res and vehicles.res.

    broken.write(s,'creekside',build=dict(...))     after build.build() with the same settings. Bakes the light once more, without
                                                     those things, to know what the floor and the walls look like when one is gone
    broken.write_rules(s,'creekside')               only the hit boxes, together with build.only_rules()

(The city was made before this. Its things were found afterwards, see breakables.py, bare.py, bare_light.py and whose.py.)"""
from kit import *
import build, sys, collections
OUT=build.OUT; LOOK={'prop':0,'sign':1,'leaf':2}; CLIP=4; CELL=4
CARS=['sedan','hatch','suv','pickup','truck','bus','mover','school','camper']      # MapVehicles.Kind in the game
yaw_of=lambda T: math.atan2(T[0,2],T[2,2])
def sort_out(s):
    """gives every breakable thing and every vehicle its number, and says for each number of Scene.things which one that is"""
    props=[];cars=[];nr={}
    for k,t in enumerate(s.things):
        if t['kind'].startswith('car:'): nr[k+1]=('car',len(cars)); cars.append(t)
        else: nr[k+1]=('prop',len(props)); props.append(t)
    return props,cars,nr
def owners(b):
    """for every corner of a bucket: which of Scene.things it belongs to, or 0; and which part of it"""
    o=np.zeros(b.count,np.int32); p=np.zeros(b.count,np.int32)
    for k,(own,first,n) in enumerate(b.who):
        if own: o[first:first+n]=own; p[first:first+n]=k
    return o,p
def boxes_of(s):
    """hit boxes by owner, and the ones that stay in the map itself"""
    mine=collections.defaultdict(list); stay=[]; at={}
    for i,(b,o) in enumerate(zip(s.solids,s.solid_own)):
        kind=s.things[o-1]['kind'] if o else ''
        if o and not kind.startswith('car:'): mine[o].append(b)
        else:
            at[i]=len(stay); stay.append(b)
            if o: mine[o].append(at[i])
    return mine,stay
def stands(things):
    """a crate on a crate, a lamp on a table"""
    O=np.array([t['o'] for t in things]).reshape(-1,3); top=np.array([max([b[1]+b[4] for b in t['boxes'] if b[8] not in (CLIP,PART)],default=-99) for t in things]); on=np.full(len(things),-1)
    for i in range(len(things)):
        c=np.flatnonzero((np.abs(O[i,1]-top)<.09)&(np.abs(O[:,0]-O[i,0])<2.5)&(np.abs(O[:,2]-O[i,2])<2.5))
        for j in c:
            t=things[j]
            if j==i or t['kind'] in('fence','picket'): continue
            a=-t['yaw']; d=O[i]-t['o']; x,z=d[0]*math.cos(a)+d[2]*math.sin(a),-d[0]*math.sin(a)+d[2]*math.cos(a)
            if t['lo'][0]<x<t['hi'][0] and t['lo'][2]<z<t['hi'][2]: on[i]=j
    return on
def corners_by_owner(s):
    out=collections.defaultdict(list)
    for cn,ch in s.chunks.items():
        for kd,b in ch.items():
            for own,first,n in b.who:
                if own: out[own].append((cn,kd,first,n))
    return out
def gather(s,bins):
    """the numbers of all things: kind, where it stands, its size, what it stands on, its boxes"""
    props,cars,nr=sort_out(s); mine,stay=boxes_of(s); geo={}
    for cn,ch in s.chunks.items():
        for kd,b in ch.items():
            if any(o for o,_,_ in b.who): geo[(cn,kd)]=np.concatenate(b.p)
    parts=corners_by_owner(s); L=[]
    for k,t in enumerate(s.things):
        what,i=nr[k+1]; T=t['T']; y=yaw_of(T); o=T[:3,3]
        if what=='car': continue
        P=[geo[(c,d)][f:f+n] for c,d,f,n in parts[k+1]]; bx=mine[k+1]
        for b in bx:
            R=rot(b[6],b[7]); P.append(np.array([b[:3]+R@(np.array(b[3:6])*q) for q in ((a,e,c) for a in(-1,1) for e in(-1,1) for c in(-1,1))]))
        P=np.concatenate(P).astype(float)-o; a=-y; Q=np.stack([P[:,0]*math.cos(a)+P[:,2]*math.sin(a),P[:,1],-P[:,0]*math.sin(a)+P[:,2]*math.cos(a)],1); L.append(dict(kind=t['kind'],o=o,yaw=y,lo=Q.min(0),hi=Q.max(0),boxes=bx,own=k+1))
    on=stands(L); kinds=sorted({t['kind'] for t in L}); rows=[];boxes=[]
    for i,t in enumerate(L): rows.append([kinds.index(t['kind']),*t['o'],t['yaw'],*t['lo'],*t['hi'],on[i],len(boxes),len(t['boxes']),-1]); boxes+=t['boxes']
    put(bins,'things',np.array(rows,np.float32)); put(bins,'boxes',np.array(boxes,np.float32)); info=dict(kinds=kinds,count=len(L))
    V=dict(kinds=[],places=[],solids=[],panes=[])
    for k,t in enumerate(s.things):
        if nr[k+1][0]!='car': continue
        V['kinds'].append(CARS.index(t['kind'][4:])); V['places']+=[*map(float,t['T'][:3,3]),yaw_of(t['T'])]; V['solids'].append([int(i) for i in mine[k+1]]); V['panes'].append([i+1 for i,o in enumerate(s.pane_own) if o==k+1])     # its windows go with it
    info['vehicles']=V; np.array(stay,np.float32).tofile(bins['path']+'.solids'); return info,L,nr
def put(bins,name,a): b=a.tobytes(); bins['list'][name]=[bins['at'],len(b)]; bins['at']+=len(b); bins['data'].append(b)
def save(bins,info):
    info['blobs']=bins['list']; json.dump(info,open(bins['path']+'.things.json','w'),default=float); open(bins['path']+'.things.bin','wb').write(b''.join(bins['data']))
def new(name): return dict(path=OUT+name,list={},at=0,data=[])
def write_rules(s,name):
    b=new(name); info,L,_=gather(s,b); info['only']=True; save(b,info); print('things',info['count'],dict(collections.Counter(t['kind'] for t in L)),'vehicles',len(info['vehicles']['kinds']))
def read(name):
    """the finished meshes: (chunk, kind) -> its arrays"""
    meta=json.load(open(OUT+name+'.json')); raw=np.memmap(OUT+name+'.geo',np.uint8,'r'); out={}; k=collections.Counter()
    for e in meta['chunks']:
        g=lambda n,t,w,e=e: np.frombuffer(raw[e[n][0]:e[n][0]+e[n][1]].tobytes(),t).reshape(-1,w)
        out[(e['chunk'],e['kind'])]=dict(surface=k[e['chunk']],get=g,light='light' in e); k[e['chunk']]+=1
    return meta,out
def looks(s,name,bins,info,L,nr):
    """the corners and triangles of every thing, as in MapPieces and MapVehicles"""
    meta,mesh=read(name); parts=corners_by_owner(s); surf=[];ids={}; arr={}
    def sid(key):
        if key not in ids: ids[key]=len(surf); surf.append(key)
        return ids[key]
    def arrays(key):
        if key not in arr:
            m=mesh[key]; g=m['get']; n=m['get']('pos',np.float32,3); arr[key]=dict(pos=n,nrm=g('nrm',np.float32,3),uv=g('uv',np.float32,2),tint=g('tint',np.uint8,4),data=g('data',np.uint8,4),light=g('light',np.uint8,4) if m['light'] else np.full((len(n),4),128,np.uint8),idx=g('idx',np.int32,3),own=owners(s.chunks[key[0]][key[1]])[0]); a=arr[key]; o=a['own'][a['idx'][:,0]]; odd=(a['own'][a['idx']]!=o[:,None]).any(1); assert not odd.any(),(key,odd.sum()); q=np.argsort(o,kind='stable'); a['tri']=a['idx'][q]; a['tro']=o[q]
        return arr[key]
    runs=[];things=[];tri=[];first_tri=[0]; C={k:[] for k in('pos','nrm','uv','tint','data','light')}; at=0
    for t in L:
        rs=sorted(parts[t['own']],key=lambda r:(LOOK[r[1]],sid((r[0],r[1])),r[2])); r0=len(runs); a0=at; place={}
        for p,(cn,kd,f,n) in enumerate(rs):
            assert not (cn.startswith(('red','blue')) and '_in' not in cn),'this changes its color, see import_props.gd'
            a=arrays((cn,kd)); runs.append((sid((cn,kd)),f,n,p,at)); place.setdefault((cn,kd),[]).append((f,n,at)); [C[k].append(a[k][f:f+n]) for k in C]; at+=n
        things.append((r0,len(runs)-r0,a0,at-a0))
        for key,sp in place.items():
            a=arr[key]; lo,hi=np.searchsorted(a['tro'],t['own']),np.searchsorted(a['tro'],t['own'],'right'); q=a['tri'][lo:hi]; sp=sorted(sp); F=np.array([x[0] for x in sp]); A=np.array([x[2] for x in sp]); w=np.searchsorted(F,q.reshape(-1),'right')-1; tri.append((q.reshape(-1)-F[w]+A[w]).astype(np.int32))
        first_tri.append(sum(map(len,tri[-len(place):]),first_tri[-1]) if place else first_tri[-1])
    n=len(surf); info.update(surfaces=['%s/%d'%(k[0],mesh[k]['surface']) for k in surf],looks=[LOOK[k[1]] for k in surf])
    put(bins,'runs',np.array(runs,np.int32)); put(bins,'pieces',np.array(things,np.int32)); [put(bins,k,np.concatenate(v)) for k,v in C.items()]; put(bins,'triangles',np.concatenate(tri)); put(bins,'first_triangle',np.array(first_tri,np.int32)); print('things %d, their corners %d, triangles %d'%(len(L),at,first_tri[-1]//3))
    vs=[];vids={};P=[]
    for own,(what,i) in nr.items():
        if what!='car': continue
        by=collections.defaultdict(list); [by[(c,k)].append((f,n)) for c,k,f,n in parts[own]]
        kind=s.things[own-1]['kind'][4:]; Ti=np.linalg.inv(s.things[own-1]['T'])
        for key,sp in by.items():
            a=arrays(key); sp=sorted(sp); rr=[]
            for f,n in sp:
                if rr and rr[-1][0]+rr[-1][1]==f: rr[-1][1]+=n
                else: rr.append([f,n])
            if key not in vids: vids[key]=len(vs); vs.append('%s/%d'%(key[0],mesh[key]['surface']))
            F=np.array([r[0] for r in rr]); A=np.cumsum([0]+[r[1] for r in rr])[:-1]; lo,hi=np.searchsorted(a['tro'],own),np.searchsorted(a['tro'],own,'right'); q=a['tri'][lo:hi].reshape(-1); w=np.searchsorted(F,q,'right')-1; name_='car%d_%d'%(i,vids[key]); put(bins,name_,(q-F[w]+A[w]).astype(np.int32)); P.append(dict(car=i,surface=vids[key],runs=[int(v) for r in rr for v in r],index=name_))
    info['vehicles'].update(surfaces=vs,parts=P); return meta,mesh
# ----------------------------------------------------------------- the light without them
def bare(s,name,settings):
    """bakes the map once more without the things that can break"""
    was={}
    for cn,ch in s.chunks.items():
        for kd,b in ch.items():
            o=owners(b)[0]
            if not o.any(): continue
            gone=np.array([False]+[not t['kind'].startswith('car:') for t in s.things])[o]; was[(cn,kd)]=b.idx; b.idx=[t[~gone[t[:,0]]] for t in b.idx]
    build.build(s,name+'_bare',**settings)
    for (cn,kd),idx in was.items(): s.chunks[cn][kd].idx=idx
SUN=build.SUN
def basis(b):
    y,p=b[:,6],b[:,7]; cy,sy,cp,sp=np.cos(y),np.sin(y),np.cos(p),np.sin(p); z=np.zeros_like(y)
    return np.stack([np.stack([cy,z,-sy],1),np.stack([sy*sp,cp,cy*sp],1),np.stack([sy*cp,-sp,cy*cp],1)],1)     # rows: its three directions in the world
def shadows(s,name,bins,info,L,meta,mesh):
    """compares the light with and without them, and finds out whose shadow every spot is: a shadow of the sun belongs to what stands
    between the spot and the sun, everything else to the nearest thing in front of the surface"""
    import cv2
    from scipy.spatial import cKDTree
    W=meta['W']; H=meta['H']; used=max(c['y']+c['th'] for c in s.charts); R=min(H,math.ceil((used+2)/64)*64); info['rows']=R; h,w=R//2,W//2
    load=lambda n: cv2.resize(np.fromfile(OUT+n+'.lightmap',np.uint8,W*R*4).reshape(R,W,4),(w,h),interpolation=cv2.INTER_AREA)
    old=load(name).astype(np.int16); small=load(name+'_bare'); new=small.astype(np.int16); put(bins,'bare',small); P=np.full((h,w,3),np.nan,np.float32); N=np.zeros((h,w,3),np.float32)
    for c in s.charts:
        x,y,tw,th=c['x'],c['y'],c['tw'],c['th']; X=np.arange(x//2,min((x+tw+1)//2,w)); Y=np.arange(y//2,min((y+th+1)//2,h)); u=np.clip((X*2+1-x-1)/c['dd'],0,c['w']); v=np.clip((Y*2+1-y-1)/c['dd'],0,c['h']); P[Y[0]:Y[-1]+1,X[0]:X[-1]+1]=c['o']+u[None,:,None]*c['u']+v[:,None,None]*c['v']; N[Y[0]:Y[-1]+1,X[0]:X[-1]+1]=c['n']
    diff=np.abs(old-new); soft=cv2.GaussianBlur(diff[...,:3].max(2).astype(np.float32),(3,3),0); sun=cv2.GaussianBlur(diff[...,3].astype(np.float32),(3,3),0); faces=(N@SUN)>.03; hot=((soft>7)|((sun>16)&faces))&~np.isnan(P[...,0]); print('spots that change without them: %d of %d'%(hot.sum(),(~np.isnan(P[...,0])).sum()))
    B=[];own=[]
    for i,t in enumerate(L):
        for b in t['boxes']:
            if int(b[8]) not in (CLIP,): B.append(b); own.append(i)
    B=np.array(B,float); own=np.array(own); BB=basis(B)
    def through(o,k,far,grow):
        M,c,hh=BB[k],B[k,:3],B[k,3:6]; q=np.einsum('kij,nkj->nki',M,o[:,None]-c[None]); e=np.einsum('kij,j->ki',M,SUN)[None]; e=np.where(np.abs(e)<1e-7,1e-7,e); t1=(-hh-grow-q)/e; t2=(hh+grow-q)/e; a=np.minimum(t1,t2).max(2); b=np.maximum(t1,t2).min(2); ok=(b>=np.maximum(a,0))&(a<far)&(b>.01); return np.where(ok,np.maximum(a,0),np.inf).min(1)
    ys,xs=np.nonzero(hot); p=P[ys,xs].astype(float); n=N[ys,xs].astype(float); mine=np.full(len(ys),-1); best=np.full(len(ys),np.inf); bysun=(sun[ys,xs]>16)&faces[ys,xs]; I=np.flatnonzero(bysun)
    if len(I):
        e1=np.cross(SUN,[0,1,0]); e1/=np.linalg.norm(e1); e2=np.cross(SUN,e1); Q=p[I]+n[I]*.02; flat=cKDTree(np.stack([Q@e1,Q@e2],1)); by=collections.defaultdict(list); [by[o].append(k) for k,o in enumerate(own)]
        for i,ks in by.items():
            ks=np.array(ks); c=B[ks,:3].mean(0); r=max(np.linalg.norm(B[k,:3]-c)+np.linalg.norm(B[k,3:6]) for k in ks)+.2; j=np.array(flat.query_ball_point((c@e1,c@e2),r),int)
            if not len(j): continue
            along=(c-Q[j])@SUN; j=j[(along>-r)&(along<16+r)]
            for a in range(0,len(j),20000):
                g=j[a:a+20000]; t=through(Q[g],ks,16.,.05); m=t<best[I[g]]; best[I[g[m]]]=t[m]; mine[I[g[m]]]=i
    pts=[];who=[]
    for k,b in enumerate(B): m=[max(2,int(b[3+j]*7)+1) for j in range(3)]; g=np.stack(np.meshgrid(*[np.linspace(-1,1,q) for q in m],indexing='ij'),-1).reshape(-1,3)*b[3:6]; pts.append(g@BB[k]+b[:3]); who.append(np.full(len(g),own[k]))
    pts=np.concatenate(pts); who=np.concatenate(who); kd=cKDTree(pts); left=np.flatnonzero(mine<0)
    for a in range(0,len(left),60000):
        j=left[a:a+60000]; d,k=kd.query(p[j],k=40,distance_upper_bound=2.2,workers=-1); k2=np.minimum(k,len(pts)-1); front=np.isfinite(d)&(np.einsum('nkj,nj->nk',pts[k2]-p[j][:,None],n[j])>-.03); f=front.argmax(1); ok=front.any(1); mine[j[ok]]=who[k2[np.arange(len(j)),f]][ok]
    print('whose they are is known for %d'%(mine>=0).sum())
    # cells: each belongs to whoever has most of its spots, weighted by how much they change
    strong=(soft+sun*faces)[ys,xs]; across=W//CELL; cells=(ys//(CELL//2))*across+xs//(CELL//2); ok=mine>=0; key=cells[ok].astype(np.int64)*10000+mine[ok]; uk,inv=np.unique(key,return_inverse=True); sm=np.bincount(inv,strong[ok]); o=np.lexsort((-sm,uk//10000)); first=np.r_[True,np.diff(uk[o]//10000)>0]; cell=uk[o][first]//10000; ow=uk[o][first]%10000; q=np.lexsort((cell,ow)); put(bins,'cells',np.stack([ow[q],cell[q]],1).astype(np.int32))
    # corners of other things that get brighter or darker
    _,m2=read(name+'_bare'); rows=[]; names=[]
    for key,m in mesh.items():
        if key[1] not in LOOK or key[0].startswith('far') or not m['light']: continue
        a=m['get']('light',np.uint8,4); b=m2[key]['get']('light',np.uint8,4); o_=owners(s.chunks[key[0]][key[1]])[0]; brk=np.array([False]+[not t['kind'].startswith('car:') for t in s.things])[o_]; ch=(np.abs(a.astype(int)-b.astype(int)).max(1)>14)&~brk
        if not ch.any(): continue
        v=np.flatnonzero(ch); pos=m['get']('pos',np.float32,3)[v]; d,k=kd.query(pos,distance_upper_bound=.8); g=np.isfinite(d)
        if not g.any(): continue
        names.append('%s/%d'%(key[0],m['surface'])); v=v[g]; A=a[v].astype(np.int64); Z=b[v].astype(np.int64); code=lambda q: q[:,0]|q[:,1]<<8|q[:,2]<<16|q[:,3]<<24; rows.append(np.stack([who[k[g]],np.full(len(v),len(names)-1),v,code(A),code(Z)],1))
    rows=np.concatenate(rows) if rows else np.zeros((0,5),np.int64); rows=rows[np.lexsort((rows[:,2],rows[:,1],rows[:,0]))]; put(bins,'corners',(rows&0xffffffff).astype(np.uint32)); info['bare_surfaces']=names; print('cells %d, corners of other things %d'%(len(cell),len(rows)))
def write(s,name,settings):
    b=new(name); info,L,nr=gather(s,b); meta,mesh=looks(s,name,b,info,L,nr); bare(s,name,settings); shadows(s,name,b,info,L,meta,mesh); save(b,info); print('things',info['count'],dict(collections.Counter(t['kind'] for t in L)),'vehicles',len(info['vehicles']['kinds']))
