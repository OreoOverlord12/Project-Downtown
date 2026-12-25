"""Leaf cards and clouds."""
import numpy as np, cv2, sys
sys.argv=['x']
exec(open('/home/claude/art/textures.py').read().split("L=[]  # (name")[0])
S=512; K=2
im=np.zeros((S*K,S*K,4),np.uint8); im[...,:3]=(46,92,60)[::1]
r=np.random.default_rng(11)
def leaf(cx,cy,l,w,an,c):
    t=np.linspace(0,1,14); wd=np.sin(np.pi*t**.8)*w; ax=np.array([np.cos(an),np.sin(an)]); ay=np.array([-ax[1],ax[0]]); cur=(t-.5)**2*l*.25
    pts=[]; mid=[]
    for sg,ts in ((1,range(14)),(-1,range(13,-1,-1))):
        for i in ts: p=np.array([cx,cy])+ax*l*(t[i]-.5)+ay*(sg*wd[i]+cur[i]); pts.append(p)
    pts=(np.array(pts)*8).astype(np.int32); b=tuple(int(q) for q in c)+(255,); cv2.fillPoly(im,[pts],b,cv2.LINE_AA,3)
    half=[np.array([cx,cy])+ax*l*(t[i]-.5)+ay*(wd[i]+cur[i]) for i in range(14)]+[np.array([cx,cy])+ax*l*(t[i]-.5)+ay*cur[i] for i in range(13,-1,-1)]
    cv2.fillPoly(im,[(np.array(half)*8).astype(np.int32)],tuple(int(min(255,q*1.22)) for q in c)+(255,),cv2.LINE_AA,3)
for i in range(150):
    a=r.random()*6.283; q=r.random()**.55*S*K*.41; cx,cy=S*K/2+np.cos(a)*q,S*K/2+np.sin(a)*q; g=r.uniform(.62,1.15)*(0.72+.28*(1-q/(S*K*.42))); leaf(cx,cy,r.uniform(110,170),r.uniform(20,30),a+r.normal(0,.7),np.array([38+r.uniform(-8,10),118+r.uniform(-14,16),72+r.uniform(-20,28)])*g)
out=cv2.resize(im,(S,S),interpolation=cv2.INTER_AREA); cv2.imwrite('/home/claude/art/tex/leaf.png',out)  # BGR order on purpose: 38,118,72 = blue,green,red
c=noise(2.0,200)*.70+noise(1.55,201)*.30; d=np.clip((c-.53)/.17,0,1); d=d*d*(3-2*d); big=1024
D=cv2.resize(np.pad(d,8,'wrap'),(big+32,big+32),interpolation=cv2.INTER_CUBIC)[16:-16,16:-16]; def_=lambda b,sd: cv2.resize(np.pad(noise(b,sd),8,'wrap'),(big+32,big+32),interpolation=cv2.INTER_CUBIC)[16:-16,16:-16]
D=np.clip(D*1.12-.16*(1-D)*def_(1.2,205)*1.6,0,1); pad=lambda v,s_: cv2.GaussianBlur(np.pad(v,90,'wrap'),(0,0),s_)[90:-90,90:-90]
under=np.clip(pad(np.roll(D,(-26,-14),(0,1)),20)*1.25-.25,0,1); shade=np.clip(1-.36*under*D,0,1); lo=np.array([.70,.76,.86]); hi=np.array([1,.995,.98]); rgb=lo+(hi-lo)*ss(.62,1,shade)[...,None]
a=np.concatenate([np.clip(rgb,0,1)*255,(np.clip(D,0,1)**.9*245)[...,None]],2).astype(np.uint8); Image.fromarray(a,'RGBA').save('/home/claude/class-shooter/textures/clouds.png')
