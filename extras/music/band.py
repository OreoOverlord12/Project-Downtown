"""A small band: writes parts as notes, plays them with real sampled instruments, mixes them.
Everything that is played here was written for this game (menu.py, match.py)."""
import mido, numpy as np, subprocess, os, wave
from scipy import signal
SF='/usr/share/sounds/sf2/MuseScore_General_Full.sf2'; SR=48000; TMP='/tmp/music/'; os.makedirs(TMP,exist_ok=True)
class Song:
    def __init__(s,bpm,bars,swing=0.0,seed=1):
        s.us=round(60e6/bpm); s.bars=bars; s.swing=swing; s.parts={}; s.r=np.random.default_rng(seed); s.T=bars*4*s.us/1e6
    def part(s,name,bank,prog,drums=False,late=0.0,loose=.004):
        s.parts[name]=dict(bank=bank,prog=prog,drums=drums,n=[],b=[],late=late,loose=loose); return Part(s,name)
    def sec(s,bar,six):
        """bar and sixteenth to seconds, odd sixteenths a little late"""
        i=int(np.floor(six+1e-6)); fr=six-i; w=(s.swing if i%2 else 0)*(1-fr)+(s.swing if (i+1)%2 else 0)*fr; return (bar*16+six+w)*s.us/4e6
class Part:
    def __init__(s,song,name): s.s=song; s.d=song.parts[name]
    def note(s,bar,six,ln,p,v,bend=None):
        for q in (p if isinstance(p,(list,tuple)) else [p]): s.d['n'].append((bar,six,ln,q,v))
        if bend: s.d['b'].append((bar,six,ln,bend))
    def seq(s,bar,notes,tr=0,v=1.0):
        """notes: (sixteenth, length, pitch, velocity[, bend])"""
        for q in notes: s.note(bar,q[0],q[1],[x+tr for x in q[2]] if isinstance(q[2],(list,tuple)) else q[2]+tr,min(127,q[3]*v),q[4] if len(q)>4 else None)
