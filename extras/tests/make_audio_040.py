"""Hellfire being switched on: a deep breath of flame."""
import numpy as np, wave
from scipy import signal
SR=44100; n=int(1.15*SR); t=np.arange(n)/SR; r=np.random.default_rng(7)
noise=r.normal(size=n); out=np.zeros(n)
for lo,hi,a,rise,fall in ((60,260,1.0,.10,2.6),(260,900,.75,.16,3.6),(900,3200,.30,.22,5.0)):
    b=signal.sosfilt(signal.butter(2,(lo,hi),'band',fs=SR,output='sos'),noise); out+=a*b/np.abs(b).max()*np.clip(t/rise,0,1)**1.6*np.exp(-fall*np.clip(t-rise,0,None))
flutter=signal.sosfilt(signal.butter(2,16,fs=SR,output='sos'),r.normal(size=n)); out*=1+.55*flutter/np.abs(flutter).max()
out+=.75*np.sin(2*np.pi*(70*t-34*np.clip(t,0,.5)**2))*np.clip(t/.02,0,1)*np.exp(-6*t)
for k in range(60): # crackle
    i=int(r.uniform(.08,.95)*SR); m=int(r.uniform(.0008,.004)*SR); out[i:i+m]+=r.uniform(.08,.30)*np.exp(-3*(i/SR))*r.normal(size=len(out[i:i+m]))*np.hanning(m)[:len(out[i:i+m])]
out=np.tanh(out*1.6); out*=np.clip((n-np.arange(n))/(.12*SR),0,1); out*=.82/np.abs(out).max()
w=wave.open('/home/claude/class-shooter/audio/hellfire.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((out*32767).astype(np.int16).tobytes()); w.close()
