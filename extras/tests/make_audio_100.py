"""Sounds that came with 0.10.0: water. Somebody falling in, bullets hitting it, wading, swimming, and something blowing up
below the surface. Run it from the project's folder."""
import os,re
here=os.path.dirname(os.path.abspath(__file__)); src=open(here+'/make_audio.py').read().split("\nsave('shot_rifle'")[0]; src=re.sub(r"/home/claude/[a-z/-]*class-shooter/audio/",os.path.abspath(here+'/../../audio')+'/',src)
exec(src); rng=np.random.default_rng(100)
def bubble(f,d,up=.45):
    """air coming up: a short note that slides upwards"""
    x=t(d); return np.sin(2*np.pi*np.cumsum(f*(1+up*(x/d)**1.5))/SR)*env(d,.002,5.5/d)
def bubbles(d,n,lo,hi,a=0.0,b=None,loud=1.0,early=1.6):
    y=np.zeros(int(SR*d)); b=b or d-.09
    for u,f,v in zip(rng.random(n)**early,np.exp(rng.uniform(np.log(lo),np.log(hi),n)),rng.uniform(.25,1,n)):
        x=bubble(float(f),float(np.clip(26/f,.018,.085)))*float(v)*(500/f)**.35; i=int((a+u*(b-a))*SR); y[i:i+len(x)]+=x[:len(y)-i]
    return y*loud
def wash(d,lo,hi,rise,fall):
    """water pushed aside: a soft hiss that swells and goes away, never quite even"""
    x=t(d); w=lp(noise(d),14,1); w=1+.55*w/np.abs(w).max(); return bp(noise(d),lo,hi)*np.minimum(x/rise,1)**1.5*np.exp(-np.maximum(x-rise,0)*fall)*w
# --- a person falls or jumps in
d=1.35; save('splash',room(sat(1.5*sweep(d,150,48,14)*env(d,.003,13)+1.9*wash(d,260,3200,.012,7.5)+1.1*wash(d,1500,8000,.045,6.0)+.9*wash(d,180,1400,.22,4.2)+bubbles(d,34,260,1500,.10,1.15,.55)+bubbles(d,46,1400,5200,.16,1.2,.16),1.5),.4,.13,5200),.85,.08)
# --- something small hits it: a bullet, a grenade
for i,(f,k) in enumerate(((330,24),(270,20)),1):
    d=.42; save(f'plop{i}',room(1.1*sweep(d,f*1.5,f*.45,30)*env(d,.001,k)+1.2*wash(d,700,7000,.003,26)+.35*wash(d,900,6000,.05,14)+bubbles(d,9,500,2600,.03,.34,.5),.25,.12,6000),.72,.03)
# --- a step in shallow water
for i,(lo,hi) in enumerate(((260,1700),(320,2100),(230,1500)),1):
    d=.46; save(f'wade{i}',room(1.25*wash(d,lo,hi,.045,12)+.45*wash(d,1800,6500,.030,17)+.45*sweep(d,120,60)*env(d,.004,24)+bubbles(d,9+i,380,1900,.05,.36,.42),.22,.10,5000),.58,.05)
# --- a stroke while swimming
for i,(lo,hi) in enumerate(((210,1200),(180,1050),(240,1350)),1):
    d=.85; save(f'swim{i}',room(1.2*wash(d,lo,hi,.20,6.5)+.22*wash(d,1500,5000,.16,8.5)+bubbles(d,13,300,1300,.16,.72,.34,1.1),.25,.10,4200),.5,.10)
# --- a grenade under water: a dull thump, and then the water comes down again
d=2.1; save('boom_wet',room(sat(2.1*sweep(d,95,26,8)*env(d,.003,4.6)+1.4*lp(noise(d),420)*env(d,.004,6.5)+1.2*wash(d,300,3600,.05,4.4)+1.0*wash(d,900,7000,.42,3.0)+bubbles(d,60,250,1600,.15,1.9,.40,1.0)+bubbles(d,80,1600,6000,.35,1.9,.15,1.0),1.9),.7,.18,3600),.93,.15)
# --- up from a trampoline: the springs, the cloth, and a creak
d=.62; x=t(d); w=np.exp(-x*7.5); save('boing',room(sat(1.5*np.sin(2*np.pi*np.cumsum(74+46*np.exp(-x*9)+9*np.sin(2*np.pi*8.5*x)*w)/SR)*env(d,.004,7.5)+.42*np.sin(2*np.pi*np.cumsum(262+120*(1-np.exp(-x*7))+26*np.sin(2*np.pi*11*x)*w)/SR)*env(d,.010,9)+.20*np.sin(2*np.pi*np.cumsum(611+170*(1-np.exp(-x*7))+40*np.sin(2*np.pi*11*x+.6)*w)/SR)*env(d,.008,14)+.9*lp(noise(d),900)*env(d,.003,30)+.25*bp(noise(d),1800,5200)*env(d,.02,22),1.3),.2,.12,4200),.62,.06)

