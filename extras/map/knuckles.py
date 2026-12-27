"""Brass knuckles. Everybody's hands are different, so everybody gets their own pair: four rings around the first
bones of the closed fingers and a bar through the fist, made to measure from the holds "fists/r" and "fists/l".
Bob's hands in first person aren't quite the ones that others see, so he has another pair for that ("bobbody", see
dump_hands.gd). Run it after grips.py; import_things.gd takes over the list "knuckles"."""
import json, sys, numpy as np, math
from things import *
import things, grips
from scipy.spatial.transform import Rotation as Rn
KB=M('metal','c9973a',gloss=.75); KD=M('metal','8a6526',gloss=.55); KS=M('metal','b9bec4',gloss=.8)
unit=lambda v:np.asarray(v,float)/np.linalg.norm(v)
def basis_to(d):
    """turns an upright shape so that it points along d"""
    d=unit(d); a=np.array([0,1,0.]) if abs(d[1])<.9 else np.array([1,0,0.]); x=unit(np.cross(d,a)); return np.stack([np.cross(d,x),d,x],1)
def placed(s,R,c,make):
    """draws a shape somewhere else, turned"""
    m=np.eye(4); m[:3,:3]=R; m[:3,3]=c; s.T.append(s.T[-1]@m); make(); s.T.pop()
def measure(who,side):
    h=grips.Hand(who,side); v=json.load(open(grips.OUT+'holds_%s.json'%who.removesuffix('body')))['fists/'+side]; f=dict(R=np.array(v[:9]).reshape(3,3),t=np.array(v[9:12]),q=[Rn.from_quat(v[12+4*i:16+4*i]).as_matrix() for i in range(15)])
    G,P=h.matrices(f['R'],f['t'],f['q']); X=h.skin(G,P); out=[]
    for k in (2,3,4,5):
        a,b=P[h.k(k,1)],P[h.k(k,2)]; d=unit(b-a); L=np.linalg.norm(b-a); mine=np.isin(h.dom,(h.k(k,1),h.k(k,2)))
        # the slice of the finger where the ring sits
        best=None
        for part in ((.62,.72,.82,.92) if who!='bob' else (.66,.74,.82)):
            c=a+d*L*part; q=X[mine]-c; near=q[np.abs(q@d)<.0055]
            if len(near)<6: continue
            flat=near-np.outer(near@d,d); m=(flat.max(0)+flat.min(0))/2; r=np.linalg.norm(flat-m,axis=1); r=np.sort(r)[int(len(r)*.85)]
            if best is None or r<best[1]: best=(c+m,r,d)
        out.append(best)
    return out
def pair(who,side):
    def make(s):
        F=measure(who,side); front=np.array([0,0,-1.]); size=np.mean([r for _,r,_ in F]); tube=size*(.46 if who!='bob' else .52); wide=.0105 if who!='bob' else .0135
        axis=unit(np.mean([d for _,_,d in F],0)); centers=[c for c,_,_ in F]
        for i,(c,r,d) in enumerate(F):
            r0=r*(.96 if who!='bob' else 1.06); r1=r0+tube; e=tube*.34
            placed(s,basis_to(d),c,lambda: s.lathe([(r0,-wide/2),(r1-e,-wide/2),(r1,-wide/2+e),(r1,wide/2-e),(r1-e,wide/2),(r0,wide/2),(r0,-wide/2)],(0,0,0),KB,22))
            placed(s,basis_to(d),c,lambda: s.lathe([(r1-.0002,-wide*.17),(r1+.0006,-wide*.13),(r1+.0006,wide*.13),(r1-.0002,wide*.17)],(0,0,0),T_,22))
            out=unit(front-d*(front@d)); tip=c+out*(r1-.0008)   # what hits: a blunt point on every ring
            placed(s,basis_to(out),tip,lambda: s.lathe([(0,0),(tube*.80,0),(tube*.74,tube*.34),(tube*.42,tube*.72),(0,tube*.80)],(0,0,0),KS,12))
        # between the rings
        for (a,ra,_),(b,rb,_) in zip(F[:-1],F[1:]): m=(a+b)/2; g=unit(b-a); placed(s,basis_to(axis),m-axis*0,lambda: s.box((.0062,wide*.86,tube*2.3),(0,0,0),KD,.001))
        # the bar in the fist, and what holds it to the rings
        lo,hi=centers[-1],centers[0]; bar=[np.array([0,p[1],0])*1.0 for p in (hi,lo)]; bar[0]=np.array([hi[0]*.12,hi[1]*.92,hi[2]*.10]); bar[1]=np.array([lo[0]*.12,lo[1]*.92,lo[2]*.10])
        if who=='bob': bar=[b*np.array([1,.9,1])+np.array([.017 if side=='r' else -.017,0,.004]) for b in bar]   # his fingers are too short to reach around it otherwise
        s.tube([bar[0],(bar[0]+bar[1])/2+np.array([0,0,.002]),bar[1]],size*(.62 if who!='bob' else .46),KB,12); [s.tube([b+unit(b-o)*.0004,b+unit(o-b)*.004],size*(.68 if who!='bob' else .52),T_,12) for b,o in ((bar[0],bar[1]),(bar[1],bar[0]))]
        for q in (1,2): c,r,d=F[q]; back=unit(np.array([0,c[1],0])-c); back=unit(back-d*(back@d)); end=bar[0]+(bar[1]-bar[0])*float(np.clip((bar[0][1]-c[1])/(bar[0][1]-bar[1][1]),.1,.9)); s.tube([c+back*(r+tube*.4),end],size*.30,KB,8)
        return dict(sight=(0,.05,0),muzzle=(0,0,-.05))
    return make
if __name__=='__main__':
    for who in sys.argv[1:] or ('jim','bob','bobbody','tucker','james','carl'):
        for side in 'rl': export('knuckles_%s_%s'%(who,side),pair(who,side))
    json.dump(things.ALL,open(OUT+'knuckles.json','w'),default=float); print()
