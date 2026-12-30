"""Every surface in the city, drawn from scratch. 512x512, seamless, sRGB."""
import numpy as np, cv2, json, os, sys
from PIL import Image, ImageDraw, ImageFont
N=512
Y,X=np.mgrid[0:N,0:N].astype(np.float32)
OUT='/home/claude/art/tex'; os.makedirs(OUT,exist_ok=True)
F='/home/claude/art/fonts/'
_c={}
def noise(beta,seed,ax=1.0,ay=1.0):
    """seamless cloud noise 0..1; bigger beta = softer; ax/ay stretch it"""
    k=(beta,seed,ax,ay)
    if k in _c: return _c[k]
    r=np.random.default_rng(seed); f=np.fft.rfft2(r.standard_normal((N,N)))
    fy=np.fft.fftfreq(N)[:,None]*N*ay; fx=np.fft.rfftfreq(N)[None,:]*N*ax
    q=np.sqrt(fx*fx+fy*fy); q[0,0]=1
    f*=q**(-beta/1.0); f[0,0]=0
    v=np.fft.irfft2(f,(N,N)); v=(v-v.mean())/v.std()
    _c[k]=np.clip(v*0.22+0.5,0,1).astype(np.float32); return _c[k]
def col(h): return np.array([int(h[i:i+2],16)/255 for i in (0,2,4)],np.float32)
def flat(c): return np.ones((N,N,3),np.float32)*(col(c) if isinstance(c,str) else np.array(c,np.float32))
def mix(a,b,t):
    t=np.asarray(t,np.float32); t=t[...,None] if t.ndim==2 else t
    return a+(b-a)*t
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def blur(v,s): 
    p=int(s*3)+1; w=np.pad(v,((p,p),(p,p))+((0,0),)*(v.ndim-2),'wrap'); w=cv2.GaussianBlur(w,(0,0),s); return w[p:-p,p:-p]
def relief(h,amt=1.0):
    """light from the upper left on a height map -> multiply factor"""
    gx=np.roll(h,-1,1)-np.roll(h,1,1); gy=np.roll(h,-1,0)-np.roll(h,1,0)
    return np.clip(1+amt*(gx*0.6+gy*0.9),0.45,1.6)[...,None]
def cells(nx,ny,shift=0.0,gap=2.0,soft=1.5,jit=0.0):
    """grid of tiles/bricks -> (random per cell a,b, mask 1 inside 0 in the gap, cell u, cell v)"""
    ch=N/ny; cw=N/nx
    row=np.floor(Y/ch).astype(int); off=(row%2)*shift*cw if np.isscalar(shift) else shift[row%len(shift)]*cw
    x=(X-off)%N; c=np.floor(x/cw).astype(int); u=x/cw-c; v=Y/ch-row
    r=np.random.default_rng(nx*1000+ny); t1=r.random((ny,nx)); t2=r.random((ny,nx))
    d=np.minimum(np.minimum(u,1-u)*cw,np.minimum(v,1-v)*ch)
    return t1[row%ny,c%nx].astype(np.float32),t2[row%ny,c%nx].astype(np.float32),ss(gap*0.5,gap*0.5+soft,d),u,v
def rnd(ny,nx,seed): return np.random.default_rng(seed).random((ny,nx)).astype(np.float32)
L=[]  # (name, meters, image)
def add(name,meters,img,gloss=0.0): L.append((name,meters,np.clip(img,0,1),gloss))

# ---------------------------------------------------------------- ground
add('plain',2,flat('ffffff')*(0.965+0.05*noise(1.2,1)[...,None]))
g=noise(0.15,2); a=flat('55565a')*(0.86+0.28*g[...,None]); a=mix(a,a*0.80,ss(.55,.8,noise(1.7,3))*0.6); a=mix(a,flat('7d7c79'),ss(.80,.9,noise(.05,4))*0.45)
crack=np.abs(noise(1.5,5)-.5); a=mix(a,flat('35363a'),(1-ss(.0015,.005,crack))*0.55*ss(.45,.6,noise(1.6,6))); add('asphalt',4,a)
t1,t2,m,u,v=cells(2,2,0,4,3); b=flat('b3afa6')*(0.93+0.10*t1[...,None])*(0.92+0.16*noise(.7,7)[...,None]); b=b*(0.95+0.1*noise(.05,8)[...,None])
b=mix(b,b*0.86,ss(.6,.85,noise(1.6,9))*.5); add('sidewalk',3,mix(flat('77736b'),b,m)*relief(blur(m,1.2),.5))
c=flat('a9a69f')*(0.90+0.2*noise(1.0,10)[...,None])*(0.96+.08*noise(.05,11)[...,None]); add('concrete',3,mix(c,c*.82,ss(.6,.9,noise(1.8,12))*.5))
def grass():
    r=np.random.default_rng(5); im=np.zeros((N,N,3),np.uint8); im[:]=(np.array([62,86,38])).astype(np.uint8)
    for i in range(16000):
        x,y=r.random(2)*N; l=r.uniform(5,13); an=r.normal(-1.57,.5); s=r.random(); c=np.array([58+66*s,92+62*s,34+26*s])*r.uniform(.75,1.1)
        x2,y2=x+np.cos(an)*l,y+np.sin(an)*l
        for ox in (0,-N,N):
            for oy in (0,N,-N):
                if -14<x+ox<N+14 and -14<y+oy<N+14: cv2.line(im,(int((x+ox)*8),int((y+oy)*8)),(int((x2+ox)*8),int((y2+oy)*8)),tuple(int(q) for q in c),1,cv2.LINE_AA,3)
    im=im.astype(np.float32)/255; return im*(0.82+.36*noise(1.5,13)[...,None])