def render(song,name,passes=2,tail=3.0):
    """one part -> stereo sound, played 'passes' times in a row, so that the end can ring into the start"""
    d=song.parts[name]; r=np.random.default_rng(abs(hash(name))%1000 if False else sum(map(ord,name))); ev=[]; ch=9 if d['drums'] else 0
    for k in range(passes):
        r2=np.random.default_rng(sum(map(ord,name)))
        for bar,six,ln,p,v in d['n']:
            t=song.sec(bar,six)+k*song.T+d['late']+r2.normal(0,d['loose']); e=t+max(ln*song.us/4e6-.012,.03); vel=int(np.clip(v+r2.normal(0,4),1,127)); t=max(t,0); ev+=[(t,2,'on',p,vel),(e,1,'off',p,0)]
        for bar,six,ln,kind in d['b']:
            t=song.sec(bar,six)+k*song.T+d['late']; L=ln*song.us/4e6
            if kind=='scoop': c=[(0,-1.0),(.03,-.7),(.06,-.35),(.09,-.1),(.11,0)]
            elif kind=='fall': c=[(0,0),(L*.45,0),(L*.6,-1.2),(L*.75,-3.0),(L*.9,-5.5),(L+.05,0)]
            elif kind=='slide': c=[(0,-2.0),(.03,-1.2),(.06,-.4),(.08,0)]
            elif kind=='shake': c=[(0,0)]+[(L*.35+i*.03,.35*(1 if i%2 else -1)) for i in range(int(L*.6/.03))]+[(L,0)]
            else: continue
            ev+=[(max(t+a,0),0,'bend',b,0) for a,b in c]
    ev.sort(key=lambda q:(q[0],q[1])); m=mido.MidiFile(ticks_per_beat=9600); tr=mido.MidiTrack(); m.tracks.append(tr); tr.append(mido.MetaMessage('set_tempo',tempo=1000000)); 
    tr.append(mido.Message('control_change',channel=ch,control=0,value=d['bank'])) if not d['drums'] else None
    tr.append(mido.Message('program_change',channel=ch,program=d['prog'])); [tr.append(mido.Message('control_change',channel=ch,control=c,value=x)) for c,x in ((101,0),(100,0),(6,12),(38,0),(7,110),(10,64),(11,127))]; last=0
    for t,_,k,a,b in ev:
        q=int(round(t*9600)); dt=max(q-last,0); last=max(q,last)
        tr.append(mido.Message('pitchwheel',channel=ch,pitch=int(np.clip(a/12*8192,-8192,8191)),time=dt) if k=='bend' else mido.Message('note_on' if k=='on' else 'note_off',channel=ch,note=int(a),velocity=int(b),time=dt))
    f=TMP+name; tr.append(mido.Message('note_on',channel=ch,note=0,velocity=0,time=int((song.T*passes+tail)*9600)-last if song.T*passes+tail>last/9600 else 0)); m.save(f+'.mid')
    subprocess.run(['fluidsynth','-ni','-q','-R','0','-C','0','-g','0.5','-r',str(SR),'-o','synth.midi-bank-select=mma' if d['bank']>0 and False else 'synth.midi-bank-select=gs','-O','float','-T','wav','-F',f+'.wav',SF,f+'.mid'],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    from scipy.io import wavfile
    sr,x=wavfile.read(f+'.wav'); x=x.astype(np.float32)/(1 if x.dtype.kind=='f' else 32768); n=int((song.T*passes+tail)*SR); x=x[:n]; return np.pad(x,((0,n-len(x)),(0,0)))
def eq(x,*fs):
    """('hp',80) ('lp',9000) ('bell',freq,db,q) ('low',freq,db) ('high',freq,db)"""
    for f in fs:
        if f[0] in ('hp','lp'): x=signal.sosfilt(signal.butter(2,f[1],{'hp':'high','lp':'low'}[f[0]],fs=SR,output='sos'),x,axis=0); continue
        w=2*np.pi*f[1]/SR; A=10**(f[2]/40); c=np.cos(w); q=f[3] if len(f)>3 else .7; a=np.sin(w)/(2*q)
        if f[0]=='bell': b=[1+a*A,-2*c,1-a*A]; aa=[1+a/A,-2*c,1-a/A]
        else:
            s=1 if f[0]=='low' else -1; k=2*np.sqrt(A)*a; b=[A*((A+1)-s*(A-1)*c+k),s*2*A*((A-1)-s*(A+1)*c),A*((A+1)-s*(A-1)*c-k)]; aa=[(A+1)+s*(A-1)*c+k,-s*2*((A-1)+s*(A+1)*c),(A+1)+s*(A-1)*c-k]
        x=signal.lfilter(np.array(b)/aa[0],np.array(aa)/aa[0],x,axis=0)
    return x.astype(np.float32)
def pan(x,p,width=1.0):
    m=x.mean(1); s=(x[:,0]-x[:,1])*.5*width; l,r=np.cos((p+1)*np.pi/4),np.sin((p+1)*np.pi/4); return np.stack([m*l*1.414+s,m*r*1.414-s],1)
def squash(x,db=-18,ratio=3.0,att=.006,rel=.12,makeup=0.0):
    e=np.abs(x).max(1); h=SR//1000; n=len(e)//h; p=np.sqrt((e[:n*h].reshape(n,h)**2).mean(1)+1e-12); L=20*np.log10(p+1e-9); g=np.zeros(n); a,b=np.exp(-.001/att),np.exp(-.001/rel); s=0.0
    want=np.minimum(0,(db-L)*(1-1/ratio))
    for i in range(n): s=(a if want[i]<s else b)*s+(1-(a if want[i]<s else b))*want[i]; g[i]=s
    k=np.interp(np.arange(len(x))/h,np.arange(n)+.5,g); return (x*10**((k[:,None]+makeup)/20)).astype(np.float32)
def warm(x,drive=1.5): return (np.tanh(x*drive)/np.tanh(drive) if drive>0 else x).astype(np.float32)
def room(x,secs=1.1,dark=5200,pre=.012,seed=3):
    """a small club: a few early echoes and a short tail"""
    r=np.random.default_rng(seed); n=int(secs*1.3*SR); t=np.arange(n)/SR; ir=r.normal(size=(n,2))*np.exp(-6.9*t/secs)[:,None]*.05; ir=eq(ir,('lp',dark),('hp',220)); lo=eq(ir,('lp',1200)); ir=ir*np.exp(-2.5*t)[:,None]+lo*.6
    for q in range(9): i=int((.007+.045*r.random())*SR); ir[i,q%2]+=.16*(1-q/12)*r.choice([-1,1])
    ir=np.pad(ir,((int(pre*SR),0),(0,0))); return np.stack([signal.fftconvolve(x[:,c],ir[:,c])[:len(x)] for c in (0,1)],1).astype(np.float32)
def leslie(x,fast,depth=.55):
    """the spinning speaker of an organ: 'fast' is 0..1 over time"""
    m=x.mean(1); n=len(m); sp=.9+5.8*fast; ph=2*np.pi*np.cumsum(sp)/SR; out=[]
    lo=eq(m[:,None],('lp',750))[:,0]; hi=m-lo
    for off in (0,np.pi*.55):
        d=.00045*np.sin(ph+off)*SR+30; i=np.arange(n)-d; q=np.interp(i,np.arange(n),hi); out.append(q*(1-depth*.5+depth*.5*np.cos(ph+off))+lo*(1-.12+.12*np.cos(ph*.86+off)))
    return np.stack(out,1).astype(np.float32)
def loud(x):
    from scipy.io import wavfile
    wavfile.write(TMP+'_m.wav',SR,x.astype(np.float32)); o=subprocess.run(['ffmpeg','-hide_banner','-nostats','-i',TMP+'_m.wav','-af','ebur128=peak=true','-f','null','-'],capture_output=True,text=True).stderr
    g=lambda k: float([l for l in o.split('Summary')[-1].splitlines() if k in l][0].split(':')[1].split()[0]); return g('I:'),g('Peak:'),g('LRA:')
def loop(x,song):
    """the second time around, so that everything still ringing from the end is already there"""
    a=int(round(song.T*SR)); h=int(.05*SR); return x[a-h:2*a-h] # a hair early, so the first hit isn't cut in half
def master(x,target):
    x=eq(x,('hp',32)); x=squash(x,-16,2.0,.02,.18); I,_,_=loud(x); x=x*10**((target-I)/20); pk=np.abs(x).max()
    if pk>.80: # catch the highest peaks softly
        c=.80; k=.62; a=np.abs(x); y=np.where(a>k,k+(c-k)*np.tanh((a-k)/(c-k)),a); x=np.sign(x)*y
    return x.astype(np.float32)
def save(x,path,q=5):
    from scipy.io import wavfile
    wavfile.write(TMP+'out.wav',SR,x); subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-i',TMP+'out.wav','-ar','44100','-c:a','libvorbis','-q:a',str(q),path],check=True); print(path,'%.1f s'%(len(x)/SR),'%.2f MB'%(os.path.getsize(path)/1e6),'loudness %.1f peak %.1f range %.1f'%loud(x))
