import numpy as np, wave, os
from scipy.signal import butter, sosfilt, fftconvolve
SR=44100; OUT='/home/claude/class-shooter/audio/'
rng=np.random.default_rng(12)
def t(d): return np.arange(int(SR*d))/SR
def noise(d): return rng.standard_normal(int(SR*d))
def lp(x,f,o=2): return sosfilt(butter(o,min(f,SR*.45)/(SR/2),output='sos'),x)
def hp(x,f,o=2): return sosfilt(butter(o,f/(SR/2),'high',output='sos'),x)
def bp(x,a,b,o=2): return sosfilt(butter(o,[a/(SR/2),min(b,SR*.45)/(SR/2)],'band',output='sos'),x)
def env(d,a,k): # attack seconds, decay constant
    x=t(d); return np.minimum(x/max(a,1e-5),1)*np.exp(-np.maximum(x-a,0)*k)
def sweep(d,f0,f1,k=None):
    x=t(d); f=f0*(f1/f0)**(x/d) if k is None else f1+(f0-f1)*np.exp(-x*k)
    return np.sin(2*np.pi*np.cumsum(f)/SR)
def mix(d,*parts):
    y=np.zeros(int(SR*d))
    for at,x in parts:
        i=int(at*SR); n=min(len(x),len(y)-i)
        if n>0: y[i:i+n]+=x[:n]
    return y
def room(x,size=.25,wet=.18,bright=5000):
    d=size; ir=noise(d)*np.exp(-t(d)*(5.5/d)); ir=lp(ir,bright); ir/=np.sqrt((ir**2).sum())
    y=np.concatenate([x,np.zeros(len(ir))]); return y+wet*fftconvolve(y,ir)[:len(y)]