add('grass',2.5,grass())
d=mix(flat('6f5a41'),flat('8a7355'),noise(.8,14)); d=mix(d,flat('4c3d2c'),ss(.6,.8,noise(.4,15))*.6); add('dirt',2.5,d)
# ---------------------------------------------------------------- bricks
def brick(cols,mortar,seed,meters=1.8,wear=.35):
    t1,t2,m,u,v=cells(8,24,.5,3.0,2.0); c=np.stack([col(q) for q in cols]); k=(t1*len(cols)).astype(int)%len(cols)
    im=c[k]*(0.86+.28*t2[...,None]); im=im*(0.88+.24*noise(.35,seed)[...,None]); h=blur(m,1.3)+.12*noise(.3,seed+1)
    im=mix(col(mortar)*(0.9+.2*noise(.2,seed+2)[...,None]),im,m)*relief(h,.55); return mix(im,im*.78,ss(.55,.85,noise(1.8,seed+3))*wear),meters
for n,c,mo,s in [('brick_red',['9a4a38','8c4132','a65744','7e3a2f','93503d'],'b8aa9a',20),('brick_tan',['b8966a','a98660','c5a578','9c7b58','b98f66'],'c9bfae',30),('brick_dark',['5b4a45','4e403d','675550','54443f','6f5b52'],'8d857c',40),('brick_white',['e8e4dc','dedad1','f0ece4','d6d1c7','e5dfd4'],'c4beb2',50)]:
    im,me=brick(c,mo,s); add(n,me,im)
# ---------------------------------------------------------------- walls
s1=noise(.45,60); add('stucco',2,flat('f1efe9')*(0.93+.1*noise(1.4,61)[...,None])*relief(s1*.9,1.1))
lap=(Y/N*10)%1; h=1-lap; w=flat('f4f2ec')*(0.93+.1*noise(.8,62,.15,2)[...,None]); w*=(1-.42*(1-ss(0,.07,lap)))[...,None]*(1.0-.10*lap)[...,None]; add('siding',2,w)
add('paint',2,flat('f5f3ee')*(0.965+.05*noise(1.3,63)[...,None])*relief(noise(.35,64)*.25,.7))
wp=flat('efe9dc'); st=(np.floor(X/N*16)%2); wp=mix(wp,wp*.93,st.astype(np.float32)); r=np.hypot(((X/N*8+.25)%1-.5),((Y/N*8+(np.floor(X/N*8+.25)%2)*.5)%1-.5)); wp=mix(wp,wp*.86,1-ss(.07,.10,r)); add('wallpaper',1.6,wp)
t1,t2,m,u,v=cells(10,20,.5,2.6,1.6); add('subway_tile',1.5,mix(flat('b9b7b1'),flat('f3f3ef')*(0.95+.06*t1[...,None]),m)*relief(blur(m,1.5),.7),.5)
t1,t2,m,u,v=cells(5,5,0,3,2); sp=ss(.72,.78,noise(.1,66)); add('ceiling_tile',3,mix(flat('9a9a97'),mix(flat('e9e8e2')*(0.97+.04*t1[...,None]),flat('bdbcb6'),sp*.6),m)*relief(blur(m,2.2),.6))
pan=(X/N*6)%1; pw=flat('eeeae0')*(0.93+.1*noise(.9,67,2,.12)[...,None]); pw*=(1-.4*(1-ss(0,.05,np.minimum(pan,1-pan))))[...,None]; add('panelling',1.8,pw)
# ---------------------------------------------------------------- floors
def planks(cols,seed,rows=8,gap=1.6):
    r=np.random.default_rng(seed); im=np.zeros((N,N,3),np.float32); hh=N//rows; g=noise(.75,seed,.10,3.2); fine=noise(.3,seed+1,.06,2)
    for i in range(rows):
        cuts=np.sort(r.choice(np.arange(8),2,replace=False))*N//8; y0=i*hh
        for j in range(2):
            a=cuts[j]; b=cuts[(j+1)%2]+(N if j==1 else 0); c=col(cols[r.integers(len(cols))])*r.uniform(.88,1.12)
            xs=np.arange(a,b)%N; sh=r.integers(N); 
            t=np.roll(g,sh,1)[y0:y0+hh][:,xs]; f=np.roll(fine,sh,0)[y0:y0+hh][:,xs]
            im[y0:y0+hh,xs]=c*(0.74+.40*t+.14*f)[...,None]
            for e in (0,1): im[y0:y0+hh,(a+e)%N]*=.62
        im[y0]*=.55; im[y0+1]*=.8
    return im
