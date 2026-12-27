"""Finds everything in the finished city that can break, and writes where its corners and hit boxes are.

The light of the city stays as it is: nothing gets drawn or baked again. The city script runs once more
without its light (that takes ten seconds and gives exactly the same corners in the same order), so every
corner of the finished map can be traced back to the thing it belongs to.

It needs a map straight from import_map.gd (or the one of 0.7.4), before any of this was done to it.
Like the other scripts here, it runs in /home/claude/art: copy this folder there first.

    1. python3 textures.py, python3 tex_extra.py    the textures and signs that the city script needs
    2. godot --script extras/tests/dump_city.gd      writes the corners and the light of the finished map to /tmp
    3. python3 breakables.py                         this one: what belongs to which thing
    4. python3 bare.py                               the light without those things (needs bake, see bake.c)
    5. python3 bare_light.py                         which spots change when one of them is gone
    6. godot --script extras/tests/import_props.gd   writes props.res and pieces.res, and changes solids.res and the yards
    7. godot --script extras/tests/import_bare.gd    writes bare.res

To make another kind of thing breakable: add it to KINDS here and to scripts/shared/breakable.gd."""
import math
from who import *
from collections import defaultdict
KINDS=set('''fence picket crate pallet bench street_lamp traffic_light stop_sign pole_sign street_names meter mailbox news_box trash_can dumpster
 ac_unit bin_ bbq umbrella_table cafe_chair chair stool office_chair table coffee_table round_table nightstand desk bookcase wire_shelf boxes armchair sofa
 floor_lamp plant dresser wardrobe vending arcade_cab jukebox gondola record_bin produce booth_seat diner_table steel_table tv_stand workbench'''.split())
CLIP=4; boxes=mine; sol=defaultdict(list); [sol[o].append(i) for o,i in SOL if o]
runs=defaultdict(list)          # owner -> (chunk, kind, first corner, how many, part)
loose=[]                        # pieces that belong to nothing, or to something that can't break
geo={}; 
for (cn,kd),rows in OUT.items():
    off=next(q for q in idx if q[0]==cn and KN[q[1]]==kd); geo[(cn,kd)]=np.frombuffer(raw,np.float32,off[3]*3,off[2]).reshape(-1,3)
idxraw=open('/tmp/city_index.bin','rb').read(); ix={}
for q in json.load(open('/tmp/city_index.json')): ix[(q[0],KN[q[1]])]=np.frombuffer(idxraw,np.int32,q[3],q[2]).copy()
part=1
for (cn,kd),rows in OUT.items():
    if kd in ('wall','glass') or cn.startswith(('far','road')): continue
    for own,at,k,p,t,glow in rows:
        if k==0: continue
        r=(cn,kd,at,k,part); part+=1
        if own and INFO[own]['kind'] in KINDS: runs[own].append(r)
        elif cn.startswith('cars'): continue
        else: loose.append((own,r))
def yaw_of(T): return math.atan2(T[0,2],T[2,2])
things=[]
def thing(kind,T,rs,bx,own):
    """T = where it stands. Its size is measured around its own middle, turned the way it stands."""
    y=yaw_of(T); c,s_=math.cos(-y),math.sin(-y); P=np.concatenate([geo[(q[0],q[1])][q[2]:q[2]+q[3]] for q in rs if len(q)==5]+[q[5] for q in rs if len(q)==6]).astype(float); o=T[:3,3]; d=P-o; L=np.stack([d[:,0]*c+d[:,2]*s_,d[:,1],-d[:,0]*s_+d[:,2]*c],1)
    lo,hi=L.min(0),L.max(0); things.append(dict(kind=kind,own=own,o=o,yaw=y,lo=lo,hi=hi,runs=[q[:5] for q in rs],boxes=bx,on=-1,riders=0)); return things[-1]
gone=set(); dups=defaultdict(list); edits={}
for own in sorted(runs):
    I=INFO[own]; kd=I['kind']; T=I['T']; bx=[i for i in sol[own]]
    if not bx or T[1,3]>6.0 or (kd=='ac_unit' and T[1,3]>1.0): continue
    if kd in ('fence','picket'):
        L=I['a'][0]; h=1.8 if kd=='fence' else .95
        if L>20: continue        # the one along the edge of the map stays
        b=.004 if kd=='fence' else .003; n=max(1,math.ceil((L-2*b)/1.0-1e-6)); ticks=np.linspace(-(L/2-b),L/2-b,n+1); m=max(1,round(L/2.2)); cut=[round(i*n/m) for i in range(m+1)]; edge=[-L/2]+[ticks[q] for q in cut[1:-1]]+[L/2]
        Ti=np.linalg.inv(T); seg=[[] for _ in range(m)]
        for q in runs[own]:
            P=geo[(q[0],q[1])][q[2]:q[2]+q[3]]; X=(np.c_[P,np.ones(len(P))]@Ti.T)[:,0]
            if X.max()-X.min()<.6: c=(X.max()+X.min())/2; j=min(m-1,max(0,int(np.searchsorted(edge,c)-1))); seg[j].append(q); continue
            # a rail: cut it up. A corner on a cut gets a twin for the part next door
            key=(q[0],q[1]); I_=ix[key]; tri=I_.reshape(-1,3); sel=np.flatnonzero((tri[:,0]>=q[2])&(tri[:,0]<q[2]+q[3])); home=np.full(len(P),-1); twin={}
            for ti in sel:
                loc=tri[ti]-q[2]; c=X[loc].mean(); j=min(m-1,max(0,int(np.searchsorted(edge,c)-1)))
                for a in range(3):
                    v=int(loc[a])
                    if home[v]<0: home[v]=j
                    elif home[v]!=j:
                        if (v,j) not in twin: twin[(v,j)]=len(geo[key])+len(dups[key]); dups[key].append(q[2]+v)
                        tri[ti,a]=twin[(v,j)]
            edits[key]=True
            for j in range(m):
                vs=np.flatnonzero(home==j)
                for g_ in np.split(vs,np.flatnonzero(np.diff(vs)>1)+1): 
                    if len(g_): seg[j].append((q[0],q[1],q[2]+int(g_[0]),len(g_),q[4]*1000+j))
                for (v,jj),new in twin.items():
                    if jj==j: seg[j].append((q[0],q[1],new,1,q[4]*1000+j,P[v:v+1]))
        gone.update(bx); th=boxes[bx[0]][5]; 
        for j in range(m):
            a,b_=edge[j],edge[j+1]; S=T@np.array([[1,0,0,(a+b_)/2],[0,1,0,0],[0,0,1,0],[0,0,0,1]]); c=S@np.array([0,h/2,0,1]); nb=boxes[bx[0]].copy(); nb[:3]=c[:3]; nb[3]=(b_-a)/2
            thing(kd,S,seg[j],[nb],own)
    else: gone.update(bx); thing(kd,T,runs[own],[boxes[i] for i in bx],own)
