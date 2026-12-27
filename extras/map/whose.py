"""Whose shadow is it? For every spot of the light map that looks different without the things that can break, finds the one it
belongs to. bare_light.py took the nearest one, even if that stood on the other side of the wall, and only looked 1.6 meters far.
Here a sun shadow belongs to what stands between the spot and the sun, and everything else to the nearest thing in front of the
surface. It also works out what the light of every lamp that can break does, so that it can go out.

    1. godot --headless --path . --script res://extras/tests/dump_light.gd    writes the finished light maps to /tmp/lm
    2. python3 lights.py                                                      where every spot of them is, and all the lamps
    3. dump_light.gd once more                                                now also the furniture close to those lamps
    4. python3 whose.py                                                       this one
    5. godot --headless --path . --script res://extras/tests/import_whose.gd  writes maps/city/bare.res again

Always start from the bare.res that import_bare.gd made, not from one that went through this already."""
import json,sys,numpy as np,cv2
from scipy.spatial import cKDTree
D='/tmp/lm/'; T=json.load(open(D+'things.json')); T=[t for t in T if t['kind']!='chain_link']; C=np.load(D+'charts.npz'); LAMPS=json.load(open(D+'lamps.json'))
old=cv2.imread(D+'light.png',cv2.IMREAD_UNCHANGED)[...,[2,1,0,3]]; new=cv2.imread(D+'bare.png',cv2.IMREAD_UNCHANGED)[...,[2,1,0,3]]
W,R=old.shape[1],old.shape[0]; half=cv2.resize(old,(W//2,R//2),interpolation=cv2.INTER_AREA).astype(np.int16); new=new.astype(np.int16)
SUN=np.array([.38,.80,.62]); SUN/=np.linalg.norm(SUN); CELL=4; REACH=2.2
# where every spot of the half-size map is
P=np.full((R//2,W//2,3),np.nan,np.float32); N=np.zeros((R//2,W//2,3),np.float32)
for i in range(len(C['dd'])):
    x,y,w,h=C['box'][i]; d=C['dd'][i]
    if y>=R: continue
    X=np.arange(x//2,min((x+w+1)//2,W//2)); Y=np.arange(y//2,min((y+h+1)//2,R//2)); u=np.clip((X*2+1-x-1)/d,0,C['wh'][i][0]); v=np.clip((Y*2+1-y-1)/d,0,C['wh'][i][1])
    P[Y[0]:Y[-1]+1,X[0]:X[-1]+1]=C['o'][i]+u[None,:,None]*C['u'][i]+v[:,None,None]*C['v'][i]; N[Y[0]:Y[-1]+1,X[0]:X[-1]+1]=C['n'][i]
diff=np.abs(half-new); soft=cv2.GaussianBlur(diff[...,:3].max(2).astype(np.float32),(3,3),0); sun=cv2.GaussianBlur(diff[...,3].astype(np.float32),(3,3),0); faces=(N@SUN)>.03
hot=((soft>6)|((sun>14)&faces))&~np.isnan(P[...,0]); print('spots that change: %d, %d of them because of the sun'%(hot.sum(),((sun>14)&faces&hot).sum()))
# boxes of all things, in their own directions
B=[];own=[]
for i,t in enumerate(T):
    for b in t['boxes']:
        if int(b[8])==4: continue
        B.append(b); own.append(i)
B=np.array(B); own=np.array(own)
def basis(b):
    y,p=b[:,6],b[:,7]; cy,sy,cp,sp=np.cos(y),np.sin(y),np.cos(p),np.sin(p); z=np.zeros_like(y)
    return np.stack([np.stack([cy,z,-sy],1),np.stack([sy*sp,cp,cy*sp],1),np.stack([sy*cp,-sp,cy*cp],1)],1) # rows: its three directions in the world
BB=basis(B)
def through(o,d,far,grow=.0,boxes=None):
    """for every line: how far to every box (inf if it misses). o (n,3), d (3,) or (n,3)"""
    M,c,h=(BB,B[:,:3],B[:,3:6]) if boxes is None else boxes; d=np.broadcast_to(d,o.shape); q=np.einsum('kij,nkj->nki',M,o[:,None]-c[None]); e=np.einsum('kij,nj->nki',M,d); e=np.where(np.abs(e)<1e-7,1e-7,e); t1=(-h-grow-q)/e; t2=(h+grow-q)/e; a=np.minimum(t1,t2).max(2); b=np.maximum(t1,t2).min(2); hit=(b>=np.maximum(a,0))&(a<far)&(b>.01); return np.where(hit,np.maximum(a,0),np.inf)
pts=[];who=[]
for k,b in enumerate(B):
    n=[max(2,int(b[3+j]*8)+1) for j in range(3)]; g=np.stack(np.meshgrid(*[np.linspace(-1,1,m) for m in n],indexing='ij'),-1).reshape(-1,3)*b[3:6]; pts.append(g@BB[k]+b[:3]); who.append(np.full(len(g),own[k]))
pts=np.concatenate(pts); who=np.concatenate(who); kd=cKDTree(pts)
ys,xs=np.nonzero(hot); p=P[ys,xs].astype(float); n=N[ys,xs].astype(float); mine=np.full(len(ys),-1); dist=np.full(len(ys),99.)
bysun=(sun[ys,xs]>14)&faces[ys,xs]
for a in range(0,len(ys),4000):
    i=np.arange(a,min(a+4000,len(ys)))[bysun[a:a+4000]]
    if not len(i): continue
    for grow in (0,.06,.18):
        i=i[mine[i]<0]
        if not len(i): break
        t=through(p[i]+n[i]*.02,SUN,14.,grow); k=t.argmin(1); good=np.isfinite(t[np.arange(len(i)),k]); mine[i[good]]=own[k[good]]; dist[i[good]]=0
left=np.nonzero(mine<0)[0]; d,k=kd.query(p[left],k=48,distance_upper_bound=REACH); k2=np.minimum(k,len(pts)-1); front=np.isfinite(d)&(np.einsum('nkj,nj->nk',pts[k2]-p[left][:,None],n[left])>-.03); first=front.argmax(1); good=front.any(1); mine[left[good]]=who[k2[np.arange(len(left)),first]][good]; dist[left[good]]=d[np.arange(len(left)),first][good]
print('with an owner: %d (%d by the sun), without: %d'%((mine>=0).sum(),(bysun&(mine>=0)&(dist==0)).sum(),(mine<0).sum()))
# cells: the owner of most of its spots, weighted by how much they change
strong=(soft+sun*faces)[ys,xs]; cells=(ys//(CELL//2))*(W//CELL)+xs//(CELL//2); ok=mine>=0; key=cells[ok].astype(np.int64)*1000+mine[ok]; uk,inv=np.unique(key,return_inverse=True); s=np.bincount(inv,strong[ok]); o=np.lexsort((-s,uk//1000)); first=np.r_[True,np.diff(uk[o]//1000)>0]; cell=uk[o][first]//1000; owner=uk[o][first]%1000
J=json.load(open(D+'cells.json')); was=np.full((W//CELL)*(R//CELL),-1); f=J['first']; 
for i in range(len(f)-1): was[np.array(J['cells'][f[i]:f[i+1]],int)]=i
now=np.full_like(was,-1); now[cell]=owner; both=(was>=0)&(now>=0); print('cells: %d before, %d now; another owner: %d (%.1f%%); new ones: %d; no longer needed: %d'%((was>=0).sum(),(now>=0).sum(),(both&(was!=now)).sum(),100*(both&(was!=now)).sum()/both.sum(),((was<0)&(now>=0)).sum(),((was>=0)&(now<0)).sum()))
np.save(D+'owner.npy',now); np.savez(D+'where.npz',P=P,N=N)
# --- the lamps -------------------------------------------------------------------------------------------------
# Their light is in both light maps, so it stayed on the wall. This is the same light as in bake.c, taken off again. Right next to a
# lamp it's far too bright to tell what is left without it: there the light from around it is continued.
from scipy.sparse import lil_matrix; from scipy.sparse.linalg import spsolve
S=np.array(json.load(open(D+'solids.json'))).reshape(-1,10); S=S[S[:,8]==1]; SB=basis(S); dec=lambda c:(np.asarray(c,float)/255)**2*4; enc=lambda v:np.sqrt(np.clip(v,0,4)/4)*255; KEEP=.9
mine_=[l for l in LAMPS if 'thing' in l]; bare=dec(new[...,:3]); L=np.zeros(bare.shape); most=np.zeros(bare.shape[:2]); lamp_of=np.full(bare.shape[:2],-1)
def direct(p,n,l):
    c=np.array(l['p']); near=np.linalg.norm(S[:,:3]-c,axis=1)<5+np.linalg.norm(S[:,3:6],axis=1); bx=(SB[near],S[near,:3],S[near,3:6]); out=np.zeros(len(p)); q=[(a,b) for a in(-.375,-.125,.125,.375) for b in(-.375,-.125,.125,.375)]; y=l['yaw']; ax=np.array([np.cos(y),0,-np.sin(y)]); az=np.array([np.sin(y),0,np.cos(y)])
    for j,(a,b) in enumerate(q):
        t=c+ax*a*l['x']+az*b*l['z']; e=t-p; m2=(e*e).sum(1); m=np.sqrt(m2); cn=(e*n).sum(1)/m; cl=e[:,1]/m; g=np.where((cn>0)&(cl>0),cn*cl/(m2+.02),0)*l['x']*l['z']/np.pi/len(q)*np.clip(1-m2/196,0,1)
        if j%5==0: # four looks are enough to see if something is in between
            seen=np.zeros(len(p),bool); w=np.nonzero(g>1e-6)[0]
            for k in range(0,len(w),3000): i=w[k:k+3000]; seen[i]=~np.isfinite(through(p[i]+n[i]*.02,e[i],.97,0,bx).min(1))
            sight=seen.astype(float)
        out+=g*sight
    return out[:,None]*np.array(l['c'])
Pf=np.nan_to_num(P,nan=1e6)
for l in mine_:
    near=np.nonzero(((Pf-np.array(l['p']))**2).sum(2)<16); d=direct(Pf[near].astype(float),N[near].astype(float),l); L[near]+=d; b=d.max(1)>most[near]; yy,xx=near[0][b],near[1][b]; most[yy,xx]=d.max(1)[b]; lamp_of[yy,xx]=l['thing']
dark=bare.copy(); n_=0
for i in range(len(C['dd'])):
    x,y,w,h=C['box'][i]
    if y>=R: continue
    y0,y1,x0,x1=(y+1)//2,min((y+h)//2,R//2),(x+1)//2,min((x+w)//2,W//2); l_=L[y0:y1,x0:x1]
    if not l_.size or l_.max()<.02: continue
    b_=bare[y0:y1,x0:x1]; rest=np.clip(b_-KEEP*l_,0,None); bad=(l_.max(2)>.05)&((KEEP*l_.max(2)>.5*b_.max(2))|(b_.max(2)>3.3)); n_+=1
    if bad.all(): rest[:]=.35*np.minimum(b_,1.0); dark[y0:y1,x0:x1]=np.minimum(rest,b_); continue
    if bad.any():
        idx=np.full(bad.shape,-1); ij=np.argwhere(bad); idx[bad]=np.arange(len(ij)); A=lil_matrix((len(ij),len(ij))); rhs=np.zeros((len(ij),3))
        for k,(a,c) in enumerate(ij):
            m=0
            for da,dc in ((1,0),(-1,0),(0,1),(0,-1)):
                u,v=a+da,c+dc
                if 0<=u<bad.shape[0] and 0<=v<bad.shape[1]:
                    m+=1
                    if bad[u,v]: A[k,idx[u,v]]=-1
                    else: rhs[k]+=rest[u,v]
            A[k,k]=m if m else 1
        rest[bad]=np.stack([spsolve(A.tocsr(),rhs[:,q]) for q in range(3)],1)
    dark[y0:y1,x0:x1]=np.minimum(rest,b_)
less=np.abs(enc(bare)-enc(dark)).max(2); less=cv2.GaussianBlur(less.astype(np.float32),(3,3),0); ys,xs=np.nonzero((less>5)&(lamp_of>=0)); cells=(ys//(CELL//2))*(W//CELL)+xs//(CELL//2); out=np.full_like(was,-1); o=np.argsort(most[ys,xs]); out[cells[o]]=lamp_of[ys,xs][o]
# one more cell all around: the light map is blended between cells, and the brightest spot is right below the edge of the light
grid=out.reshape(-1,W//CELL); wide=grid.copy()
for dy in(-1,0,1):
    for dx in(-1,0,1):
        near=np.full_like(grid,-1); near[max(dy,0):grid.shape[0]+min(dy,0),max(dx,0):grid.shape[1]+min(dx,0)]=grid[max(-dy,0):grid.shape[0]+min(-dy,0),max(-dx,0):grid.shape[1]+min(-dx,0)]; wide=np.where(wide<0,near,wide)
out=wide.reshape(-1); print('lamps: %d walls and floors, %d cells'%(n_,(out>=0).sum()))
# furniture near them
G=json.load(open(D+'corners.json')); Q=np.array(G['rows'],float); p=Q[:,2:5]; n=Q[:,5:8]; lit=Q[:,8:12]; who=Q[:,12].astype(int); rows=[]
for l in mine_:
    c=np.array(l['p']); i=np.nonzero((((p-c)**2).sum(1)<9)&(who!=l['thing']))[0]; d=direct(p[i],n[i],l); a=dec(lit[i,:3]); rest=a-KEEP*d; near=((Pf-c)**2).sum(2)<6; room=np.median(dark[near&(N[...,1]<.5)],0) if (near&(N[...,1]<.5)).any() else np.full(3,.4); bad=(d.max(1)>.05)&((KEEP*d.max(1)>.6*a.max(1))|(a.max(1)>3.3)); rest[bad]=np.minimum(a[bad],room*.8); new_=enc(np.clip(rest,0,None)); ch=np.abs(new_-lit[i,:3]).max(1)>7
    rows+=[[l['thing'],int(Q[j,0]),int(Q[j,1]),*[int(round(v)) for v in r],int(lit[j,3])] for j,r in zip(i[ch],new_[ch])]
rows.sort(key=lambda r:r[:3]); print('corners of furniture that a lamp lights:',len(rows)); json.dump(dict(surfaces=G['surfaces'],rows=rows),open(D+'lamp_corners.json','w'))
small=np.clip(enc(dark)+.5,0,255).astype(np.uint8); cv2.imwrite(D+'dark.png',np.dstack([small[...,::-1],np.where(less>2,255,0).astype(np.uint8)]))
json.dump(dict(shadow=[[int(now[k]),int(k)] for k in np.lexsort((np.arange(len(now)),now)) if now[k]>=0],lamp=[[int(out[k]),int(k)] for k in np.lexsort((np.arange(len(out)),out)) if out[k]>=0]),open(D+'whose.json','w'))
