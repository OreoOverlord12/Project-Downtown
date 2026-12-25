"""Sliding over the street, and Bob's heavy steps while he charges."""
import numpy as np, wave
from scipy import signal
SR=44100
OUT='/home/claude/gh/class-shooter/audio/%s.wav'
def band(x,lo,hi,o=2): return signal.sosfilt(signal.butter(o,(lo,hi),'band',fs=SR,output='sos'),x)
def low(x,hi,o=2): return signal.sosfilt(signal.butter(o,hi,'low',fs=SR,output='sos'),x)
def save(name,x,peak):
    x=np.concatenate([x,np.zeros(200)]); n=len(x); x=x*np.clip((n-np.arange(n))/(.03*SR),0,1); x=x*peak/np.abs(x).max()
    w=wave.open(OUT%name,'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype(np.int16).tobytes()); w.close(); print(name,round(n/SR,2),'s')
r=np.random.default_rng(11)
# slide: a thump as the body goes down, then cloth and grit scraping, getting lower and quieter as it slows down
n=int(.95*SR); t=np.arange(n)/SR; nz=r.normal(size=n)
grit=np.abs(low(r.normal(size=n),38,2)); grit=.45+grit/grit.max()*1.1
env=np.clip(t/.035,0,1)*np.exp(-2.6*t)
hi,mid,lo_=band(nz,2200,5200),band(nz,700,2200),band(r.normal(size=n),160,700)
k=np.clip(t/.8,0,1)
x=(hi*(1-k)**1.6*.55+mid*(1-.5*k)*.9+lo_*.8)*env*grit
thump=np.sin(2*np.pi*(95*t-90*t*t))*np.exp(-22*t)*np.clip(t/.004,0,1)
save('slide',x/np.abs(x).max()+.55*thump,.62)
# stomp: boot, floor, and the weight behind it
n=int(.34*SR); t=np.arange(n)/SR
x=np.sin(2*np.pi*(78*t-70*t*t))*np.exp(-17*t)*np.clip(t/.003,0,1)+.35*band(r.normal(size=n),180,900)*np.exp(-38*t)+.16*band(r.normal(size=n),1200,4200)*np.exp(-60*t)
b=np.zeros(n); q=int(.055*SR); b[q:]=.22*band(r.normal(size=n-q),300,1800)*np.exp(-34*t[:n-q]); save('stomp',x+b,.8)