# --- what stands on what
def local(t,P): c,s_=math.cos(-t['yaw']),math.sin(-t['yaw']); d=np.asarray(P,float)-t['o']; return np.array([d[0]*c+d[2]*s_,d[1],-d[0]*s_+d[2]*c])
def top(t): return max(b[1]+b[4] for b in t['boxes'] if b[8]!=CLIP)
for i,t in enumerate(things):
    best=-1
    for j,u in enumerate(things):
        if i!=j and u['kind'] not in ('fence','picket') and abs(t['o'][1]-top(u))<.09 and t['o'][1]>.2:
            q=local(u,t['o']); 
            if u['lo'][0]<q[0]<u['hi'][0] and u['lo'][2]<q[2]<u['hi'][2]: best=j
    t['on']=best
bb={}; groups=defaultdict(list)
for own,r in loose:
    if own and sol[own]: continue                       # has a hit box of its own and stays
    groups[own if own else ('x',r[4])].append(r)
count=0
for lvl in range(3):
    for g_,rs in list(groups.items()):
        P=np.concatenate([geo[(q[0],q[1])][q[2]:q[2]+q[3]] for q in rs]); lo,hi=P.min(0),P.max(0)
        if (hi-lo).max()>1.3: continue
        mid=(lo+hi)/2
        for t in things:
            if t['kind'] in ('fence','picket') or abs(mid[0]-t['o'][0])>2.5 or abs(mid[2]-t['o'][2])>2.5: continue
            tops=[top(t)]+t.setdefault('tops',[])
            if not any(-.07<lo[1]-y<.06 for y in tops): continue
            q=local(t,mid)
            if t['lo'][0]-.02<q[0]<t['hi'][0]+.02 and t['lo'][2]-.02<q[2]<t['hi'][2]+.02:
                if not all(q_[0].replace('_in','')==t['runs'][0][0].replace('_in','') for q_ in rs): continue
                t['runs']+=rs; t['riders']+=len(rs); t['tops'].append(float(hi[1])); del groups[g_]; count+=1; break
c=collections.Counter(t['kind'] for t in things); print(len(things),'things',dict(c)); print('carried along',count,'| standing on another',sum(t['on']>=0 for t in things),'| hit boxes taken out',len(gone))
for t in things:
    if t['on']>=0 or (t['riders'] and 0): print(' ',t['kind'],'on',things[t['on']]['kind'])
print('riders',collections.Counter(t['kind'] for t in things if t['riders']))
json.dump(dict(things=[dict(kind=t['kind'],o=t['o'].tolist(),yaw=t['yaw'],lo=t['lo'].tolist(),hi=t['hi'].tolist(),on=t['on'],boxes=[[float(v) for v in b] for b in t['boxes']],runs=t['runs']) for t in things],
    gone=sorted(gone),dups=[dict(chunk=k[0],kind=k[1],src=v) for k,v in dups.items()]),open('/home/claude/art/out/props.json','w'))
for k in dups: ix[k].tofile('/home/claude/art/out/index_%s_%s.bin'%k)
if 'left' in sys.argv:       # anything that would hang in the air
    for g_,rs in groups.items():
        P=np.concatenate([geo[(q[0],q[1])][q[2]:q[2]+q[3]] for q in rs]); lo,hi=P.min(0),P.max(0); mid=(lo+hi)/2
        if (hi-lo).max()>1.6: continue
        for t in things:
            if t['kind'] in ('fence','picket') or abs(mid[0]-t['o'][0])>2.5 or abs(mid[2]-t['o'][2])>2.5: continue
            q=local(t,mid); l=local(t,lo)
            if t['lo'][0]<q[0]<t['hi'][0] and t['lo'][2]<q[2]<t['hi'][2] and lo[1]-t['o'][1]>.25 and lo[1]-t['o'][1]<t['hi'][1]+.4:
                print(t['kind'],INFO[g_]['kind'] if g_ in INFO else 'loose',rs[0][:2],'bottom %.2f top %.2f seen %.2f'%(lo[1]-t['o'][1],top(t)-t['o'][1],t['hi'][1]),'size',np.round(hi-lo,2)); break
