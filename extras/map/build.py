"""Scene -> light -> files for the game.  build(scene, name, quality)"""
from kit import *
import subprocess, os, sys, time
SUN=np.array([.38,.80,.62]); SUN/=np.linalg.norm(SUN); SUNC=np.array([1.62,1.42,1.12]); SKYH=np.array([.60,.72,.84]); SKYZ=np.array([.30,.48,.82]); GND=np.array([.16,.16,.15])
OUT='/home/claude/art/out/'; os.makedirs(OUT,exist_ok=True)
def pack(charts,scale,W):
    o=sorted(range(len(charts)),key=lambda i:-charts[i]['h']*charts[i]['d']); x=y=row=0
    for i in o:
        c=charts[i]; d=c['d']*scale; tw=int(math.ceil(c['w']*d))+3; th=int(math.ceil(c['h']*d))+3; assert tw<=W,(c['w'],d)
        if x+tw>W: y+=row; x=0; row=0
        c.update(x=x,y=y,tw=tw,th=th,dd=d); x+=tw; row=max(row,th)
    return y+row
def rules(s):
    """what the game needs to know about a map besides how it looks"""
    return {'lookouts':s.lookouts,'doors':s.doors,'spots':s.spots,'alike':s.alike,'panes':s.panes,'pools':s.pools,'smolder':s.smolder,'openings':s.openings,'rails':s.rails,**({} if s.water is None else {'water':s.water,'wet':s.wet,'no_room':s.no_room,'creek':s.creek,'crossings':s.crossings}),'hulls':[[a,b,[round(float(q),4) for q in p.reshape(-1)]] for a,b,p in s.hulls]}
def only_rules(s,name):
    """new hit boxes, doors, spawns and water for a map that keeps its old looks for now. Then import_map.sh --only=rules"""
    old=json.load(open(OUT+name+'.json')); old.update(rules(s)); json.dump(old,open(OUT+name+'.json','w'),default=float); np.array(s.solids,np.float32).tofile(OUT+name+'.solids')
    if s.things: import broken; broken.write_rules(s,name)
    print('only the rules:',len(s.solids),'+',len(s.hulls),'solids')
