"""Sounds that came with 0.8.0: Tokenz coming in and going out, unlocking, and a chain-link fence. Run it from the project's folder."""
import os,re
here=os.path.dirname(os.path.abspath(__file__)); src=open(here+'/make_audio.py').read().split("\nsave('shot_rifle'")[0]; src=re.sub(r"/home/claude/[a-z/-]*class-shooter/audio/",os.path.abspath(here+'/../../audio')+'/',src)
exec(src); rng=np.random.default_rng(80)
def coin(f,d,k,hit=.5): # a small brass disc: two rows of overtones that beat against each other
    x=sum(a*np.sin(2*np.pi*f*m*t(d)+p)*env(d,.0003,k*q) for a,m,p,q in ((1,1,0,1),(.7,1.004,1.1,1.05),(.55,1.618,.4,1.35),(.40,2.41,1.9,1.7),(.22,3.37,.8,2.3)))
    return x+hit*bp(noise(d),f*1.6,min(f*5,15000))*env(d,.0002,260)
def bell(f,d,k): return sum(a*np.sin(2*np.pi*f*m*t(d))*np.exp(-t(d)*k*q) for a,m,q in [(1,1,1),(.4,2,1.6),(.18,3.01,2.4)])*np.minimum(t(d)/.003,1)
# a handful of coins dropping into a tray, each a bit higher than the last
notes=(1568,1760,2093,2349,2637,3136)
save('tokens_in',room(mix(.95,*[(i*.062+float(rng.uniform(0,.008)),(.62+.07*i)*coin(f,.42,13)) for i,f in enumerate(notes)],(.36,.55*bell(1568,.55,6.5)),(.36,.32*bell(2349,.5,7.5))),.16,.10,7000),.50)
# one coin through a slot: a clink, it rolls, falls into the box, and the machine says thanks
d=.80; roll=sum(((-1)**i)*0 for i in range(1))
save('tokens_out',room(mix(d,(0,.9*coin(2200,.20,26)),(.045,.45*coin(1850,.14,34)),*[(.09+.026*i,.22*(1-.09*i)*coin(1500-60*i,.05,80,.3)) for i in range(6)],(.27,1.1*sweep(.12,230,90,40)*env(.12,.0006,34)),(.27,.7*coin(980,.24,22,.8)),(.36,.50*bell(784,.40,8.5)),(.44,.50*bell(1175,.36,8.5))),.16,.10,6000),.55)
# all characters are there
save('unlocked',room(mix(1.7,(0,.55*bell(523,1.2,4)),(.09,.55*bell(659,1.2,4)),(.18,.60*bell(784,1.2,3.6)),(.30,.75*bell(1047,1.3,3.0)),(.30,.35*bell(1568,1.2,3.4)),(.30,.30*bell(523,1.2,3.4)),*[(.42+.05*i,.10*coin(f,.25,20,.2)) for i,f in enumerate((2093,2637,3136,4186))]),.35,.16,6000),.58)
# wire mesh: a rattle when it's hit, and the whole net coming down
def rattle(n,a,b,lo,hi,v): return [(float(x),v*float(w)*coin(float(f),.10,46,.7)) for x,f,w in zip(np.sort(rng.uniform(a,b,n)),rng.uniform(lo,hi,n),np.linspace(1,.3,n))]
save('chain_hit',room(sat(mix(.34,(0,.5*coin(1500,.16,34,1.0)),*rattle(9,.004,.20,1700,4200,.42)),1.3),.12,.10,7000),.50)
save('chain_break',room(sat(mix(.95,(0,1.0*coin(700,.35,14,1.2)),(0,.5*sweep(.12,190,80,36)*env(.12,.0008,30)),*rattle(20,.01,.42,1100,3900,.60),*rattle(12,.42,.80,1300,3200,.28),(.40,.5*sweep(.14,130,60,28)*env(.14,.001,26))),1.5),.24,.14,6000),.74)
