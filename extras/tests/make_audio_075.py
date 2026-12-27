"""Sounds that came with 0.7.5: wood, sheet metal and soft things breaking. Run it from the project's folder."""
import os,re
here=os.path.dirname(os.path.abspath(__file__)); src=open(here+'/make_audio.py').read().split("\nsave('shot_rifle'")[0]; src=re.sub(r"/home/claude/[a-z/-]*class-shooter/audio/",os.path.abspath(here+'/../../audio')+'/',src)
exec(src); rng=np.random.default_rng(75)
def ting(f,d,k): return sum(a*np.sin(2*np.pi*f*m*t(d)+p)*env(d,.0004,k*q) for a,m,p,q in ((1,1,0,1),(.55,1.47,1,1.3),(.4,2.09,2,1.7),(.25,2.93,3,2.2)))
def crack(f,d=.07,k=70): return (.8*np.sin(2*np.pi*f*t(d)*(1-.25*t(d)/d))+1.0*bp(noise(d),f*.8,min(f*5,14000)))*env(d,.0004,k)
def pour(n,a,b,lo,hi,make): return [(float(x),make(float(f),float(v))) for x,f,v in zip(np.sort(rng.uniform(a,b,n)),rng.uniform(lo,hi,n),np.linspace(1,.25,n)*rng.uniform(.6,1.1,n))]
# boards splitting: a hard crack, then splinters and a clatter
for i,(f,s) in enumerate(((430,1.0),(330,1.25))):
    d=.75; save('wood_break%d'%(i+1),room(sat(mix(d,(0,1.5*crack(f,.10,38)),(.012,1.1*crack(f*1.7,.06,65)),(.035,.9*crack(f*1.25,.08,50)),(0,.9*sweep(.16,190/s,75,30)*env(.16,.0006,24)),*pour(11,.05,.30,700,2600,lambda f,v:.55*v*crack(f,.035,120)),*pour(6,.22,.60,300,760,lambda f,v:.55*v*crack(f,.06,60))),1.7),.22,.16,5200),.80)
# sheet metal: a bang with a ring in it
d=.9; save('metal_break',room(sat(mix(d,(0,1.2*sweep(.2,240,95,28)*env(.2,.0006,20)),(0,.9*bp(noise(.12),900,6500)*env(.12,.0004,45)),(0,.8*ting(437,.8,9)),(.004,.5*ting(811,.6,13)),(.05,.6*ting(613,.6,12)),*pour(7,.08,.45,900,2900,lambda f,v:.35*v*ting(f,.16,38))),1.7),.30,.18,5200),.78)
d=1.1; save('metal_fall',room(sat(mix(d,(0,1.5*sweep(.26,170,60,20)*env(.26,.0008,15)),(0,.8*ting(262,.9,7)),(.003,.6*ting(523,.7,10)),(0,.6*bp(noise(.1),600,4200)*env(.1,.0005,50)),(.17,.7*ting(287,.6,10)),(.17,.5*sweep(.15,150,70,25)*env(.15,.0008,25)),(.29,.35*ting(300,.4,14)),(.37,.2*ting(311,.3,18))),1.6),.45,.22,4200),.82)
d=.22; save('hit_metal',room(sat(mix(d,(0,.8*ting(1250,.18,34)),(0,.8*bp(noise(.05),1500,8000)*env(.05,.0003,90)),(0,.5*sweep(.08,320,160,50)*env(.08,.0005,50))),1.4),.10,.10,6000),.62)
d=.4; save('soft_break',room(sat(mix(d,(0,1.2*sweep(.16,150,65,25)*env(.16,.002,22)),(0,.8*bp(noise(.3),250,2200)*env(.3,.004,14)),*pour(5,.04,.22,500,1500,lambda f,v:.3*v*crack(f,.03,120))),1.3),.12,.10,3200),.60)
