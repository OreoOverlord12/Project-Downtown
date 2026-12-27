"""Runs the city script without its light, notes which object every corner and hit box belongs to, and finds those corners in
the finished map. Used by breakables.py."""
import sys,types,json,numpy as np,collections
import kit,parts
OWN=[None]; LOG={}; SOL=[]; N=[0]; INFO={}; PART=[0]
_add=kit.Bucket.add
def add(s,p,n,uv,tint,layer,gloss,glow,tris,l2=None,wind=0.0):
    s.who=getattr(s,'who',[]); PART[0]+=1; s.who.append((OWN[-1],len(p),PART[0],np.asarray(p,np.float32),np.asarray(tris).reshape(-1,3),glow)); return _add(s,p,n,uv,tint,layer,gloss,glow,tris,l2,wind)
kit.Bucket.add=add
def letters(s,*a,**k):
    s.bucket('prop').who=getattr(s.bucket('prop'),'who',[]); s.bucket('prop').who.append((OWN[-1],-1,0,None,None,0)); return 1.0
parts.letters=letters
_solid=kit.Scene.solid
def solid(s,*a,**k):
    n=len(s.solids); _solid(s,*a,**k)
    for i in range(n,len(s.solids)): SOL.append((OWN[-1],i))
kit.Scene.solid=solid
src=open('/home/claude/art/city.py').read().split("from kit import tidy as kit_tidy")[0]
for m in ('props','cars'):
    import importlib; importlib.import_module(m).letters=letters
g={'__name__':'city'}; src=src.replace("from cars import *\n","from cars import *\nletters=__import__('who_letters').letters\n")
wl=types.ModuleType('who_letters'); wl.letters=letters; sys.modules['who_letters']=wl
src=src.replace("    with s.at(x,y,z,yaw): f(s,*a,**k)","    _put(f,x,z,yaw,y,a,k)")
def _put(f,x,z,yaw,y,a,k):
    s=g['s']
    with s.at(x,y,z,yaw):
        N[0]+=1; me=N[0] if len(OWN)==1 else OWN[-1]
        if len(OWN)==1: INFO[me]=dict(kind=f.__name__,a=[q for q in a if isinstance(q,(int,float,str,bool))],k=k,T=s.T[-1].copy(),chunk=s.chunk)
        OWN.append(me)
        try: f(s,*a,**k)
        finally: OWN.pop()
g['_put']=_put
exec(compile(src,'city.py','exec'),g); g['main']('final'); s=g['s']
real=np.fromfile('/tmp/city.solids',np.float32).reshape(-1,10); mine=np.array(s.solids,np.float32)
print('hit boxes',len(mine),len(real),'worst difference',np.abs(mine-real).max() if len(mine)==len(real) else 'COUNT')
idx=json.load(open('/tmp/city_mesh.json')); raw=open('/tmp/city_mesh.bin','rb').read(); KN={'world.tres':'wall','props.tres':'prop','signs.tres':'sign','leaves.tres':'leaf','glass.tres':'glass'}
OUT={}; bad=0
for name,mat,off,cnt,*_ in idx:
    kd=KN[mat]; P=np.frombuffer(raw,np.float32,cnt*3,off).reshape(-1,3); b=s.chunks[name][kd]; at=0; rows=[]; skip=False
    for own,k,part,p,t,glow in b.who:
        if k<0: skip=(own,at); continue
        if skip:
            j=at
            while not (np.abs(P[j:j+k]-p[:]).max()<2e-3): j+=1
            rows.append((skip[0],at,j-at,0,None,0)); at=j; skip=False
        d=np.abs(P[at:at+k]-p).max(); bad+=d>2e-3
        rows.append((own,at,k,part,t,glow)); at+=k
    if skip: rows.append((skip[0],at,cnt-at,0,None,0)); at=cnt
    if at!=cnt: print('COUNT',name,kd,at,cnt)
    OUT[(name,kd)]=rows
print('surfaces',len(OUT),'pieces that moved',bad)
if __name__=="__main__":
    c=collections.Counter(i['kind'] for i in INFO.values()); sol=collections.defaultdict(list); [sol[o].append(i) for o,i in SOL]
    for kd,n in c.most_common(): 
        ids=[i for i in INFO if INFO[i]['kind']==kd]; e=ids[0]; print(kd.ljust(14),n,'boxes',[ [round(float(q)*2,2) for q in mine[j][3:6]]+[int(mine[j][8]),int(mine[j][9])] for j in sol[e]][:4],set(INFO[i]['chunk'] for i in ids) if n<30 else len(set(INFO[i]['chunk'] for i in ids)))
