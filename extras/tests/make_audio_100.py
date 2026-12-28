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
