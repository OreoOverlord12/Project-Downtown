"""The light of the city once more, without the things that can break: what shows on walls and floors when one of them is gone.
Takes about as long as the light of the whole city. Then run bare_light.py."""
from who import *
import build
D=json.load(open('/home/claude/art/out/props.json')); gone=collections.defaultdict(list)
for t in D['things']:
    for r in t['runs']: gone[(r[0],r[1])].append((r[2],r[2]+r[3]))
n=0
for key,rows in OUT.items():
    if key not in gone: continue
    b=s.chunks[key[0]][key[1]]; G=np.zeros(max(r[1]+r[2] for r in rows)+1,bool)
    for a,e in gone[key]: G[a:min(e,len(G))]=True
    k=0; base=0
    for own,at,cnt,part,t,glow in rows:
        if t is None: continue        # letters
        tri=b.idx[k]; keep=~G[at+(tri[:,0]-base)]; n+=int((~keep).sum()); b.idx[k]=tri[keep]; base+=cnt; k+=1
print('triangles left out',n)
q=sys.argv[1] if len(sys.argv)>1 else 'final'; W,H,spp={'draft':(4096,4096,48),'final':(4096,4096,324)}[q]
build.build(s,'bare',W,H,spp=spp,passes=2 if q=='draft' else 4,bounds=(-59,-31,59,31,8.0))
