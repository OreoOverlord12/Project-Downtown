# sounds added in 0.3.0; uses the same building blocks as make_audio.py
src=open('/home/claude/tools/make_audio.py').read().split("\nsave('shot_rifle'")[0]
exec(src)
def click(f,d=.05,k=110): return (.6*np.sin(2*np.pi*f*t(d))+.8*bp(noise(d),f*.7,min(f*3,15000)))*env(d,.0004,k)
def ting(f,d,k): return sum(a*np.sin(2*np.pi*f*m*t(d)+p)*env(d,.0004,k*q) for a,m,p,q in ((1,1,0,1),(.55,1.47,1,1.3),(.4,2.09,2,1.7),(.25,2.83,.5,2.2)))
# a bullet cracking glass without breaking it
d=.32; save('glass_hit',mix(d,(0,.9*hp(noise(.05),3500)*env(.05,.0003,90)),(0,.8*ting(2900,.12,45)),(.004,.55*ting(4300,.10,60)),*[(float(a),float(g)*ting(float(f),.07,80)) for a,f,g in zip(rng.uniform(.015,.20,9),rng.uniform(3200,7600,9),np.linspace(.4,.1,9))],(.01,.35*bp(noise(.2),4000,9000)*env(.2,.002,28))),.62)
# a whole window going: a crack, the burst, and pieces raining down
for n,(f0,seed) in enumerate(((2300,3),(2000,11)),1):
    rng=np.random.default_rng(seed); d=1.35; at=np.sort(np.concatenate([rng.exponential(.10,34),rng.uniform(.18,.95,30)])); at=at[at<1.2]
    parts=[(0,1.2*hp(noise(.09),2200)*env(.09,.0003,55)),(0,.9*bp(noise(.5),1800,8000)*env(.5,.002,9)),(0,.5*lp(noise(.2),900)*env(.2,.001,26))]+[(float(a),float(.55*np.exp(-a*1.5)*rng.uniform(.4,1))*ting(float(rng.uniform(f0,7800)),.13,float(rng.uniform(26,60)))) for a in at]
    save('glass_break%d'%n,room(sat(mix(d,*parts),1.4),.22,.14,7000),.88)
rng=np.random.default_rng(12)
# one shell pushed into the tube: slide, click of the catch
d=.24; save('shell_in',mix(d,(0,.35*bp(noise(.09),1200,5000)*np.sin(np.pi*t(.09)/.09)**1.5),(.055,.9*click(820,.08,60)),(.075,.8*click(1500,.06,85)),(.08,.35*sweep(.08,260,130)*env(.08,.001,45))),.6)
# working the pump: back, and forward again
d=.46; save('pump',room(mix(d,(0,.30*bp(noise(.11),900,4200)*np.sin(np.pi*t(.11)/.11)**1.2),(.085,1.0*click(620,.10,48)),(.095,.5*click(1300,.06,80)),(.19,.30*bp(noise(.11),1000,4600)*np.sin(np.pi*t(.11)/.11)**1.2),(.275,1.1*click(760,.10,46)),(.285,.7*click(1650,.06,80)),(.28,.4*sweep(.10,240,110)*env(.10,.001,36))),.14,.10,4200),.72)
# radio hiss, loops without a seam
d=2.0; n_=int(SR*d); fr=np.fft.rfftfreq(n_,1/SR); q=np.random.default_rng(5); h=np.fft.irfft(np.fft.rfft(q.standard_normal(n_))*np.interp(fr,[0,300,1200,5000,9000,22050],[0,.15,.8,1,.45,0]),n_); h/=np.abs(h).max(); x=np.arange(n_)/SR
c=np.zeros(n_)
for a in q.uniform(0,d,46): i=int(a*SR); m=int(q.uniform(.0008,.004)*SR); idx=(np.arange(m)+i)%n_; c[idx]+=q.standard_normal(m)*q.uniform(.3,1.0)
y=h*(.75+.25*np.sin(2*np.pi*2.5*x+1)*np.sin(2*np.pi*.5*x))+.5*c; y=np.tanh(y*1.2)
with wave.open(OUT+'static.wav','wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y/np.abs(y).max()*.6*32767).astype('<i2').tobytes())
# Bob's charge goes on for two and a half seconds now
d=2.55; x=t(d); steps=mix(d,*[(i*.155,.9*sweep(.14,150,52)*env(.14,.002,26)+.35*lp(noise(.14),700)*env(.14,.002,34)) for i in range(16)])
save('charge',steps+.42*bp(noise(d),260,2600)*np.minimum(x/.18,1)*np.exp(-np.maximum(x-2.1,0)*9)*(.7+.3*np.sin(2*np.pi*6.4*x)),.75)