def build(s,name,W=2048,H=2048,spp=196,passes=3,bounds=None,probe=(1.0,1.25),low=-.5):
    t0=time.time(); scale=1.0
    while pack(s.charts,scale,W)>H: scale*=.97
    print('charts',len(s.charts),'light map scale %.2f'%scale,'area %.0f m2'%sum(c['w']*c['h'] for c in s.charts))
    kinds={'wall':0,'prop':1,'sign':1,'leaf':2,'glass':3,'water':4}; P=[];N=[];L2=[];UV=[];VK=[];T=[];TA=[]; base=0; ref=[]; OB=[]
    for cn,ch in s.chunks.items():
        for k,b in ch.items():
            p=np.concatenate(b.p); n=np.concatenate(b.n); u=np.concatenate(b.uv); l=np.concatenate(b.l2); d=np.concatenate(b.data); ti=np.concatenate(b.tint); t=np.concatenate(b.idx); ref.append((cn,k,base,len(p),p,n,u,l,d,ti,t)); OB.append(np.concatenate(b.obj)); kd=kinds[k]
            P.append(p);N.append(n);L2.append(l);UV.append(u); VK.append(np.full(len(p),{0:-2,1:0,2:2,3:-2,4:0}[kd],np.float32))
            if kd<3:   # light goes through glass and water
                keep=(d[t[:,0],3]<.5) if kd==0 else np.ones(len(t),bool); tt=t[keep]; lay=d[tt[:,0],0].astype(int)
                a=(AVG[lay] if k!='sign' else np.full((len(tt),3),.35))*ti[tt[:,0]]; a=np.clip(a,0,.86); gl=a*d[tt[:,0],2:3]*2.0
                if kd==2: a=np.tile([.10,.19,.05],(len(tt),1))*np.clip(ti[tt[:,0]]*1.0,0,2)
                T.append(tt+base); TA.append(np.concatenate([a,gl*0+gl,np.full((len(tt),1),kd)],1).astype(np.float32))
            base+=len(p)
    P=np.concatenate(P).astype(np.float32);N=np.concatenate(N).astype(np.float32);L2=np.concatenate(L2).astype(np.float32);UV=np.concatenate(UV).astype(np.float32);VK=np.concatenate(VK);T=np.concatenate(T).astype(np.uint32);TA=np.concatenate(TA)
    x0,z0,x1,z1,y1=bounds or (P[:,0].min()-1,P[:,2].min()-1,P[:,0].max()+1,P[:,2].max()+1,min(P[:,1].max()+1,9)); y0=low; gx=int(math.ceil((x1-x0)/probe[0])); gz=int(math.ceil((z1-z0)/probe[0])); gy=int(math.ceil((y1-y0)/probe[1]))
    leaf=np.zeros((256,256),np.uint8)+255
    if os.path.exists('/home/claude/art/tex/leaf.png'):
        import cv2; leaf=cv2.resize(cv2.imread('/home/claude/art/tex/leaf.png',cv2.IMREAD_UNCHANGED)[...,3],(256,256),interpolation=cv2.INTER_AREA)
    hi=np.zeros(16,np.int32); hi[:12]=[len(P),len(T),len(s.charts),len(s.lamps),W,H,spp,passes,256,gx,gy,gz]
    hf=np.zeros(32,np.float32); hf[:21]=[*SUN,*SUNC,*SKYH,*SKYZ,*GND,.030,x0,y0,z0,probe[0],probe[1]]
    with open(OUT+name+'.in','wb') as f:
        f.write(hi.tobytes()+hf.tobytes()); [f.write(q.tobytes()) for q in (P,N,L2,UV,VK,T,TA)]
        f.write(np.array([[*c['o'],*c['u'],*c['v'],*c['n'],c['w'],c['h'],c['dd'],c['x'],c['y'],c['tw'],c['th']] for c in s.charts],np.float32).tobytes())
        f.write(np.array([[*l['p'],l['x'],l['z'],l['yaw'],*(np.asarray(l['c'],float)*1.10)] for l in s.lamps],np.float32).reshape(-1,9).tobytes()); f.write(leaf.tobytes())
    if os.environ.get('SCAN'): np.savez('/tmp/city_who.npz',base=np.array([[r[2],r[3]] for r in ref]),names=np.array(['%s/%s'%(r[0],r[1]) for r in ref]),ob=np.concatenate(OB),lay=np.concatenate([r[8][:,0] for r in ref])); os.replace(OUT+name+'.in','/tmp/'+name+'.in'); print('scene only'); sys.exit()
    print('corners %d triangles %d lamps %d probes %d, packed in %.1f s'%(len(P),len(T),len(s.lamps),gx*gy*gz,time.time()-t0)); t0=time.time()
    None if os.environ.get('RELIGHT') and os.path.exists(OUT+name+'.light') else subprocess.run(['/home/claude/art/bake',OUT+name+'.in',OUT+name+'.light'],check=True); print('light traced in %.0f s'%(time.time()-t0))
    raw=np.fromfile(OUT+name+'.light',np.float32); lm=raw[:W*H*4].reshape(H,W,4); vl=raw[W*H*4:W*H*4+len(P)*5].reshape(-1,5).copy(); o=W*H*4+len(P)*5; pr=raw[o:o+gx*gy*gz*8].reshape(gy,gz,gx,8).copy(); o+=gx*gy*gz*8; cm=raw[o:o+W*H].reshape(H,W); cv_=raw[o+W*H:]; os.remove(OUT+name+'.in')
    import cv2
    KL,KV=float(os.environ.get('KL',2.2)),float(os.environ.get('KV',.5)); lm=lm.copy()
    for c in s.charts: y,x,h,w=c['y'],c['x'],c['th'],c['tw']; q=cv2.GaussianBlur(cm[y:y+h,x:x+w],(3,3),0,borderType=cv2.BORDER_REPLICATE); lm[y:y+h,x:x+w,:3]*=(1-np.minimum(q,.95))[...,None]**KL
    vl[:,:3]*=(1-np.minimum(cv_,.95))[:,None]**KV
    fix_corners(P,N,vl,ref,kinds,OB)
    if s.soot: burn(s,lm,vl,P,N)
    fix_probes(pr); rg=np.random.default_rng(0); SC=4.0
    enc=lambda a,dith=0: np.clip(np.sqrt(np.clip(a,0,None)/SC)*255+.5+(rg.random(a.shape)-.5)*dith,0,255).astype(np.uint8)
    img=np.concatenate([enc(lm[...,:3],.9),np.clip(lm[...,3:]*255+.5,0,255).astype(np.uint8)],2); used=max(c['y']+c['th'] for c in s.charts)
    img.tofile(OUT+name+'.lightmap'); meta={'W':W,'H':H,'chunks':[],'sun':SUN.tolist(),'sunc':SUNC.tolist(),'probe':{'n':[gx,gy,gz],'min':[x0,y0,z0],'size':[gx*probe[0],gy*probe[1],gz*probe[0]]},**rules(s)}
    np.concatenate([enc(pr[...,:3]),np.clip(pr[...,3:4]*255,0,255).astype(np.uint8)],3).tofile(OUT+name+'.probe_up'); np.concatenate([enc(pr[...,4:7]),np.full(pr.shape[:3]+(1,),255,np.uint8)],3).tofile(OUT+name+'.probe_down')
    np.array(s.solids,np.float32).tofile(OUT+name+'.solids'); off=0
    with open(OUT+name+'.geo','wb') as f:
        def put(a): nonlocal off; b=a.tobytes(); f.write(b); q=off; off+=len(b); return [q,len(b)]
        for cn,k,b0,cnt,p,n,u,l,d,ti,t in ref:
            e={'chunk':cn,'kind':k,'verts':cnt,'tris':len(t),'pos':put(p.astype(np.float32)),'nrm':put(n.astype(np.float32)),'uv':put(u.astype(np.float32))}
            q=np.concatenate([np.clip(np.sqrt(np.clip(ti,0,1))*255+.5,0,255),np.full((cnt,1),255)],1).astype(np.uint8); e['tint']=put(q)
            c0=np.zeros((cnt,4),np.uint8); c0[:,0]=d[:,0]; c0[:,1]=np.clip(d[:,1]*255,0,255); c0[:,2]=np.clip(d[:,2]*255,0,255); c0[:,3]=np.clip(d[:,3]*255,0,255) if k!='wall' else 0; e['data']=put(c0)
            if k=='wall':
                ci=l[:,0].astype(int); cx=np.array([[c['x'],c['y'],c['dd']] for c in s.charts]); e['uv2']=put(np.stack([(cx[ci,0]+1+l[:,1]*cx[ci,2])/W,(cx[ci,1]+1+l[:,2]*cx[ci,2])/H],1).astype(np.float32))
            elif k!='glass': v=vl[b0:b0+cnt]; e['light']=put(np.concatenate([enc(v[:,:3]),np.clip(v[:,3:4]*255+.5,0,255).astype(np.uint8)],1))
            e['idx']=put(t[:,[0,2,1]].astype(np.int32)); meta['chunks'].append(e)
    json.dump(meta,open(OUT+name+'.json','w'),default=float); print('light map used to row',used,'of',H,'| solids',len(s.solids),'+',len(s.hulls),'doors',len(s.doors),'panes',len(s.panes),'| written')
