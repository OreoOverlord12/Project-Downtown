import sys,types,json,numpy as np
import kit,parts,importlib
# 3D letters need Blender, and they have no light of their own
stub=lambda s,*a,**k: 1.0
parts.letters=stub
for m in ('props','cars'): importlib.import_module(m).letters=stub
wl=types.ModuleType('no_letters'); wl.letters=stub; sys.modules['no_letters']=wl
sys.argv=['lights.py']
src=open('/home/claude/art/city.py').read().split("from kit import tidy as kit_tidy")[0]; src=src.replace("from cars import *\n","from cars import *\nletters=__import__('no_letters').letters\n"); g={'__name__':'city'}; exec(compile(src,'city.py','exec'),g); g['main']('final'); s=g['s']
import build
build.pack(s.charts,1.0,4096); sc=1.0
while build.pack(s.charts,sc,4096)>4096: sc*=.97
print('charts',len(s.charts),'lamps',len(s.lamps),'rows used',max(c['y']+c['th'] for c in s.charts),'scale',sc)
np.savez('/tmp/lm/charts.npz',o=np.array([c['o'] for c in s.charts],float),u=np.array([c['u'] for c in s.charts],float),v=np.array([c['v'] for c in s.charts],float),n=np.array([c['n'] for c in s.charts],float),box=np.array([[c['x'],c['y'],c['tw'],c['th']] for c in s.charts]),dd=np.array([c['dd'] for c in s.charts],float),wh=np.array([[c['w'],c['h']] for c in s.charts],float))
json.dump([dict(p=[float(q) for q in l['p']],x=float(l['x']),z=float(l['z']),yaw=float(l['yaw']),c=[float(q)*1.10 for q in l['c']]) for l in s.lamps],open('/tmp/lm/lamps.json','w'))
# the lamps that belong to something that can break
T=json.load(open('/tmp/lm/things.json')); L=json.load(open('/tmp/lm/lamps.json')); n=0
for l in L:
    for k,t in enumerate(T):
        d=np.array(l['p'])-np.array(t['o'])
        if t['kind'] in('floor_lamp','nightstand','table') and abs(d[0])<.5 and abs(d[2])<.5 and -.05<d[1]<1.6: l['thing']=k; n+=1
json.dump(L,open('/tmp/lm/lamps.json','w')); print('lamps that can break',n)
