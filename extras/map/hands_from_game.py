"""The hands that grips.py needs, taken out of the game's own models (written by extras/tests/dump_hands.gd)."""
import numpy as np
OUT='/home/claude/art/out/'
for who in ('jim','bob','tucker','james','carl','jimbody','bobbody','tuckerbody','jamesbody','carlbody'): # "body": the hands others see
    raw=open(OUT+'arms_%s.bin'%who,'rb').read(); n,m,j=np.frombuffer(raw,np.int32,3); o=12
    def take(t,c,w):
        global o; a=np.frombuffer(raw,t,c*w,o).reshape(c,w) if w>1 else np.frombuffer(raw,t,c,o); o+=c*w*4; return a
    P=take(np.float32,n,3); I=take(np.int32,m,1).reshape(-1,3)[:,[0,2,1]]; B=take(np.int32,n,4); W=take(np.float32,n,4); J=take(np.float32,j,3)
    for s,hand,first in (('l',8,21),('r',12,36)):
        w=np.zeros((n,j)); [np.add.at(w,(np.arange(n),B[:,k]),W[:,k]) for k in range(4)]
        mine=w[:,hand]+w[:,first:first+15].sum(1); f=I[(mine[I]>.02).all(1)]; u,inv=np.unique(f,return_inverse=True); T=inv.reshape(-1,3)
        # corners in the same place are one corner, so the surface is closed
        q,iv=np.unique(np.round(P[u],6),axis=0,return_inverse=True); iv=iv.reshape(-1); T=iv[T]; T=T[(T[:,0]!=T[:,1])&(T[:,1]!=T[:,2])&(T[:,2]!=T[:,0])]; first_of=np.zeros(len(q),int); first_of[iv]=np.arange(len(u)); FW=w[u][first_of][:,first:first+15]
        # normals should point out of the hand
        c=q.mean(0); a=q[T]; vol=np.einsum('ij,ij->i',a[:,0]-c,np.cross(a[:,1]-c,a[:,2]-c)).sum()/6
        if vol<0: T=T[:,[0,2,1]]
        np.savez(OUT+'hand_%s_%s.npz'%(who,s),P=q,T=T,W=FW,J=J[[hand]+list(range(first,first+15))]); print(who,s,len(q),len(T),'volume %.0f cm3'%(abs(vol)*1e6))