def sat(x,g): return np.tanh(x*g)/np.tanh(g)
def save(name,x,peak=.85,fade=.01):
    x=np.asarray(x,float); x=x-x.mean()
    n=int(fade*SR); x[-n:]*=np.linspace(1,0,n); m=int(.0008*SR); x[:m]*=np.linspace(0,1,m)
    # trim silence at the end
    a=np.abs(x); idx=np.nonzero(a>a.max()*.002)[0][-1]; x=x[:min(len(x),idx+int(.02*SR))]; x[-min(n,len(x)):]*=np.linspace(1,0,min(n,len(x)))
    x=x/np.abs(x).max()*peak
    with wave.open(OUT+name+'.wav','wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype('<i2').tobytes())
def gun(d,crack,body,thump,tail,kc,kb,kt,ktail,f0,f1):
    x=crack*hp(noise(d),2200)*env(d,.0004,kc)+body*bp(noise(d),280,3800)*env(d,.0008,kb)+thump*sweep(d,f0,f1,45)*env(d,.001,kt)+tail*lp(noise(d),1700)*env(d,.012,ktail)
    return x
save('shot_rifle',room(sat(gun(.28,.9,1.0,1.1,.16,150,48,34,15,210,62),1.7),.22,.16),.80)
save('shot_shotgun',room(sat(gun(.6,.9,1.5,1.9,.5,90,20,15,7.5,170,42),2.2),.5,.26,3500),.92)
save('shot_sniper',room(sat(gun(.75,1.5,1.2,1.5,.42,85,24,16,5.5,260,48),2.4),.8,.30,4200),.92)
d=1.3; save('explosion',room(sat(1.7*sweep(d,120,30,9)*env(d,.002,4.6)+1.5*lp(noise(d),900)*env(d,.003,5.2)+.8*bp(noise(d),700,5000)*env(d,.001,17)+.35*lp(noise(d),350)*env(d,.05,2.6),2.4),.9,.25,2200),.95)
def click(f,d=.05,k=110): return (.6*np.sin(2*np.pi*f*t(d))+.8*bp(noise(d),f*.7,min(f*3,15000)))*env(d,.0004,k)
save('reload',mix(.55,(0,click(1500)),(.03,.5*click(700,.07,70)),(.30,.9*click(1100)),(.34,.6*click(520,.09,55)),(0,.05*bp(noise(.3),800,3000))),.6)
save('reload_done',mix(.25,(0,click(2100)),(.055,1.1*click(900,.09,60)),(.06,.5*sweep(.08,300,140)*env(.08,.001,50))),.65)
save('dry',click(1800,.05,120),.5)
save('denied',mix(.2,(0,np.sign(np.sin(2*np.pi*170*t(.07)))*env(.07,.002,14)),(.09,np.sign(np.sin(2*np.pi*140*t(.09)))*env(.09,.002,14)))*.5,.38)
for i,(f,c) in enumerate([(105,900),(92,760),(118,1050),(99,840)],1):
    d=.13; save(f'step{i}',1.1*sweep(d,f*1.7,f*.7)*env(d,.002,38)+.55*lp(noise(d),c)*env(d,.003,42)+.10*bp(noise(d),2500,7000)*env(d,.004,60),.6)
d=.16; save('jump',.7*bp(noise(d),500,2600)*env(d,.012,22)+.5*sweep(d,150,240)*env(d,.004,24),.5)
d=.28; save('land',1.3*sweep(d,130,45)*env(d,.002,20)+.7*lp(noise(d),700)*env(d,.002,26),.75)
d=.10; save('hit',.9*np.sin(2*np.pi*1180*t(d))*env(d,.0006,46)+.5*np.sin(2*np.pi*1770*t(d))*env(d,.0006,60)+.25*hp(noise(d),4000)*env(d,.0003,190),.62)
d=.24; save('hit_head',mix(d,(0,.9*np.sin(2*np.pi*1650*t(.2))*env(.2,.0006,22)),(0,.6*np.sin(2*np.pi*2475*t(.2))*env(.2,.0006,30)),(.045,.7*np.sin(2*np.pi*2200*t(.18))*env(.18,.0006,22))),.72)
d=.11; save('hit_wall',.8*sweep(d,420,240)*env(d,.0006,46)+.6*bp(noise(d),800,3000)*env(d,.0004,70),.5)
d=.18; save('blocked',(np.sin(2*np.pi*520*t(d))+.6*np.sin(2*np.pi*787*t(d)))*env(d,.001,24),.45)
d=.5; save('kill',mix(d,(0,np.sin(2*np.pi*660*t(.3))*env(.3,.001,14)),(.075,np.sin(2*np.pi*990*t(.36))*env(.36,.001,10)),(0,.8*sweep(.2,200,60)*env(.2,.001,18)),(.075,.35*np.sin(2*np.pi*1980*t(.3))*env(.3,.001,16))),.75)
d=.22; save('hurt',1.2*sweep(d,190,75)*env(d,.002,20)+.6*bp(noise(d),300,1600)*env(d,.001,30),.7)
def bell(f,d,k): return sum(a*np.sin(2*np.pi*f*m*t(d))*np.exp(-t(d)*k*q) for a,m,q in [(1,1,1),(.4,2,1.6),(.18,3.01,2.4)])*np.minimum(t(d)/.003,1)
save('heal',mix(.7,(0,bell(523,.5,8)),(.09,bell(659,.5,8)),(.18,bell(784,.5,7))),.55)
save('pickup',mix(.35,(0,bell(784,.3,14)),(.06,bell(1175,.28,13))),.5)
d=.7; x=t(d); save('spawn',mix(d,(0,.4*bp(noise(.5),600,4000)*np.sin(np.pi*t(.5)/.5)**2),(0,.6*sweep(.45,220,660)*np.sin(np.pi*t(.45)/.45)),(.30,.7*bell(880,.4,10))),.5)
d=.6; save('death',mix(d,(0,sat(1.4*sweep(.35,240,50)*env(.35,.002,11),1.6)),(0,.7*lp(noise(.3),1800)*env(.3,.002,18)),(.14,.45*click(420,.1,40)),(.22,.4*click(330,.1,40)),(.33,.3*click(260,.12,36))),.8)
save('win',mix(1.9,*[(i*.14,bell(f,1.2,3.4)) for i,f in enumerate([523,659,784,1047])],(.56,.6*bell(1319,1.2,3))),.6)
save('lose',mix(1.8,*[(i*.20,bell(f,1.2,3.4)) for i,f in enumerate([523,466,392,311])]),.55)
d=.65; x=t(d); r=np.minimum(x/.04,1)*np.exp(-np.maximum(x-.30,0)*14)
d=.26; save('ricochet',.8*sweep(d,3200,1100)*env(d,.002,17)*(.7+.3*np.sin(2*np.pi*38*t(d)))+.4*hp(noise(d),2500)*env(d,.0004,85),.5)
save('ui_click',mix(.09,(0,click(1300,.05,95)),(.02,.4*np.sin(2*np.pi*660*t(.05))*env(.05,.001,55))),.4)
save('ui_hover',np.sin(2*np.pi*900*t(.03))*env(.03,.002,120),.18)
save('tick',np.sin(2*np.pi*740*t(.06))*env(.06,.001,60),.4)

# ---- added for the city
save('shot_smg',room(sat(gun(.20,.85,.8,.75,.10,190,62,44,20,260,85),1.6),.16,.14,5200),.74)
save('shot_pistol',room(sat(gun(.30,1.1,.9,1.1,.18,140,44,34,14,300,75),1.8),.26,.18,4600),.80)
save('switch',mix(.34,(0,.35*bp(noise(.16),900,5200)*np.sin(np.pi*t(.16)/.16)**2),(.10,.9*click(950,.07,70)),(.17,.7*click(1700,.05,110))),.5)
d=1.5; x=t(d); steps=mix(d,*[(i*.155,.9*sweep(.14,150,52)*env(.14,.002,26)+.35*lp(noise(.14),700)*env(.14,.002,34)) for i in range(9)])
save('charge',steps+.42*bp(noise(d),260,2600)*np.minimum(x/.18,1)*np.exp(-np.maximum(x-1.1,0)*9)*(.7+.3*np.sin(2*np.pi*6.4*x)),.75)
d=.5; save('slam',room(sat(1.7*sweep(d,170,42)*env(d,.001,13)+1.0*lp(noise(d),1300)*env(d,.001,24)+.35*bp(noise(d),1500,5000)*env(d,.0006,60),1.9),.2,.15,2600),.9)
d=.6; save('crash',room(sat(1.5*sweep(d,130,36)*env(d,.001,11)+1.1*lp(noise(d),900)*env(d,.001,18)+sum(.35*click(f,.12,36) if False else .3*np.sin(2*np.pi*f*t(d))*env(d,.001,k) for f,k in ((214,16),(387,22),(655,30))),1.8),.3,.2,2200),.9)
d=.55; x=t(d); save('decoy',mix(d,(0,.45*sweep(d,420,1250)*np.sin(np.pi*x/d)**1.5),(.02,.30*sweep(d-.02,630,1880)*np.sin(np.pi*t(d-.02)/(d-.02))**1.5),(0,.16*hp(noise(d),4200)*np.sin(np.pi*x/d)**2)),.5)
d=.42; save('decoy_pop',mix(d,(0,.8*sweep(.3,1500,260)*env(.3,.001,14)),(0,.6*bp(noise(.2),1200,7000)*env(.2,.0008,32)),(.05,.35*sweep(.3,2300,500)*env(.3,.002,14))),.6)
d=.6; x=t(d); save('infrared',mix(d,(0,.30*np.sin(2*np.pi*(1400+900*x/d)*x)*np.minimum(x/.02,1)*np.exp(-x*5)),(0,.5*np.sin(2*np.pi*180*x)*np.minimum(x/.05,1)*np.exp(-x*6)),(.12,.4*np.sin(2*np.pi*2100*t(.1))*env(.1,.002,26)),(.24,.4*np.sin(2*np.pi*2600*t(.1))*env(.1,.002,26))),.45)
d=.4; save('car_down',mix(d,(0,.9*click(620,.1,42)),(.05,.6*click(410,.12,36)),(.14,.5*click(880,.06,70)),(.12,.28*sweep(.24,180,520)*np.sin(np.pi*t(.24)/.24))),.6)
d=.16; save('car_bump',.9*click(520,d,40)+.6*sweep(d,240,110)*env(d,.001,34)+.3*bp(noise(d),1500,5000)*env(d,.0006,70),.6)
d=.7; save('car_break',room(mix(d,(0,sat(1.2*lp(noise(.4),2400)*env(.4,.001,14)+.9*sweep(.4,260,60)*env(.4,.001,14),1.6)),*[(float(a),.5*click(float(f),.08,56)) for a,f in zip(rng.uniform(.04,.5,12),rng.uniform(500,2600,12))]),.2,.15),.8)
# little electric motor, loops without a seam: everything repeats exactly within the clip
d=1.0; x=t(d); f0=118; m=sum(np.sin(2*np.pi*f0*k*x+k*k*.7)/k**.85 for k in range(1,15)); g=sum(np.sin(2*np.pi*(f0*7.5*2)*x*k+.4*k) for k in (1,2))*.22; w=np.fft.irfft(np.fft.rfft(rng.standard_normal(len(x)))*np.interp(np.fft.rfftfreq(len(x),1/SR),[0,900,2500,6000,22050],[0,.2,1,.25,0]),len(x)); w/=np.abs(w).max(); y=np.tanh((m*.30+g+w*.35)*(1+.10*np.sin(2*np.pi*17*x)))
with wave.open(OUT+'car_motor.wav','wb') as q: q.setnchannels(1); q.setsampwidth(2); q.setframerate(SR); q.writeframes((y/np.abs(y).max()*.5*32767).astype('<i2').tobytes())
d=.55; x=t(d); cr=np.sin(2*np.pi*np.cumsum(330+90*np.sin(2*np.pi*3.1*x)+25*np.sin(2*np.pi*11*x))/SR); save('door_open',room(mix(d,(0,1.0*click(760,.08,52)),(.03,.6*click(430,.12,34)),(.06,.10*np.tanh(cr*4)*np.sin(np.pi*np.minimum(x/.42,1))**1.5*(.6+.4*np.sin(2*np.pi*46*x))),(.04,.22*lp(noise(.4),600)*np.sin(np.pi*t(.4)/.4)**2)),.18,.12,3000),.55)
d=.40; save('door_close',room(mix(d,(0,1.3*sweep(.25,135,55)*env(.25,.001,24)),(0,.9*lp(noise(.2),1100)*env(.2,.001,40)),(.035,.8*click(1050,.07,66)),(.06,.4*click(620,.08,50))),.22,.16,2400),.65)
d=1.0; save('door_smash',room(mix(d,(0,sat(1.6*lp(noise(.6),2600)*env(.6,.001,10)+1.5*sweep(.6,170,44)*env(.6,.001,11),2.0)),*[(float(a),.75*click(float(f),.10,44)) for a,f in zip(rng.uniform(.03,.7,20),rng.uniform(260,1500,20))]),.35,.2,3200),.95)
d=.14; save('hit_wood',1.0*click(340,d,44)+.6*sweep(d,300,150)*env(d,.0006,40)+.5*bp(noise(d),900,4200)*env(d,.0004,80),.55)
for i,(f,c) in enumerate([(150,620),(132,560),(168,700)],1):
    d=.17; save(f'step_wood{i}',1.2*sweep(d,f*1.4,f*.8)*env(d,.002,26)+.5*np.sin(2*np.pi*f*2.7*t(d))*env(d,.001,36)+.4*lp(noise(d),c)*env(d,.003,40)+.12*click(900+f,.06,80)[0]*0,.6)
for i,(c,k) in enumerate([(1500,30),(1250,34),(1750,28)],1):
    d=.17; save(f'step_soft{i}',.8*bp(noise(d),200,c)*env(d,.012,k)+.5*sweep(d,110,60)*env(d,.004,36)+.18*hp(noise(d),3000)*env(d,.02,40),.5)
# the street: distant traffic, now and then a car, birds. 26 s that join up at the ends
SRA=22050; d=26.0; n=int(SRA*d); fr=np.fft.rfftfreq(n,1/SRA)
def band(shape,seed): q=np.random.default_rng(seed); y=np.fft.irfft(np.fft.rfft(q.standard_normal(n))*np.interp(fr,[a for a,_ in shape],[b for _,b in shape]),n); return y/np.abs(y).max()
xa=np.arange(n)/SRA; hum=band([(0,0),(30,.6),(90,1),(240,.35),(700,.08),(2500,.02),(11025,0)],1)*(.8+.2*np.sin(2*np.pi*3*xa/d)); air=band([(0,0),(300,.0),(900,.5),(3000,.35),(7000,.12),(11025,0)],2)*(.6+.4*np.sin(2*np.pi*2*xa/d+1))
cars=np.zeros(n)
for at,w_,g_,sd in ((4.0,2.6,.55,3),(13.5,3.2,.40,4),(21.0,2.4,.5,5)): e=np.exp(-((xa-at)/w_)**2); cars+=band([(0,0),(60,.5),(180,1),(600,.5),(1800,.22),(5000,.05),(11025,0)],sd)*e*g_
birds=np.zeros(n); q=np.random.default_rng(8)
for at in (1.2,1.55,7.8,8.1,8.4,10.9,16.2,16.5,18.8,23.6,23.9):
    for j in range(q.integers(2,5)):
        L=q.uniform(.05,.11); m_=int(L*SRA); i0=int((at+j*.13)*SRA); u=np.arange(m_)/m_; f_=q.uniform(2900,4300); ph=2*np.pi*np.cumsum(f_+q.uniform(-900,900)*u+300*np.sin(2*np.pi*u*q.uniform(1,3)))/SRA; birds[i0:i0+m_]+=np.sin(ph)*np.sin(np.pi*u)**1.5*q.uniform(.03,.09)
y=hum*.55+air*.10+cars*.5+birds; y=y/np.abs(y).max()*.5
with wave.open(OUT+'street.wav','wb') as q: q.setnchannels(1); q.setsampwidth(2); q.setframerate(SRA); q.writeframes((y*32767).astype('<i2').tobytes())
open(OUT+'README.txt','w').write("All sounds in this folder were generated from scratch for this game with a small\nsynthesis script. No recordings or sound libraries were used, so there is nothing to\nlicense or credit.\n")
for f in sorted(os.listdir(OUT)):
    if f.endswith('.wav'):
        w=wave.open(OUT+f); n=w.getnframes(); a=np.frombuffer(w.readframes(n),'<i2')/32768; print(f"{f:18s} {n/SR:5.2f}s peak {abs(a).max():.2f} rms {np.sqrt((a**2).mean()):.3f}")
