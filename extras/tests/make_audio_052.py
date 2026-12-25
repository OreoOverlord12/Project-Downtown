"""Grenades: pulling the pin, the throw, and bouncing off something hard."""
import numpy as np, wave
from scipy import signal
SR=44100
def band(x,lo,hi,o=2): return signal.sosfilt(signal.butter(o,(lo,hi),'band',fs=SR,output='sos'),x)
def save(name,x,peak):
    x=np.concatenate([x,np.zeros(200)]); n=len(x); x=x*np.clip((n-np.arange(n))/(.02*SR),0,1); x=x*peak/np.abs(x).max()
    w=wave.open('/home/claude/class-shooter/audio/%s.wav'%name,'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype(np.int16).tobytes()); w.close(); print(name,round(n/SR,2),'s')
r=np.random.default_rng(3)
def ting(n,parts,noise=.0,at=0):
    t=np.arange(n)/SR; x=np.zeros(n)
    for f,a,d in parts: x+=a*np.sin(2*np.pi*f*t+r.uniform(0,6.28))*np.exp(-d*t)
    x+=noise*band(r.normal(size=n),1500,9000)*np.exp(-220*t); x*=np.clip(t/.0006,0,1); return np.concatenate([np.zeros(at),x])
def mix(*a): n=max(map(len,a)); o=np.zeros(n); [o.__setitem__(slice(0,len(q)),o[:len(q)]+q) for q in a]; return o
# pin: a scrape, a click, and the ring swinging
t=np.arange(int(.05*SR))/SR; scrape=band(r.normal(size=len(t)),2500,8000)*np.sin(np.pi*t/.05)*.35
save('grenade_pin',mix(scrape,ting(int(.16*SR),[(3150,.55,42),(5230,.35,60),(7610,.18,80)],.9,int(.045*SR)),ting(int(.13*SR),[(4100,.22,50),(6350,.14,70)],.25,int(.105*SR))),.55)
# throw: cloth and air
n=int(.34*SR); t=np.arange(n)/SR; e=np.exp(-((t-.12)/.062)**2); x=band(r.normal(size=n),250,1100)*e+.55*band(r.normal(size=n),1100,3600)*np.exp(-((t-.135)/.045)**2)+.35*band(r.normal(size=n),90,300)*np.exp(-((t-.05)/.04)**2)
save('throw',x,.5)
# bounce: a heavy little lump of metal
n=int(.26*SR); t=np.arange(n)/SR
save('grenade_bounce',mix(ting(n,[(410,.9,34),(1130,.55,40),(1870,.5,46),(2960,.32,58),(4480,.18,75)],1.0),.7*np.sin(2*np.pi*(150*t-240*t*t))*np.exp(-45*t)),.7)
