"""Sounds that came with 0.7.0: the new guns, the bat, the claymore, concussion and ping grenades, fire."""
src=open('/home/claude/tools/make_audio.py').read().split("\nsave('shot_rifle'")[0].replace("/home/claude/class-shooter/audio/","/home/claude/gh/class-shooter/audio/")
exec(src); rng=np.random.default_rng(70)
def click(f,d=.05,k=110): return (.6*np.sin(2*np.pi*f*t(d))+.8*bp(noise(d),f*.7,min(f*3,15000)))*env(d,.0004,k)
def ting(f,d,k): return sum(a*np.sin(2*np.pi*f*m*t(d)+p)*env(d,.0004,k*q) for a,m,p,q in ((1,1,0,1),(.55,1.47,1,1.3),(.4,2.09,2,1.7),(.25,2.93,3,2.2)))
def tone(f,d,k,a=.001): return np.sin(2*np.pi*f*t(d))*env(d,a,k)
# --- guns:             length crack body thump tail  kcrack kbody kthump ktail f0 f1
save('shot_rifle_heavy',room(sat(gun(.38,1.0,1.25,1.5,.24,130,36,26,11,190,50),2.0),.32,.20,4600),.86)
save('shot_double',room(sat(gun(.65,1.1,1.7,2.2,.55,80,18,13,7.0,150,36),2.5),.55,.28,3200),.95)
save('shot_autoshot',room(sat(gun(.42,.85,1.3,1.5,.32,100,27,21,11,185,52),2.0),.32,.20,3800),.85)
save('shot_smg_light',room(sat(gun(.16,.95,.60,.45,.07,230,80,58,26,330,120),1.5),.13,.12,6200),.66)
save('shot_smg_heavy',room(sat(gun(.25,.85,1.0,1.1,.14,150,48,34,16,215,62),1.8),.20,.16,4600),.80)
save('shot_smg_old',room(sat(gun(.22,.55,1.1,.85,.12,120,46,38,17,190,66),1.6)+.10*np.pad(ting(1900,.12,70),(int(.03*SR),int(.07*SR)+2))[:int(.22*SR)],.20,.18,3200),.76)
save('shot_sniper_light',room(sat(gun(.50,1.4,1.0,1.1,.28,100,32,24,8.5,290,60),2.1),.50,.24,5200),.86)
save('shot_dmr',room(sat(gun(.58,1.35,1.15,1.4,.34,92,28,20,7.0,240,52),2.3),.62,.27,4600),.90)
save('shot_revolver',room(sat(gun(.50,1.4,1.2,1.5,.30,105,30,22,9.0,250,52),2.3),.45,.24,5000),.90)
d=.42; save('shot_launcher',room(sat(1.6*sweep(d,230,62,26)*env(d,.002,13)+.9*bp(noise(d),180,1500)*env(d,.002,20)+.30*hp(noise(d),2500)*env(d,.0006,75)+.20*lp(noise(d),700)*env(d,.02,9),1.7),.30,.20,2600),.86)
# --- the bat
d=.30; x=t(d); w=np.exp(-((x-.10)/.045)**2); save('bat_swing',lp(bp(noise(d),350,2600),1800)*w*(1+.4*np.sin(2*np.pi*31*x))+.35*sweep(d,150,420)*w*.6,.50,.03)
d=.30; save('bat_hit',room(sat(1.2*sweep(d,260,85,40)*env(d,.0008,22)+.9*tone(620,d,52)+.55*tone(1330,d,70)+.7*bp(noise(d),500,3800)*env(d,.0005,80),1.8),.14,.12,3600),.86)
d=.26; save('bat_wall',room(sat(.9*tone(540,d,44)+.7*tone(1180,d,60)+.8*sweep(d,220,90,40)*env(d,.0006,30)+.6*bp(noise(d),900,5000)*env(d,.0004,95),1.5),.16,.14,4200),.70)
# --- guns that fold open
save('break_open',mix(.34,(0,.8*click(1350,.06,90)),(.018,1.0*click(520,.12,42)),(.05,.30*bp(noise(.13),700,3200)*np.sin(np.pi*t(.13)/.13)),(.17,.75*click(760,.09,60)),(.185,.35*ting(2300,.10,48))),.66)
save('break_close',mix(.26,(0,.25*bp(noise(.07),700,3200)*np.sin(np.pi*t(.07)/.07)),(.055,1.2*click(430,.14,36)),(.062,.9*click(1550,.06,85)),(.070,.35*ting(1750,.10,55))),.74)
save('cylinder_open',mix(.36,(0,.8*click(2300,.05,110)),(.035,.7*click(980,.08,65)),*[(.10+i*.030,(.42-.045*i)*ting(3100+i*190,.06,75)) for i in range(5)]),.55)
save('cylinder_close',mix(.20,*[(i*.016,.22*click(2600+90*i,.03,150)) for i in range(4)],(.075,1.1*click(900,.10,55)),(.080,.8*click(2100,.06,90))),.62)
# --- claymore
save('mine_place',mix(.30,(0,.9*click(520,.12,45)),(.012,.5*bp(noise(.08),300,1800)*env(.08,.002,40)),(.13,.6*click(1700,.05,95)),(.17,.35*tone(2093,.10,24))),.62)
d=.085; x=t(d); save('mine_beep',(np.sin(2*np.pi*2637*x)+.35*np.sin(2*np.pi*5274*x))*np.minimum(x/.004,1)*np.minimum((d-x)/.012,1),.42,.004)
save('mine_click',mix(.16,(0,1.1*click(1900,.05,100)),(.012,.8*click(3300,.04,130)),(.045,.55*tone(2637,.06,18)),(.105,.55*tone(3136,.05,20))),.80)
# --- concussion: a dry crack and a hollow wave, then the ringing
d=1.0; save('concussion',room(sat(1.5*hp(noise(d),1800)*env(d,.0004,55)+1.5*sweep(d,210,40,14)*env(d,.001,8)+1.0*bp(noise(d),250,2200)*env(d,.001,20)+.25*tone(1870,d,6),2.3),.5,.22,5200),.94)
d=3.6; x=t(d); wob=1+.04*np.sin(2*np.pi*5.1*x); fade=np.minimum(x/.03,1)*np.exp(-np.maximum(x-.7,0)*.75)*np.minimum((d-x)/.5,1)
save('ringing',(np.sin(2*np.pi*3150*x)*wob+.55*np.sin(2*np.pi*3167*x)+.30*np.sin(2*np.pi*4710*x+1))*fade,.50,.05)
# --- ping: like sonar
def ping(f,d,k): return (np.sin(2*np.pi*f*t(d))+.35*np.sin(2*np.pi*2*f*t(d))*np.exp(-t(d)*6)+.15*np.sin(2*np.pi*3.01*f*t(d))*np.exp(-t(d)*12))*env(d,.004,k)
save('ping',room(mix(1.5,(0,ping(1245,1.2,3.6)),(.0,.5*sweep(.10,2600,1245)*env(.10,.002,30)),(.34,.38*ping(1245,.9,4.2)),(.68,.15*ping(1245,.7,4.6))),.9,.35,6000),.62)
# --- fire
parts=[(float(a),float(b)*ting(float(f),.09,60)) for a,b,f in zip(rng.uniform(.0,.16,16),rng.uniform(.15,.55,16),rng.uniform(2300,6200,16))]
d=.95; save('bottle',room(sat(mix(d,(0,1.0*hp(noise(.09),2600)*env(.09,.0004,60)),(0,.6*click(900,.08,60)),*parts,(.05,1.4*lp(noise(.85),900)*np.minimum(t(.85)/.10,1)*np.exp(-np.maximum(t(.85)-.12,0)*4.5)),(.05,.8*sweep(.8,70,150)*np.minimum(t(.8)/.12,1)*np.exp(-np.maximum(t(.8)-.15,0)*5))),1.6),.25,.14,4200),.90)
d=.55; x=t(d); save('ignite',mix(d,(0,.35*hp(noise(.06),3500)*env(.06,.001,45)),(.07,.45*hp(noise(.05),3500)*env(.05,.001,50)),(.13,1.0*bp(noise(.4),260,2400)*np.minimum(t(.4)/.05,1)*np.exp(-np.maximum(t(.4)-.09,0)*8))),.55)
d=.32; x=t(d); save('sizzle',hp(noise(d),1800)*np.minimum(x/.03,1)*np.exp(-x*9)*(.6+.4*np.abs(lp(noise(d),60)*8).clip(0,1.5)),.42,.05)
# a loop: crackling over a low roar, faded into itself so there is no seam
d=4.0; n=int(d*SR); over=int(.5*SR); m=n+over; ln=rng.standard_normal(m); roar=lp(ln,420)*2.6+bp(rng.standard_normal(m),420,1700)*.55; slow=lp(rng.standard_normal(m),3.5); slow=slow/np.abs(slow).max(); y=roar*(.75+.35*slow)
for at in rng.uniform(0,(m-4000)/SR,150):
    i=int(at*SR); L=int(rng.uniform(.004,.022)*SR); y[i:i+L]+=rng.uniform(.4,2.6)*bp(rng.standard_normal(L+200),900,rng.uniform(4000,9000))[200:]*np.exp(-np.arange(L)/L*4)
k=np.linspace(0,1,over); y[:over]=y[:over]*np.sqrt(k)+y[n:]*np.sqrt(1-k); y=y[:n]; y=np.tanh(y*1.1); y=y/np.abs(y).max()*.72
with wave.open(OUT+'fire.wav','wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y*32767).astype('<i2').tobytes())
# --- a new grenade is there, and Bob's dash is over after a second
save('grenade_back',mix(.22,(0,.5*click(1500,.05,95)),(.05,.8*tone(1175,.14,22,.002)),(.05,.3*tone(2350,.12,30,.002))),.45)
d=1.15; x=t(d); steps=mix(d,*[(i*.155,.9*sweep(.14,150,52)*env(.14,.002,26)+.35*lp(noise(.14),700)*env(.14,.002,34)) for i in range(7)])
save('charge',steps+.55*bp(noise(d),260,2600)*np.minimum(x/.10,1)*np.exp(-np.maximum(x-.85,0)*11)*(.7+.3*np.sin(2*np.pi*6.4*x)),.78)
