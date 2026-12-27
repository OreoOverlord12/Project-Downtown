"""Sounds that came with 0.8.1: fists, brass knuckles, the sledgehammer, the short shotgun, and a longer ringing after a
concussion grenade. Run it from the project's folder."""
import os,re
here=os.path.dirname(os.path.abspath(__file__)); src=open(here+'/make_audio.py').read().split("\nsave('shot_rifle'")[0]; src=re.sub(r"/home/claude/[a-z/-]*class-shooter/audio/",os.path.abspath(here+'/../../audio')+'/',src)
exec(src); rng=np.random.default_rng(81)
def click(f,d=.05,k=110): return (.6*np.sin(2*np.pi*f*t(d))+.8*bp(noise(d),f*.7,min(f*3,15000)))*env(d,.0004,k)
def ting(f,d,k): return sum(a*np.sin(2*np.pi*f*m*t(d)+p)*env(d,.0004,k*q) for a,m,p,q in ((1,1,0,1),(.55,1.47,1,1.3),(.4,2.09,2,1.7),(.25,2.93,3,2.2)))
def tone(f,d,k,a=.001): return np.sin(2*np.pi*f*t(d))*env(d,a,k)
def whoosh(d,mid,wide,lo,hi,top): x=t(d); w=np.exp(-((x-mid)/wide)**2); return lp(bp(noise(d),lo,hi),top)*w
# two barrels cut short: more bang, less body than the long ones
save('shot_sawedoff',room(sat(gun(.60,1.5,1.5,1.7,.60,70,20,17,6.5,190,44),2.6),.50,.27,4300),.94)
# --- fists: a quick rush of air, and something soft
save('punch_swing',whoosh(.20,.055,.030,500,3400,2600)+.18*sweep(.20,190,330)*np.exp(-((t(.20)-.055)/.03)**2),.38,.03)
d=.24; save('punch_hit',room(sat(1.4*sweep(d,190,62,46)*env(d,.001,24)+.9*lp(noise(d),1100)*env(d,.0012,46)+.45*bp(noise(d),900,3600)*env(d,.0005,110),1.7),.10,.10,3000),.78)
d=.20; save('punch_wall',room(sat(1.0*sweep(d,240,95,46)*env(d,.0008,34)+.7*lp(noise(d),1500)*env(d,.0006,70),1.4),.12,.12,3400),.55)
# --- brass knuckles: the same with metal in it
d=.28; save('knuckles_hit',room(sat(1.4*sweep(d,210,66,46)*env(d,.0008,23)+.8*lp(noise(d),1300)*env(d,.001,44)+.6*bp(noise(d),1200,5200)*env(d,.0004,95)+.20*ting(2450,d,34),1.9),.12,.12,4200),.84)
d=.30; save('knuckles_wall',room(sat(.8*sweep(d,260,110,46)*env(d,.0006,36)+.42*ting(2150,d,26)+.5*bp(noise(d),1500,6500)*env(d,.0003,100),1.4),.14,.14,5200),.62)
# --- the sledgehammer: slow air, then a lot of weight
d=.62; x=t(d); save('sledge_swing',whoosh(d,.30,.115,160,1500,1000)*(1+.25*np.sin(2*np.pi*17*x))+.40*sweep(d,70,190)*np.exp(-((x-.31)/.10)**2),.52,.05)
d=.50; save('sledge_hit',room(sat(1.9*sweep(d,150,40,24)*env(d,.0012,11)+1.0*lp(noise(d),900)*env(d,.0012,26)+.7*bp(noise(d),500,3000)*env(d,.0005,60)+.12*ting(1180,d,20),2.2),.26,.18,2800),.95)
d=.60; save('sledge_wall',room(sat(1.5*sweep(d,170,48,26)*env(d,.0008,14)+.8*bp(noise(d),500,4200)*env(d,.0004,52)+.34*ting(920,d,11)+.22*ting(1630,d,15),1.9),.30,.20,4200),.88)
# --- the ringing: the same tones as before, only that they stay for longer
d=4.6; x=t(d); wob=1+.04*np.sin(2*np.pi*5.1*x); fade=np.minimum(x/.03,1)*np.exp(-np.maximum(x-2.0,0)*.80)*np.minimum((d-x)/.5,1)
save('ringing',(np.sin(2*np.pi*3150*x)*wob+.55*np.sin(2*np.pi*3167*x)+.30*np.sin(2*np.pi*4710*x+1))*fade,.50,.05)
