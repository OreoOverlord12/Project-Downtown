"""pictures of one hold: viewhold.py jim fists/r /tmp/out.png [more holds]"""
import sys,json,numpy as np,cv2
import grips,gripview as gv
who,out=sys.argv[1],sys.argv[2]; rows=[]
d=json.load(open(grips.OUT+'holds_%s.json'%who)); from scipy.spatial.transform import Rotation as Rn
for key in sys.argv[3:]:
    side=key[-1]; h=grips.Hand(who,side); v=d[key]; R=np.array(v[:9]).reshape(3,3); t=np.array(v[9:12]); q=[Rn.from_quat(v[12+4*i:16+4*i]).as_matrix() for i in range(15)]
    P=grips.posed(h,dict(R=R,t=t,q=q)); parts,mid,_=grips.MORE[key][1:] if key in grips.MORE else grips.HOLDS[key]
    sc=gv.scene((300,260),6); gv.add(P,h.T,(.80,.56,.42),True)
    solid=[p for p in parts if p[0] not in '+@']
    if solid: p,T=grips.gun(*solid); gv.add(p,T,(.25,.27,.30))
    for p in parts:
        if p[0]=='@': a,T=grips.shell_at() if p=='@shell' else grips.forward_(p[1:]); gv.add(a,T,(.7,.2,.2))
    m=P.mean(0); rows.append(np.concatenate(gv.look(sc,m,[(0,25),(-60,20),(-110,5),(60,20),(110,5),(180,20)],None,.36),1))
cv2.imwrite(out,np.concatenate(rows,0)); print(out)