def burn(s,lm,vl,P,N):
    """where something has burned or gone off: the light gets darker there, with a ragged edge. Every place: p = where, r = how far, a = how black,
    n = only on this side of a wall, up = how much further it goes upwards, like smoke from a window"""
    rg=np.random.default_rng(5); grid=rg.random((24,24,24))
    def noise(q):      # smooth, repeats after 24
        i=np.floor(q).astype(int); f=q-i; f=f*f*(3-2*f); r=0
        for a in (0,1):
            for b in (0,1):
                for c in (0,1): r=r+grid[(i[...,0]+a)%24,(i[...,1]+b)%24,(i[...,2]+c)%24]*(f[...,0] if a else 1-f[...,0])*(f[...,1] if b else 1-f[...,1])*(f[...,2] if c else 1-f[...,2])
        return r
    def dark(q,n,near):
        k=np.ones(q.shape[:-1]); rag=.62*noise(q*1.7+3)+.38*noise(q*6.1)
        for e in near:
            v=q-np.array(e['p']); up=e.get('up',1.0); y=np.where(v[...,1]>0,v[...,1]/up,v[...,1]*(1.0 if up==1.0 else 1.6)); d=np.sqrt(v[...,0]**2+y*y+v[...,2]**2)/e['r']; f=np.clip((1.0-d-(rag-.5)*.95)/.62,0,1); f=f*f*(3-2*f)
            face=-(v*n).sum(-1)/np.maximum(np.linalg.norm(v,axis=-1),1e-3); f=f*np.clip(1+np.minimum(face,0)*4,0,1)
            if 'n' in e: f=f*((n@np.array(e['n'])>-.5) if n.ndim>1 else float(n@np.array(e['n'])>-.5))
            k*=1-e['a']*f
        return np.stack([k,k**1.04,k**1.10,k],-1)      # what's left of the light is a bit brown. The last one is for the sun, which the game adds by itself
    C=np.array([e['p'] for e in s.soot]); R=np.array([e['r']*max(1.0,e.get('up',1.0)) for e in s.soot]); hit=0
    for c in s.charts:
        o,u,v,n=(np.asarray(c[k],float) for k in 'ouvn'); d=C-o; a,b,h=d@u,d@v,d@n; gap=np.sqrt(np.maximum(np.maximum(-a,a-c['w']),0)**2+np.maximum(np.maximum(-b,b-c['h']),0)**2+h**2); i=np.flatnonzero(gap<R)
        if not len(i): continue
        y,x,th,tw,dd=c['y'],c['x'],c['th'],c['tw'],c['dd']; q=o+u*((np.arange(tw)-.5)/dd)[None,:,None]+v*((np.arange(th)-.5)/dd)[:,None,None]; lm[y:y+th,x:x+tw,:4]*=dark(q,n,[s.soot[j] for j in i]); hit+=1
    from scipy.spatial import cKDTree
    t=cKDTree(P); seen=np.zeros(len(P),bool)
    for c,r in zip(C,R): seen[t.query_ball_point(c,r)]=True
    i=np.flatnonzero(seen)
    for a in range(0,len(i),200000): j=i[a:a+200000]; vl[j,:4]*=dark(P[j].astype(float),N[j].astype(float),s.soot)
    print('burned places',len(s.soot),'on',hit,'surfaces and',len(i),'corners')
