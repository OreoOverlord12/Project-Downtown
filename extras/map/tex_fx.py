"""Pictures for smoke puffs and bullet marks."""
import numpy as np,cv2
r=np.random.default_rng(7)
def fbm(n,o=5,seed=0,s0=4):
    q=np.random.default_rng(seed); a=np.zeros((n,n),np.float32); w=1
    for i in range(o): k=s0*2**i; g=q.normal(size=(k,k)).astype(np.float32); a+=w*cv2.resize(g,(n,n),interpolation=cv2.INTER_CUBIC); w*=.55
    return (a-a.min())/np.ptp(a)
N=256; Y,X=np.mgrid[-1:1:N*1j,-1:1:N*1j].astype(np.float32); sheet=np.zeros((512,512,2),np.float32)
for v in range(4):
    q=np.random.default_rng(v+3); d=np.zeros((N,N),np.float32); h=np.zeros((N,N),np.float32)
    for i in range(15): a=q.uniform(0,6.28); rr=q.uniform(0,.46); s=q.uniform(.20,.42)*(1-.35*rr); cx,cy=rr*np.cos(a),rr*np.sin(a); b=np.sqrt(np.maximum(0,1-((X-cx)**2+(Y-cy)**2)/s**2)); h=np.maximum(h,b*s); d=np.maximum(d,np.clip(b*1.5,0,1))
    n=fbm(N,5,v+11); m=fbm(N,5,v+31,6); rad=np.hypot(X+.25*(n-.5),Y+.25*(m-.5)); f=np.clip((.86-rad)/.62,0,1); soft=f*f*(3-2*f); d=cv2.GaussianBlur(d,(0,0),10); a=np.clip((d*.55+soft*.75)*(.25+1.35*m)-.18,0,1)*soft**.6; h=cv2.GaussianBlur(h*.8+n*.22+m*.10,(0,0),4); gy,gx=np.gradient(h); sh=np.clip(.58+gy*26+gx*8,0,1); y,x=(v//2)*N,(v%2)*N; sheet[y:y+N,x:x+N,0]=cv2.GaussianBlur(a,(0,0),1.6); sheet[y:y+N,x:x+N,1]=cv2.GaussianBlur(sh,(0,0),2)
o=np.zeros((512,512,3),np.uint8); o[...,2]=sheet[...,0]*255; o[...,1]=sheet[...,1]*255; o[...,0]=np.tile(cv2.resize((fbm(256,5,99)*255).astype(np.uint8),(512,512)),(1,1)); cv2.imwrite('/home/claude/class-shooter/textures/puffs.png',o)
# marks: 4 kinds x 2. stone, wood, metal, glass, scorch(2 cells merged later)
M=128; Y,X=np.mgrid[-1:1:M*1j,-1:1:M*1j].astype(np.float32); R=np.hypot(X,Y); A=np.arctan2(Y,X); out=np.zeros((M*2,M*4,4),np.float32)
def put(k,rgb,a): y,x=(k//4)*M,(k%4)*M; out[y:y+M,x:x+M,:3]=rgb; out[y:y+M,x:x+M,3]=np.clip(a,0,1)*np.clip((1-R)*8,0,1)
def edge(seed,amt=.18): q=np.random.default_rng(seed); return 1+amt*sum(np.sin(A*k+q.uniform(0,6))*q.uniform(.3,1)/np.sqrt(k) for k in (2,3,5,7,11,13))/2
for k,s in ((0,1),(4,2)): # stone: light chipped ring, dark hole
    e=edge(s,.35); q=R/e; hole=np.clip((.26-q)/.08,0,1); chip=np.clip((.62-q)/.10,0,1); c=np.full((M,M,3),.80,np.float32)*(0.75+.4*fbm(M,4,s)[...,None]); c=c*(1-hole[...,None])+.07*hole[...,None]; put(k,c,np.maximum(chip*.75,hole)+np.clip((.95-q)/.5,0,1)*.12)
for k,s in ((1,3),): # wood: splintered along x
    q=np.hypot(X*.55,Y*1.25)/edge(s,.45); hole=np.clip((.20-q)/.06,0,1); chip=np.clip((.46-q)/.05,0,1); c=np.array([.80,.62,.40],np.float32)*(.7+.5*fbm(M,4,s)[...,None]); c=c*(1-hole[...,None])+np.array([.06,.04,.03])*hole[...,None]; put(k,c,np.maximum(chip*.9,hole))
q=R; hole=np.clip((.22-q)/.05,0,1); ring=np.exp(-((q-.32)/.09)**2); c=np.full((M,M,3),.72,np.float32)*(1-hole[...,None])+.04*hole[...,None]; put(2,c,np.maximum(ring*.85,hole)+np.clip((.7-q)/.4,0,1)*.25)
q=np.random.default_rng(9); l=np.zeros((M,M),np.uint8)
for i in range(11):
    a=q.uniform(0,6.28); p=np.array([64.,64.]); 
    for j in range(5): n=p+np.array([np.cos(a),np.sin(a)])*q.uniform(6,14); cv2.line(l,tuple((p*16).astype(int)),tuple((n*16).astype(int)),255,1,cv2.LINE_AA,4); p=n; a+=q.normal()*.25
for rr in (16,30): cv2.polylines(l,[np.array([[64+rr*np.cos(t)*q.uniform(.85,1.1),64+rr*np.sin(t)*q.uniform(.85,1.1)] for t in np.linspace(0,6.283,12)[:-1]]).astype(np.int32)],True,140,1,cv2.LINE_AA)
hole=np.clip((.10-R)/.04,0,1); put(3,np.full((M,M,3),.95,np.float32)*(1-hole[...,None])+.1*hole[...,None],np.maximum(l/255.*.85,hole)+np.clip((.35-R)/.3,0,1)*.25)
# scorch: black middle with rays of soot, pale ash around it, so it also shows on dark asphalt
q=np.random.default_rng(12); ray=1+.20*sum(np.sin(A*k+q.uniform(0,6.28))*q.uniform(.5,1) for k in (4,7,11,17,23))/3; f=fbm(M,5,21); g=fbm(M,5,23,8); z=R/ray+.22*(f-.5)
core=np.clip((.52-z)/.24,0,1); core=core*core*(3-2*core); ash=np.clip((.88-z)/.34,0,1)*(.35+.65*g); c=np.full((M,M,3),1.,np.float32)*(np.array([.50,.48,.45])*(1-core[...,None])+np.array([.012,.011,.010])*core[...,None]); put(5,c,np.maximum(core*(.86+.14*g),ash*.62)*np.clip((.97-R)/.12,0,1))
f=fbm(M,5,22); put(6,np.full((M,M,3),.5,np.float32),np.clip((.9-R)*1.5,0,1)*f*.8)
cv2.imwrite('/home/claude/class-shooter/textures/marks.png',(np.clip(np.concatenate([out[...,2::-1],out[...,3:]],2),0,1)*255+.5).astype(np.uint8))
a=cv2.imread('/home/claude/class-shooter/textures/marks.png',-1).astype(np.float32); g=np.full(a.shape[:2]+(3,),150,np.float32); al=a[...,3:]/255; p=g*(1-al)+a[...,:3]*al; b=cv2.imread('/home/claude/class-shooter/textures/puffs.png'); s=np.zeros((512,512,3),np.uint8); t=b[...,2:]/255.; s=(np.array([200,150,110])*(1-t)+(b[...,1:2]*.8+50)*t).clip(0,255).astype(np.uint8); cv2.imwrite('/tmp/fx.png',np.vstack([p.astype(np.uint8),s]))