add('wood_floor',1.7,planks(['b07a48','a56f40','bd8854','9a663b','b37d4c'],70),.35)
add('wood_floor_dark',1.7,planks(['6a4630','5d3d2a','75503a','543624','694531'],72),.35)
t1,t2,m,u,v=cells(4,4,0,2.4,1.6); chk=((np.floor(X/N*4)+np.floor(Y/N*4))%2); im=mix(flat('e9e4d8'),flat('2f3236'),chk.astype(np.float32)); im=im*(0.94+.1*noise(.9,74)[...,None])*(0.96+.07*t1[...,None]); add('checker',1.8,mix(flat('8b8780'),im,m)*relief(blur(m,1.2),.3),.6)
im=mix(flat('cfc3ae'),flat('bcae97'),noise(.9,75))*(0.95+.08*t2[...,None]); add('tile_beige',1.8,mix(flat('948a7a'),im,m)*relief(blur(m,1.4),.45),.4)
im=flat('8d9196')*(0.94+.1*noise(.9,76)[...,None])*(0.95+.08*t1[...,None]); im=mix(im,flat('6d7177'),ss(.66,.74,noise(.12,77))*.5); add('tile_grey',2.4,mix(flat('63666a'),im,ss(.2,1,m)),.4)
cp=flat('f0eeea')*(0.78+.34*noise(.02,78)[...,None])*(0.92+.14*noise(1.3,79)[...,None]); add('carpet',1.2,cp)
# ---------------------------------------------------------------- roofs, metal
ro=flat('5c5a58')*(0.7+.6*noise(.02,80)[...,None])*(0.88+.22*noise(1.5,81)[...,None]); add('roof_gravel',2.5,ro)
t1,t2,m,u,v=cells(8,10,.5,2,1.5); sh=flat('f2efea')*(0.72+.3*t1[...,None])*(0.86+.26*noise(.15,82)[...,None]); sh*=(1-.5*ss(.80,1,v)*1)[...,None]; add('shingles',2,mix(flat('6b6865'),sh,m))
co=.5+.5*np.sin(X/N*np.pi*2*10); add('corrugated',2,flat('e6e8ea')*(0.60+.42*co)[...,None]*(0.93+.12*noise(1.3,83)[...,None]),.3)
br=noise(.35,84,.04,3); add('metal',1.5,flat('d9dcdf')*(0.86+.24*br)[...,None]*(0.94+.1*noise(1.4,85)[...,None]),.7)
ru=noise(1.0,86); me=flat('8a8d90')*(0.85+.25*noise(.5,87)[...,None]); add('metal_worn',1.5,mix(me,flat('7a4a2c')*(0.8+.4*noise(.3,88)[...,None]),ss(.62,.80,ru)*.8),.25)
# ---------------------------------------------------------------- furniture
wg=noise(.8,90,.09,2.6); wf=noise(.3,91,.05,1.6); rings=.5+.5*np.sin((Y/N*2+wg*3.2)*np.pi*6)
add('wood',1.0,flat('d9b487')*(0.70+.30*wg+.14*wf+.10*rings)[...,None],.3)
fx=(np.floor(X/4)+np.floor(Y/4))%2; add('fabric',.6,flat('efeeec')*(0.80+.12*fx.astype(np.float32)+.18*noise(.1,92))[...,None])
le=noise(.55,93); add('vinyl',.8,flat('f0efed')*(0.88+.14*le)[...,None]*relief(le*.35,.8),.45)
mb=np.abs(noise(1.35,94)-.5)*2; ma=mix(flat('eceae5'),flat('a7a5a2'),(1-ss(.0,.10,mb))*.55)*(0.95+.08*noise(1.5,95)[...,None]); add('marble',1.2,ma,.7)
gr=noise(.06,96); add('granite',.8,mix(mix(flat('4a4643'),flat('8d857c'),ss(.45,.7,gr)),flat('1f1e1e'),ss(.62,.75,noise(.1,97))),.6)
cb=flat('b98f60')*(0.92+.12*noise(.8,98)[...,None])*(0.96+.06*(np.floor(X/3)%2)[...,None]); add('cardboard',1.0,cb)
bk=noise(.7,99,2.6,.18); add('bark',1.2,mix(flat('4a3a2b'),flat('7b654c'),bk)*relief(bk,1.2))
# ---------------------------------------------------------------- things on shelves
def books(seed):
    r=np.random.default_rng(seed); im=np.zeros((N,N,3),np.float32); pal=['7c2f2a','2f4a6b','3d5a3f','8a6a35','4b3557','a14b2e','2b2f3a','c2a878','5c7a86','9d8f7c','6b1f2b','d8d0c0']
    for row in range(4):
        y0=row*128; x=0; im[y0:y0+128]=np.array([.13,.085,.055],np.float32)
        while x<N:
            w=int(r.integers(12,30)); h=int(r.integers(84,118)); c=col(pal[r.integers(len(pal))])*r.uniform(.8,1.15); x1=min(N,x+w); 
            sh=1-.45*np.abs(np.linspace(-1,1,x1-x))**3; im[y0+128-h:y0+128,x:x1]=c*sh[None,:,None]
            q=r.random(); 
            for yy in ((.2,.24) if q<.5 else (.15,.18,.78,.81)): im[y0+128-int(h*(1-yy))-2:y0+128-int(h*(1-yy))+1,x+1:x1-1]=np.clip(c*1.9+.12,0,1)
            if q>.35: a=y0+128-int(h*.62); im[a:a+int(h*.3),x+w//2-2:x+w//2+2]=np.clip(c*1.7+.15,0,1)
            x=x1+int(r.integers(0,2))
    return im
add('books',1.4,books(7))
def goods(seed):
    r=np.random.default_rng(seed); im=np.full((N,N,3),.09,np.float32); pal=['d6402f','f0b429','2f7fc4','47a05a','e87b2c','f4efe2','7c4aa0','1f9aa0','e8567a','c9d13f','30343c','b5722f']
    for row in range(4):
        y0=row*128; x=0
        while x<N:
            w=int(r.choice([22,28,34,42,52])); n=int(r.integers(1,4)); h=int(r.integers(64,112)); c=col(pal[r.integers(len(pal))]); c2=col(pal[r.integers(len(pal))]); rd=r.random()<.4
            for k in range(n):
                x1=min(N,x+w-2)
                if x1-x<8: break
                sh=(1-.55*np.abs(np.linspace(-1,1,x1-x))**2.5) if rd else np.linspace(1.05,.9,x1-x); a=y0+126-h; im[a:y0+126,x:x1]=c*sh[None,:,None]
                im[a+int(h*.3):a+int(h*.62),x+1:x1-1]=c2*sh[None,1:-1,None]; im[a+int(h*.42):a+int(h*.47),x+4:x1-4]=.95; im[a+int(h*.52):a+int(h*.54),x+6:x1-6]=.9
                if rd: im[a:a+5,x+3:x1-3]=np.clip(c*1.5,0,1)
                x+=w
            x+=int(r.integers(0,3))
        im[y0+126:y0+128]=.5
    return im
add('goods',1.6,goods(3))
def bottles(seed):
    r=np.random.default_rng(seed); im=np.zeros((N,N,3),np.float32)+np.array([.12,.14,.16],np.float32); pal=['c23b2a','2a7a3f','d98e24','4a2a18','e8e2d0','2c62a8','7ab04a','e0506a']
    for row in range(4):
        y0=row*128
        for i in range(16):
            c=col(pal[r.integers(len(pal))]) if i%2==0 else c; x=i*32; xs=np.linspace(-1,1,26); sh=.35+.75*np.sqrt(np.clip(1-xs**2,0,1))
            im[y0+44:y0+124,x+3:x+29]=c*sh[None,:,None]; 
            for q in range(18): ww=int(26*(.38+.62*(q/18)**1.6))//2; im[y0+26+q,x+16-ww:x+16+ww]=c*.8
            im[y0+14:y0+27,x+11:x+21]=c*.7; im[y0+10:y0+16,x+10:x+22]=.85; im[y0+66:y0+98,x+3:x+29]=np.array([.94,.92,.86])*sh[None,:,None]; im[y0+76:y0+84,x+6:x+26]=col(pal[(i*3+row)%8])
            im[y0+46:y0+122,x+7:x+9]+=.35
    return np.clip(im,0,1)
add('bottles',1.6,bottles(4),.5)
def rug():
    im=flat('7c2e2a'); bx=np.minimum(np.minimum(X,N-1-X),np.minimum(Y,N-1-Y)); 
    for a,b,c in ((0,14,'d9c39a'),(14,46,'23344d'),(46,54,'d9c39a')): im=mix(im,flat(c),((bx>=a)&(bx<b)).astype(np.float32))
    ang=(np.abs((X/N*8)%1-.5)+np.abs((Y/N*8)%1-.5)); im=mix(im,flat('d9c39a'),((ang<.16)&(bx>58)).astype(np.float32)); im=mix(im,flat('2f4664'),((ang>.40)&(ang<.46)&(bx>58)).astype(np.float32))
    dd=np.abs(((X+Y)/N*24)%1-.5); im=mix(im,flat('b98a4a'),((dd<.12)&(bx>=22)&(bx<38)).astype(np.float32)); return im*(0.82+.3*noise(.02,100)[...,None])
add('rug',N/200,rug())
# ---------------------------------------------------------------- far away buildings (windows)
def facade(wall,seed,nx=4,ny=4,lit=.12):
    r=np.random.default_rng(seed); im=flat(wall)*(0.92+.14*noise(.4,seed)[...,None]); cw=N//nx; ch=N//ny
    for j in range(ny):
        for i in range(nx):
            x0=i*cw+int(cw*.24); x1=(i+1)*cw-int(cw*.24); y0=j*ch+int(ch*.20); y1=(j+1)*ch-int(ch*.20)
            im[y0-6:y1+8,x0-6:x1+6]*=1.12; im[y1+3:y1+9,x0-9:x1+9]=np.clip(col(wall)*1.35,0,1); im[y1+9:y1+12,x0-9:x1+9]*=.6
            t=np.linspace(0,1,y1-y0)[:,None,None]; g=col('8fa9b8')*(1-t)+col('3d4c58')*t
            if r.random()<lit: g=np.ones_like(g)*col('e9c98d')
            im[y0:y1,x0:x1]=g*r.uniform(.8,1.1); cur=r.random()
            if cur<.5: k=int((y1-y0)*r.uniform(.25,.6)); im[y0:y0+k,x0:x1]=col('ddd6c6')*.85
            im[y0:y1,(x0+x1)//2-2:(x0+x1)//2+2]=col('e6e2d8')*.9; im[(y0+y1)//2-2:(y0+y1)//2+2,x0:x1]=col('e6e2d8')*.9
            im[y0:y0+3,x0:x1]*=.5; im[y0:y1,x0:x0+2]*=.6
    return im
for n,w,s in [('facade_red','93503f',110),('facade_tan','c2a37a',111),('facade_grey','9b9d9f',112),('facade_cream','d9cdb4',113)]: add(n,12,facade(w,s))
# ================================================================ signs and posters: one big sheet
S=2048
class Sheet:
    def __init__(s): s.im=Image.new('RGB',(S,S),(128,128,128)); s.rects={}; s.x=0; s.y=0; s.row=0
    def put(s,name,im,at=None):
        w,h=im.size
        if at: s.im.paste(im,at); s.rects[name]=[*at,w,h]; [s.im.paste(im.crop(a).resize(z),p) for a,z,p in (((w-1,0,w,h),(4,h),(at[0]+w,at[1])),((0,h-1,w,h),(w,4),(at[0],at[1]+h)))]; return
        if s.x+w+8>S: s.x=0; s.y+=s.row+8; s.row=0
        assert s.y+h<=S,(name,'sheet full'); s.im.paste(im,(s.x,s.y)); s.rects[name]=[s.x,s.y,w,h]
        # smear edges so mipmaps don't bleed
        e=im.crop((w-1,0,w,h)).resize((4,h)); s.im.paste(e,(s.x+w,s.y)); e=im.crop((0,h-1,w,h)).resize((w,4)); s.im.paste(e,(s.x,s.y+h))
        s.x+=w+8; s.row=max(s.row,h)
sheet=Sheet()
def font(n,s): return ImageFont.truetype(F+n+'.ttf',s)
def canvas(w,h,bg): return Image.new('RGB',(w*2,h*2),'#'+bg)
def text(d,xy,s,f,size,fill,anchor='mm',maxw=None):
    while True:
        ft=font(f,int(size*2)); 
        if maxw is None or d.textlength(s,font=ft)<=maxw*2: break
        size*=.95
    d.text((xy[0]*2,xy[1]*2),s,font=ft,fill='#'+fill,anchor=anchor)
AT={}   # signs with a fixed place on the sheet
def done(name,im,grain=6):
    im=im.resize((im.width//2,im.height//2),Image.LANCZOS); a=np.asarray(im).astype(np.float32); r=np.random.default_rng(len(name)); a+=r.normal(0,grain*.5,a.shape[:2])[...,None]; sheet.put(name,Image.fromarray(np.clip(a,0,255).astype(np.uint8)),AT.get(name))
def box(d,x0,y0,x1,y1,fill=None,outline=None,w=0,r=0): d.rounded_rectangle([x0*2,y0*2,x1*2,y1*2],r*2,fill=None if fill is None else '#'+fill,outline=None if outline is None else '#'+outline,width=w*2)
def ell(d,x0,y0,x1,y1,fill): d.ellipse([x0*2,y0*2,x1*2,y1*2],fill='#'+fill)
# menu board above the diner counter
im=canvas(1000,250,'23282b'); d=ImageDraw.Draw(im)
for i,(t,items) in enumerate([('BREAKFAST',[('Two Eggs & Toast','6.50'),('Pancake Stack','7.25'),('Breakfast Burrito','8.00'),('Waffles','7.00'),('Home Fries','3.75')]),('BURGERS',[('Classic Burger','8.50'),('Cheeseburger','9.00'),('Bacon Double','11.50'),('Veggie Burger','9.25'),('Patty Melt','9.75')]),('PLATES',[('Chicken & Mash','12.00'),('Meatloaf','11.25'),('Fish & Chips','12.50'),('Mac & Cheese','8.75'),('House Salad','7.50')]),('DRINKS & PIE',[('Milkshake','5.00'),('Coffee','2.25'),('Iced Tea','2.50'),('Apple Pie','4.50'),('Root Beer Float','5.25')])]):
    x=14+i*248; box(d,x,12,x+234,238,'2f3639',r=6); text(d,(x+117,36),t,'bebas-neue',34,'f2b84b')
    for k,(a,b) in enumerate(items): text(d,(x+12,72+k*33),a,'bebas-neue',23,'f0ece2','lm'); text(d,(x+222,72+k*33),b,'bebas-neue',23,'f2b84b','rm')
done('menu_board',im)
def poster(name,w,h,bg,fn): im=canvas(w,h,bg); d=ImageDraw.Draw(im); fn(d,w,h); done(name,im)
def p1(d,w,h): ell(d,30,30,w-30,w-30,'f2b84b'); box(d,60,w*.62,w-60,w*.70,'d6472f'); text(d,(w/2,h*.72),'SUNNY',"alfa-slab-one",60,'f7efe0',maxw=w-24); text(d,(w/2,h*.84),'mornings start here','pacifico',22,'f7efe0',maxw=w-24)
poster('poster_sun',250,350,'2b5d73',p1)
def p2(d,w,h):
    for i,c in enumerate(['e8563f','f0a23a','f5d262','7fb069','3f7cac']): ell(d,w/2-110+i*20,40+i*20,w/2+110-i*20,260-i*20,c)
    text(d,(w/2,h*.83),'LIVE MUSIC','anton',46,'1d2630',maxw=w-20); text(d,(w/2,h*.94),'FRIDAY NIGHTS','bebas-neue',26,'1d2630')
poster('poster_music',250,350,'efe4cf',p2)
def p3(d,w,h):
    d.polygon([(0,h*1.3),(w*.7,h*.6),(w*1.2,h*1.05),(w*1.6,h*.7),(w*2,h*1.1),(w*2,h*2),(0,h*2)],fill='#3d6b57'); d.polygon([(0,h*1.6),(w*.9,h*1.05),(w*2,h*1.5),(w*2,h*2),(0,h*2)],fill='#2a4d40'); ell(d,w*.6,30,w*.6+64,94,'f7d57e'); text(d,(w/2,h*.88),'GET OUTSIDE','bebas-neue',42,'f4ecd8',maxw=w-20)
poster('poster_hills',250,350,'a9cfd6',p3)
def p4(d,w,h): box(d,14,14,w-14,h-14,None,'f7efe0',5); text(d,(w/2,h*.30),'LOST','anton',64,'f7efe0'); text(d,(w/2,h*.45),'CAT','anton',64,'f7efe0'); ell(d,w*.28,h*.54,w*.72,h*.80,'f0a23a'); d.polygon([(w*.60,h*1.16),(w*.62,h*1.02),(w*.80,h*1.10)],fill='#f0a23a'); d.polygon([(w*1.40,h*1.16),(w*1.38,h*1.02),(w*1.20,h*1.10)],fill='#f0a23a'); ell(d,w*.40,h*.63,w*.45,h*.67,'20242a'); ell(d,w*.55,h*.63,w*.60,h*.67,'20242a'); text(d,(w/2,h*.89),'answers to Waffles','pacifico',19,'f7efe0')
poster('poster_cat',250,350,'8d3b43',p4)
def p5(d,w,h):
    r=np.random.default_rng(3); pal=['e8563f','3f7cac','f5d262','2f3b44','7fb069','f0a23a']
    for i in range(7):
        for j in range(9): c=pal[r.integers(6)]; x,y=i*36,j*39; (ell(d,x,y,x+36,y+39,c) if r.random()<.5 else box(d,x,y,x+36,y+39,c))
poster('art_shapes',250,350,'f4ecd8',p5)
def p6(d,w,h):
    for i in range(9): c=['1f3b57','2b5474','3b7291','5a93ab','8bb6bf','c4d3c3','eecb9a','ee9f6a','d9694f'][8-i]; box(d,0,h-(i+1)*h/9,w,h-i*h/9,c)
    ell(d,w*.55,h*.28,w*.75,h*.28+w*.2,'f9e4b0')
poster('art_sunset',350,250,'d9694f',p6)
def p7(d,w,h):
    r=np.random.default_rng(9)
    for i in range(60): x,y=r.random()*w,r.random()*h; s=r.uniform(10,46); ell(d,x-s,y-s*.6,x+s,y+s*.6,['5d7a5a','86a06e','b7bd84','40584a','d6c68a','c98d5a'][r.integers(6)])
poster('art_leaves',350,250,'e6dcc0',p7)
# street and shop signs
def plate(name,w,h,bg,fg,t,f='bebas-neue',size=None,border=True):
    im=canvas(w,h,bg); d=ImageDraw.Draw(im)
    if border: box(d,3,3,w-3,h-3,None,fg,2,6)
    ls=t.split('\n'); 
    for i,s in enumerate(ls): text(d,(w/2,h*(i+.5)/len(ls)+2),s,f,size or h/len(ls)*.78,fg,maxw=w-18)
    done(name,im,4)
plate('st_main',300,62,'1f6b45','ffffff','MAIN ST'); plate('st_west',300,62,'1f6b45','ffffff','WEST AVE'); plate('st_east',300,62,'1f6b45','ffffff','EAST AVE')
plate('no_parking',150,220,'f4f2ec','c0322b','NO\nPARKING\nANY\nTIME'); plate('bus_stop',150,220,'2a5fa5','ffffff','BUS\nSTOP\n12'); plate('open',200,90,'20242a','ff6a4d','OPEN','righteous'); plate('employees',220,90,'e9e4d6','30343a','EMPLOYEES\nONLY')
plate('restroom',180,80,'30506e','ffffff','RESTROOM'); plate('exit',180,70,'1d5c38','eafff0','EXIT','anton'); plate('sale',220,130,'d6402f','fff3d0','SALE','anton'); plate('hours',150,190,'f4f2ec','2b2f35','OPEN\nMON-SAT\n7AM-10PM\nSUNDAY\n8AM-9PM')
plate('fresh',420,90,'2f7d4a','f7f4e8','FRESH FRUIT & VEGETABLES'); plate('dairy',420,90,'2c62a8','f7f4e8','MILK & COLD DRINKS'); plate('checkout',300,90,'d6402f','fff3d0','CHECKOUT'); plate('snacks',420,90,'d98e24','fff8e6','SNACKS & CANDY')
plate('wash',420,90,'2b8ca3','f2fbfb','WASH  2.50   DRY  1.75'); plate('coffee_menu',300,380,'2b2622','f0e3cd','ESPRESSO  2.75\nLATTE  4.25\nCAPPUCCINO  4.25\nMOCHA  4.75\nCOLD BREW  4.00\nBAGEL  3.25\nMUFFIN  3.00','bebas-neue',None,True)
plate('new_books',420,90,'5a2f45','f6e9d2','NEW THIS WEEK','alfa-slab-one'); plate('records',420,90,'23262b','f2b84b','ROCK   JAZZ   SOUL   BLUES')
# license plates and the like
plate('plate1',160,80,'f2efe4','27406b','7KX 294'); plate('plate2',160,80,'f2efe4','27406b','4BD 816'); plate('plate3',160,80,'f7d57e','23262b','MR 1950')
plate('bus_12',420,80,'111417','ffb02e','12  DOWNTOWN','bebas-neue',None,False); plate('delivery',560,160,'f4f2ec','1f5c8a','SWIFT PARCEL','righteous',None,False)
def tv(d,w,h):
    for i in range(12): box(d,0,i*h/12,w,(i+1)*h/12,['1b3552','234a6d','2d6088','3a7aa0','5698b3','84b7bd','b9cfb8','e2cf9f','f0b978','e8925f','cf6a55','93495a'][i])
    d.polygon([(0,h*2),(0,h*1.5),(w*.5,h*1.2),(w*.9,h*1.45),(w*1.3,h*1.1),(w*2,h*1.5),(w*2,h*2)],fill='#20303c'); box(d,10,h-34,w-10,h-10,'15181c'); text(d,(w/2,h-21),'LOCAL NEWS  ·  SUNNY AND 74°','bebas-neue',18,'ffffff')
poster('tv',320,190,'1b3552',tv)
def news(d,w,h):
    text(d,(w/2,22),'The Daily Courier','alfa-slab-one',26,'20242a',maxw=w-10); box(d,8,42,w-8,44,'20242a'); text(d,(w/2,62),'CAT FOUND SAFE','anton',28,'20242a',maxw=w-14); box(d,12,84,w*.55,160,'9aa3a6')
    for i in range(16): box(d,w*.6 if i<8 else 12,84+(i if i<8 else i-8+9.5)*9.6,w-12,87+(i if i<8 else i-8+9.5)*9.6,'8d8f8f')
poster('newspaper',190,250,'efece2',news)
def arcade(d,w,h):
    r=np.random.default_rng(2); 
    for i in range(70): x,y=r.random(2)*np.array([w,h]); ell(d,x,y,x+2,y+2,'ffffff')
    for i in range(5):
        for j in range(3): x=30+i*34; y=24+j*28; box(d,x,y,x+18,y+12,['58e05a','ff5ad1','5ad1ff'][j]); box(d,x+4,y+12,x+7,y+17,['58e05a','ff5ad1','5ad1ff'][j]); box(d,x+11,y+12,x+14,y+17,['58e05a','ff5ad1','5ad1ff'][j])
    d.polygon([(w,h*2-60),(w-24,h*2-20),(w+24,h*2-20)],fill='#ffe45a')
poster('arcade',220,170,'0b0d1c',arcade)
def face(d,w,h): ell(d,2,2,w-2,h-2,'f7f4ea'); [d.line([(w+np.cos(a)*w*.80,h+np.sin(a)*w*.80),(w+np.cos(a)*w*.92,h+np.sin(a)*w*.92)],fill='#23262b',width=6) for a in np.arange(12)*np.pi/6]; d.line([(w,h),(w*1.0,h*.42)],fill='#23262b',width=6); d.line([(w,h),(w*1.42,h*1.12)],fill='#23262b',width=9)
poster('clock',120,120,'2b2f35',face)
def pizza(d,w,h):
    ell(d,4,4,w-4,h-4,'c98a42'); ell(d,14,14,w-14,h-14,'eebf58'); r=np.random.default_rng(4)
    for i in range(11): a=r.random()*6.28; q=r.random()**.5*w*.34; x,y=w/2+np.cos(a)*q,h/2+np.sin(a)*q; ell(d,x-9,y-9,x+9,y+9,'b8382b')
poster('pizza',120,120,'e6dcc0',pizza)
def keys(d,w,h):
    for j in range(5):
        for i in range(14): box(d,6+i*(w-12)/14,6+j*(h-12)/5,4+(i+1)*(w-12)/14,4+(j+1)*(h-12)/5,'3a3e45',r=3)
poster('keyboard',240,86,'1d2025',keys)
def billboard(d,w,h): ell(d,w*.62,h*.12,w*.94,h*.12+w*.32,'f5d262'); text(d,(w*.34,h*.36),'TASTE THE','anton',54,'fff6e0',maxw=w*.55); text(d,(w*.34,h*.66),'SUNSHINE','alfa-slab-one',72,'f5d262',maxw=w*.6); text(d,(w*.78,h*.44),'FIZZ','righteous',72,'d6402f')
poster('billboard',640,250,'1f7a8c',billboard)
# The suburb's own, in the room that's left next to it. Nothing above may move: every map uses this sheet.
AT.update(st_creek=(656,1688),st_orchard=(656,1758),st_willow=(656,1828),st_maple=(964,1688),st_mill=(964,1758),st_heron=(964,1828),speed=(1272,1688),dead_end=(1440,1688),art_lake=(1650,1688),yard_sale=(1272,1886),for_sale=(1480,1946),slow=(656,1946),mill_market=(860,1946))
for n,t in (('st_creek','CREEK ROAD'),('st_orchard','ORCHARD ROAD'),('st_willow','WILLOW LANE'),('st_maple','MAPLE LANE'),('st_mill','MILL LANE'),('st_heron','HERON COURT')): plate(n,300,62,'1f6b45','ffffff',t)
plate('speed',150,190,'f4f2ec','2b2f35','SPEED\nLIMIT\n25'); plate('dead_end',190,190,'f0b52c','23262b','DEAD\nEND','anton'); plate('yard_sale',200,94,'f4e3b0','a8322a','YARD SALE\nSATURDAY','anton'); plate('for_sale',200,94,'2f6f9f','ffffff','FOR SALE','anton'); plate('slow',196,94,'f0b52c','23262b','SLOW\nKIDS PLAYING','anton'); plate('mill_market',400,94,'2f5a45','f7f0dc','CREEKSIDE MARKET','alfa-slab-one')
def lake(d,w,h):
    box(d,0,0,w,h*.45,'f2c98a'); ell(d,w*.62,h*.14,w*.62+46,h*.14+46,'fbeecb'); d.polygon([(0,h*.95),(w*.45,h*.38),(w*.9,h*.86),(w*1.3,h*.46),(w*2,h*.95)],fill='#5f7f8f'); d.polygon([(0,h*.95),(w*.3,h*.72),(w*.8,h*.9),(w*1.5,h*.68),(w*2,h*.92)],fill='#3f5f58'); box(d,0,h*.46,w,h,'7fa9b4'); r=np.random.default_rng(6)
    for i in range(26): y=h*.5+r.random()*h*.48; x=r.random()*w; box(d,x,y,x+r.uniform(18,70),y+2,'c6dadb')
    for x in (.12,.16,.21,.86,.92): d.polygon([(w*2*x-16,h*1.02),(w*2*x+16,h*1.02),(w*2*x,h*.42)],fill='#28453c')
    d.polygon([(w*.9,h*1.42),(w*1.2,h*1.42),(w*1.14,h*1.52),(w*.96,h*1.52)],fill='#8a3b2f'); d.polygon([(w*1.04,h*1.40),(w*1.04,h*.98),(w*1.22,h*1.38)],fill='#f7f0dc')
poster('art_lake',350,250,'7fa9b4',lake)
def main():
    meta={'layers':[],'signs':sheet.rects,'sheet':S}
    for i,(n,me,im,gl) in enumerate(L):
        a=(im*255+.5).astype(np.uint8); Image.fromarray(a).save(f'{OUT}/{i:02d}_{n}.png'); lin=((im+.055)/1.055)**2.4
        meta['layers'].append({'name':n,'meters':me,'gloss':gl,'avg':[float(v) for v in lin.reshape(-1,3).mean(0)]})
    sheet.im.save(OUT+'/signs.png'); a=np.asarray(sheet.im).astype(np.float32)/255; lin=((a+.055)/1.055)**2.4
    meta['sign_avg']={k:[float(v) for v in lin[y:y+h,x:x+w].reshape(-1,3).mean(0)] for k,(x,y,w,h) in sheet.rects.items()}
    json.dump(meta,open(OUT+'/meta.json','w')); print(len(L),'layers', 'sheet used to y',sheet.y+sheet.row)
    cs=Image.new('RGB',(8*200,((len(L)+7)//8)*200))
    for i,(n,me,im,gl) in enumerate(L): cs.paste(Image.fromarray((im*255).astype(np.uint8)).resize((196,196),Image.LANCZOS),((i%8)*200,(i//8)*200))
    cs.save(OUT+'/_contact.png'); sheet.im.resize((1000,1000),Image.LANCZOS).save(OUT+'/_signs_small.png')
main()