def fix_corners(P,N,vl,ref,kinds,OB):
    """corners buried inside something take the light of the nearest visible corner of the same object"""
    from scipy.spatial import cKDTree
    left=0
    for (cn,k,b0,cnt,*_),ob in zip(ref,OB):
        if kinds[k]!=1: continue
        v=vl[b0:b0+cnt]; ok=v[:,4]>.5; bad=np.flatnonzero(~ok); q=np.concatenate([P[b0:b0+cnt],N[b0:b0+cnt]*.3],1)
        if not len(bad): continue
        for o in np.unique(ob[bad]):
            lo,hi=np.searchsorted(ob,o),np.searchsorted(ob,o,'right'); g=np.flatnonzero(ok[lo:hi])+lo; bb=np.flatnonzero(~ok[lo:hi])+lo
            if len(g):
                d=np.linalg.norm(q[bb][:,None]-q[g][None],axis=2); i=d.argsort(1)[:,:2]; w=1/(np.take_along_axis(d,i,1)+.02)**2; w/=w.sum(1,keepdims=True); v[bb,:4]=(v[g][:,:4][i]*w[...,None]).sum(1); ok[bb]=True
        bad=np.flatnonzero(~ok); left+=len(bad); g=np.flatnonzero(ok)
        if len(bad) and len(g): d,i=cKDTree(q[g]).query(q[bad],k=1); v[bad,:4]=v[g][:,:4][i]*np.exp(-np.clip(d-.3,0,9))[:,None]
    print('corners inside things:',left)
def fix_probes(pr):
    ok=pr[...,7]>.5
    for it in range(4):
        a=np.zeros_like(pr); c=np.zeros(ok.shape)
        for dy,dz,dx in ((0,0,1),(0,0,-1),(0,1,0),(0,-1,0),(1,0,0),(-1,0,0)):
            sh=np.roll(pr*ok[...,None],(dy,dz,dx),(0,1,2)); so=np.roll(ok,(dy,dz,dx),(0,1,2)); w=1.0 if dy==0 else .5; a+=sh*w; c+=so*w
        f=~ok&(c>0); pr[f]=a[f]/c[f][:,None]; ok=ok|f
