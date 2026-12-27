"""Sounds that came with 0.9.0: the special being ready again, and a parked car catching fire, flaring up and blowing
up. Run it from the project's folder."""
import os,re
here=os.path.dirname(os.path.abspath(__file__)); src=open(here+'/make_audio.py').read().split("\nsave('shot_rifle'")[0]; src=re.sub(r"/home/claude/[a-z/-]*class-shooter/audio/",os.path.abspath(here+'/../../audio')+'/',src)
exec(src); rng=np.random.default_rng(90)
def click(f,d=.05,k=110): return (.6*np.sin(2*np.pi*f*t(d))+.8*bp(noise(d),f*.7,min(f*3,15000)))*env(d,.0004,k)
def ting(f,d,k): return sum(a*np.sin(2*np.pi*f*m*t(d)+p)*env(d,.0004,k*q) for a,m,p,q in ((1,1,0,1),(.55,1.47,1,1.3),(.4,2.09,2,1.7),(.25,2.93,3,2.2)))
def chime(f,d,k): return sum(a*np.sin(2*np.pi*f*m*t(d))*env(d,.003,k*q) for a,m,q in ((1,1,1),(.35,2.0,1.5),(.12,3.0,2.2),(.20,1.006,1)))
# --- the special is ready: two clear notes going up, and a little shimmer on top
d=.62; save('special_ready',room(mix(d,(0,.8*chime(784,.40,11)),(.085,chime(1175,.52,7.5)),(.085,.16*chime(2349,.3,12)),(0,.10*hp(noise(.25),6000)*np.exp(-((t(.25)-.09)/.05)**2))),.18,.14,7000),.55)
# --- catching fire: a deep whoomph of fuel, then it crackles
def crackle(d,n,lo,hi,strength):
    y=np.zeros(int(SR*d))
    for at,f,a in zip(rng.uniform(0,d-.05,n),rng.uniform(lo,hi,n),rng.uniform(.3,1,n)):
        i=int(at*SR); x=click(float(f),.03,240)*float(a); y[i:i+len(x)]+=x[:len(y)-i]
    return y*strength
d=1.5; x=t(d); swell=np.minimum(x/.11,1)*np.exp(-np.maximum(x-.11,0)*2.6)
save('car_ignite',room(sat(1.6*sweep(d,95,38,5)*swell+1.3*lp(noise(d),520)*swell+.55*bp(noise(d),600,2600)*np.minimum(x/.2,1)*np.exp(-np.maximum(x-.2,0)*3.4)+crackle(d,46,900,3800,.5)*np.exp(-x*1.2),1.7),.4,.14,3000),.9,.2)
# --- flaring up: five seconds of roaring that gets louder and higher, with metal giving way and things popping faster
d=5.0; x=t(d); up=x/d
roar=lp(noise(d),600)*(.35+1.1*up**1.6)+bp(noise(d),500,2400)*(.10+.75*up**2.2)+hp(noise(d),3200)*(.03+.40*up**3)
pops=np.zeros_like(x); at=.15
while at<4.9:
    y=click(float(rng.uniform(300,2400)),.06,90)*(.5+1.6*at/d); i=int(at*SR); pops[i:i+len(y)]+=y[:len(pops)-i]; at+=max(.55*(1-at/d)**1.3,.055)*float(rng.uniform(.6,1.4))
groan=sum(.20*sweep(.7,f,f*.82)*np.sin(np.pi*t(.7)/.7)*(1+.6*np.sin(2*np.pi*31*t(.7))) for f in (182,247))
whistle=sweep(d,620,2150)*np.clip((x-2.6)/2.4,0,1)**2*(1+.3*np.sin(2*np.pi*11*x))
y=roar+pops+mix(d,(1.1,groan),(2.9,groan*1.4),(4.0,groan*1.7))+.14*whistle
save('car_flare',room(sat(y*(np.minimum(x/.25,1))*np.minimum((d-x)/.04,1),1.3),.35,.12,3600),.92,.02)
# --- the bang: bigger and longer than a grenade, with sheet metal and glass coming down after it
d=2.8; x=t(d)
boom=2.0*sweep(d,105,24,7)*env(d,.002,2.7)+1.7*lp(noise(d),750)*env(d,.003,3.1)+1.0*bp(noise(d),650,5200)*env(d,.0008,12)+.6*lp(noise(d),260)*env(d,.08,1.7)
bits=[(float(a),.22*ting(float(f),.35,14)*float(v)) for a,f,v in zip(rng.uniform(.25,1.7,9),rng.uniform(420,1500,9),rng.uniform(.4,1,9))]
glass=[(float(a),.12*click(float(f),.05,80)) for a,f in zip(rng.uniform(.2,1.5,26),rng.uniform(3500,8500,26))]
save('car_boom',room(mix(d,(0,sat(boom,2.6)),*bits,*glass),1.2,.27,2600),.98,.25)