# ================= the suburb around Creekside
def loop(name,y,sr,peak):
    """something that goes round without a seam"""
    y=y-y.mean(); y=y/np.abs(y).max()*peak
    with wave.open(OUT+name+'.wav','wb') as q: q.setnchannels(1); q.setsampwidth(2); q.setframerate(sr); q.writeframes((y*32767).astype('<i2').tobytes())
def ring_noise(n,sr,shape,seed):
    """noise that joins up with itself, with this much of every pitch"""
    fr=np.fft.rfftfreq(n,1/sr); q=np.random.default_rng(seed); y=np.fft.irfft(np.fft.rfft(q.standard_normal(n))*np.interp(fr,[a for a,_ in shape],[b for _,b in shape]),n); return y/y.std()
def slow(n,seed,waves=5):
    """a curve that goes up and down without a pattern, 0 to 1, the same at both ends"""
    q=np.random.default_rng(seed); x=np.arange(n)/n; y=sum(q.uniform(.4,1)*np.sin(2*np.pi*(k+1)*x+q.uniform(0,6.28))/(k+1)**.5 for k in range(waves)); return (y-y.min())/(y.max()-y.min())
# --- wind in the trees, a road far away, and crickets in the grass. 32 s
sr=22050; n=32*sr; x=np.arange(n)/sr
trees=ring_noise(n,sr,[(0,0),(180,0),(500,.6),(1400,1),(3200,.75),(6000,.4),(11025,.1)],11)*(.30+.70*slow(n,12,7)**1.6)*(.86+.14*np.interp(np.arange(n),np.arange(0,n,sr//9),np.random.default_rng(13).random(len(range(0,n,sr//9)))))
far=ring_noise(n,sr,[(0,0),(35,.5),(80,1),(180,.55),(420,.12),(1200,.02),(11025,0)],14)*(.7+.3*slow(n,15,3))
crick=np.zeros(n)
for k,(f,rate,a,ph) in enumerate(((4460,2.25,.9,.0),(4710,1.8125,.6,.4),(4190,2.6875,.45,.7))):      # three of them, every one with its own beat, and all beats fit the 32 s
    u=(x*rate+ph)%1; chirp=np.clip(np.sin(np.pi*np.clip(u/.42,0,1)),0,1)**.7*(np.abs(np.sin(2*np.pi*u/.42*1.5))**1.2)*(u<.42); crick+=a*chirp*np.sin(2*np.pi*np.round(f*32)/32*x)*(.35+.65*slow(n,20+k,4))
loop('suburb',trees*.16+far*.15+crick*.055,sr,.50)
# --- the creek from close by: water over stones, bubbling. 11 s
sr=32000; n=11*sr; q=np.random.default_rng(31); y=ring_noise(n,sr,[(0,0),(160,.0),(320,.7),(620,1),(1300,.65),(2600,.36),(5200,.18),(9000,.07),(16000,0)],32)*(.62+.38*slow(n,33,16))*.20
for _ in range(1150):
    f=float(np.exp(q.uniform(np.log(330),np.log(2300)))); L=float(np.clip(34/f,.016,.11)); m=int(L*sr); u=np.arange(m)/m; b=np.sin(2*np.pi*np.cumsum(f*(1+.5*u**1.4))/sr)*np.minimum(u/.08,1)*np.exp(-u*4.6)*q.uniform(.1,1)**1.7*(480/f)**.45*.62; i=int(q.integers(n)); idx=(i+np.arange(m))%n; y[idx]+=b
loop('creek',np.tanh(y*1.1),sr,.62)
# --- birds. Every one of them sits somewhere in the trees, see map_sounds.gd
def whistle(f0,f1,d,a=.02,r=.06,vib=0,rate=28,bend=1.0,over=.10):
    x=t(d); u=x/d; f=f0*(f1/f0)**(u**bend)*(1+vib*np.sin(2*np.pi*rate*x)); ph=2*np.pi*np.cumsum(f)/SR; e=np.minimum(x/a,1)*np.minimum((d-x)/r,1); return (np.sin(ph)+over*np.sin(2*ph))*np.clip(e,0,1)**1.3
def outside(x,bright=7000): return lp(room(np.asarray(x),.5,.26,3800),bright,1)
g=np.random.default_rng(41)
robin=[]; at=0.0
for _ in range(9): f=g.uniform(1900,3000); d=g.uniform(.13,.24); robin.append((at,whistle(f,f*g.uniform(.72,1.38),d,.02,.05,.03,g.uniform(22,36))*g.uniform(.6,1))); at+=d+(g.uniform(.03,.09) if g.random()<.72 else g.uniform(.28,.45))
save('bird1',outside(mix(at+.3,*robin)),.5,.05)
save('bird2',outside(mix(1.35,(0,whistle(3950,3880,.42,.04,.08,.004,9)),(.50,.92*whistle(3380,3330,.40,.03,.10,.006,9)))),.5,.05)      # "fee-bee"
save('bird3',outside(mix(2.5,*[(i*.42,whistle(4400,1950,.34,.03,.06,0,1,.7)*(.7+.1*i)) for i in range(3)],*[(1.32+i*.135,whistle(2100,3500,.10,.012,.03)) for i in range(6)])),.5,.05)      # long slides, then quick ones
save('bird4',outside(mix(1.7,*[(i*.074,whistle(5600,3300,.052,.006,.02,0,1,.6)*(.45+.55*min(1,i/5))*(1 if i<17 else .6)) for i in range(20)])),.42,.05)      # one dry trill
dove=lambda f,d,v: whistle(f*.88,f,d*.35,.05,.02)*v if d<.2 else np.concatenate([whistle(f*.86,f*1.06,d*.4,.06,.004,0,1,.8,.05),whistle(f*1.06,f*.93,d*.6,.004,.12,0,1,1,.05)])*v
save('bird5',outside(mix(3.6,(0,dove(520,.30,.55)),(.34,dove(610,.62,.95)),(1.25,dove(500,.50,.9)),(1.98,dove(495,.50,.85)),(2.70,dove(490,.52,.7))),2600),.5,.08)      # a dove, far below the others
save('bird6',outside(mix(1.5,*[(i*.40,sat((np.sign(np.sin(2*np.pi*np.cumsum((560+40*np.sin(np.pi*t(.27)/.27))*np.ones(int(.27*SR)))/SR))*.4+.9*bp(noise(.27),700,2400))*np.sin(np.pi*np.minimum(t(.27)/.27,1))**.7,1.4)*(.85+.1*i)) for i in range(3)]),2600),.4,.05)      # a crow
# --- the front, a few miles away: only the deep part of it gets here
def thump(d,f,k,soft=.03): return lp(sat(.9*sweep(d,f*1.9,f*.95,3.2)*env(d,soft,k)+2.3*bp(noise(d),70,300)*env(d,soft*1.6,k*.75),1.3),330,1)
def rolling(d,seed): return bp(noise(d),60,210)*slow(int(SR*d),seed,5)**1.4*np.sin(np.pi*np.minimum(t(d)/d,1))**.8      # and how it rolls away over the hills
save('front1',lp(room(mix(6.4,(.05,thump(2.8,66,2.3)),(.71,.72*thump(2.6,58,2.5)),(2.15,.86*thump(3.0,61,2.0)),(.5,1.5*rolling(5.6,62))),.9,.45,900),420,1),.62,.6)
save('front2',lp(room(mix(5.4,(.05,1.0*thump(3.6,52,1.6,.05)),(.4,1.9*rolling(4.9,63))),.9,.45,800),380,1),.62,.7)
save('front3',lp(room(mix(5.2,*[(.05+i*.235+.03*(i%3),(.42+.10*((i*7)%4))*thump(1.1,78,5.5,.015)) for i in range(11)],(.6,.8*rolling(4.4,64))),.8,.4,1100),560,1),.55,.5)      # something automatic
