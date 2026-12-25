"""The tune during matches: low-key, mostly bass and hands on drums, so footsteps stay easy to hear."""
from band import *
s=Song(96,64,swing=.20,seed=9); r=s.r
bass=s.part('bass',0,32,late=.004); ep=s.part('ep',0,4,late=.006,loose=.005); gtr=s.part('guitar',0,28,late=.003); vib=s.part('vibes',0,11,late=.008,loose=.006); pad=s.part('pads',0,16); mute=s.part('mute',0,59,late=.018,loose=.008)
kit=s.part('drums',128,8,True,loose=.003); perc=s.part('perc',128,0,True,late=.002,loose=.005)
A=['Dm','G']*4; Bs=['Bb','Bb','Am','Dm','Gm','C','F','A7']
form=A+A+A+Bs+A+A+Bs+A
CH={'Dm':(53,60,64),'G':(53,59,64),'Bb':(50,57,60),'Am':(55,60,64),'Gm':(53,58,62),'C':(58,64,69),'F':(57,60,67),'A7':(55,61,65)}
SECT=lambda b:b//8
for b,c in enumerate(form):
    k=SECT(b); quiet=k in (4,); 
    # bass
    L={'Dm':[(0,3,38,98),(3,1,38,44),(6,2,45,80),(8,2,48,86),(10,3,50,92),(14,2,48,76)],'G':[(0,3,43,96),(4,1,43,44),(6,2,50,80),(8,2,47,84),(10,2,50,86),(12,2,43,78),(14,2,40,82)],
       'Bb':[(0,4,46,94),(6,2,41,78),(8,3,46,86),(12,2,45,74),(14,2,41,74)],'Am':[(0,4,45,94),(6,2,40,78),(8,3,45,86),(12,2,43,74),(14,2,40,78)],'Gm':[(0,4,43,94),(6,2,50,80),(8,3,46,84),(12,2,43,76),(14,2,41,76)],'C':[(0,4,36,96),(6,2,43,80),(8,3,48,86),(12,2,46,76),(14,2,43,78)],'F':[(0,4,41,94),(6,2,48,80),(8,3,45,84),(12,2,41,76),(14,2,40,78)],'A7':[(0,4,45,94),(6,2,49,78),(8,2,45,84),(10,2,43,78),(12,2,40,80),(14,2,37,84)]}[c]
    if quiet and b%2==1: L=L[:3]
    bass.seq(b,L)
    # electric piano
    if k in (3,6): ep.seq(b,[(0,5.5,CH[c],62),(6.0,5,CH[c],50)]+([(14,1.6,CH[c][1:],44)] if b%2 else []))
    elif quiet: ep.seq(b,[(6,3.2,CH[c],52)] if b%2==0 else [(2,1.2,CH[c],46),(10,4,CH[c],52)])
    else: ep.seq(b,[(0,1.5,CH[c],60),(6,4.5,CH[c],54)] if b%2==0 else [(3,1.2,CH[c],52),(6,4.0,CH[c],56),(14,1.4,CH[c][1:],42)])
    if k in (3,6): pad.note(b,0,15.6,CH[c],50)
    # guitar picks a little pattern
    if k in (1,2,5): gtr.seq(b,{'Dm':[(2,.8,62,70),(3,.8,65,58),(5,.8,67,74),(8,.8,65,64),(11,.8,62,68),(14,.8,60,60)],'G':[(2,.8,59,68),(3,.8,62,58),(5,.8,64,74),(8,.8,62,62),(11,.8,59,66),(14,.8,57,60)]}[c])
    if k in (3,6): gtr.seq(b,[(2,.8,CH[c][1]+0,58),(5,.8,CH[c][2],62),(10,.8,CH[c][1],56),(13,.8,CH[c][2],58)])
    # drums: rim, soft kick, light hats
    if not quiet:
        kit.seq(b,[(0,1,36,86),(10,1,36,72)]+([(7,1,36,54)] if b%2 else [])+[(4,1,37,66),(12,1,37,70)]+[(a,.7,42,[54,20,40,26][a%4]+int(r.integers(-5,5))) for a in range(0,16,2)]+([(11,.6,42,24)] if b%2 else [])+([(14,1.4,46,40)] if b%8==5 else []))
        if b%8==7: kit.seq(b,[(13,1,45,54),(14,1,45,62),(15,1,41,66)])
    else: kit.seq(b,[(0,1,36,76)]+[(4,1,44,50),(12,1,44,52)])
    if b%16==0: kit.note(b,0,6,51,44)
    perc.seq(b,[(a,1,70,(48 if a%4==0 else 26 if a%2 else 36)) for a in range(16)])
    if k in (0,2,4,5,7): perc.seq(b,[(0,1,63,58),(3,1,62,44),(6,1,63,50),(8,1,64,64),(11,1,62,40),(14,1,64,56),(15,1,64,44)] if b%2==0 else [(0,1,63,56),(4,1,62,48),(6,1,63,52),(7,1,63,40),(10,1,64,62),(12,1,62,46),(14,1,63,50)])
# vibraphone: a small question and answer
Q=[(0,[(4,3,69,66),(8,3,72,64),(12,7,76,74)]),(1,[(6,3,74,62),(10,7,71,66)]),(2,[(4,2,77,70),(6,2,76,60),(8,6,72,66)]),(3,[(2,10,74,66)])]
for b0 in (16,20,56): 
    for b,n in Q: vib.seq(b0+b,n)
W=[(0,[(4,4,74,60),(10,6,69,58)]),(2,[(4,4,72,60),(10,6,76,62)]),(4,[(4,4,74,60),(10,6,70,58)]),(5,[(6,8,76,62)]),(6,[(4,4,72,60),(10,6,69,60)]),(7,[(4,8,73,60)])]
for b0 in (24,48):
    for b,n in W: vib.seq(b0+b,n)
# muted trumpet, far away and only now and then
for b0 in (40,44): 
    mute.seq(b0,[(6,2,69,70),(8,5.5,74,84,'scoop'),(14,1.5,72,68)]); mute.seq(b0+1,[(0,2.6,74,76),(4,7.5,71,78)])
    if b0==44: mute.seq(b0+2,[(8,1.8,76,78),(10,1.8,74,70),(12,3.6,72,74)]); mute.seq(b0+3,[(0,9,74,78)])
if __name__=='__main__':
    X={n:render(s,n) for n in s.parts}; N=len(X['bass']); t=np.arange(N)/SR; M={}
    trem=1-.22+.22*np.sin(2*np.pi*4.6*t); trem2=1-.22-.22*np.sin(2*np.pi*4.6*t)
    M['bass']=pan(squash(eq(X['bass'],('hp',40),('bell',110,2.0,.9),('bell',420,-2,1.0),('lp',3800)),-20,3.5,.012,.14),0,0)
    M['drums']=squash(eq(X['drums'],('hp',32),('bell',360,-2.5,.9),('high',6500,-2.0)),-16,2.5,.01,.1); M['perc']=eq(X['perc'],('hp',170),('lp',7500))
    M['ep']=eq(X['ep'],('hp',170),('bell',350,-2,.9),('lp',4200))*np.stack([trem,trem2],1).astype(np.float32); M['guitar']=pan(eq(X['guitar'],('hp',200),('lp',4200)),.42,.3)
    M['pads']=eq(leslie(X['pads'],np.full(N,.08)),('hp',240),('lp',2200)); M['vibes']=pan(eq(X['vibes'],('hp',300),('lp',5200)),-.36,.6); M['mute']=pan(eq(X['mute'],('hp',320),('bell',2600,-3.0,1.0),('lp',5200)),.18,.4)
    LV={'bass':-20.0,'drums':-23.5,'perc':-29.5,'ep':-25.5,'guitar':-31.0,'pads':-35.5,'vibes':-29.0,'mute':-28.5}; SEND={'bass':.03,'drums':.18,'perc':.22,'ep':.22,'guitar':.28,'pads':.25,'vibes':.45,'mute':.65}
    mix=np.zeros((N,2),np.float32); wet=np.zeros((N,2),np.float32)
    for n,x in M.items(): I,_,_=loud(x); g=10**((LV[n]-I)/20); mix+=x*g; wet+=x*g*SEND[n]; print('%-8s %.1f'%(n,I),end='  ')
    print(); mix+=room(wet,1.5,4200); mix=eq(mix,('bell',2600,-1.5,.8)); out=master(loop(mix,s),-19.0); save(out,'/home/claude/class-shooter/audio/music_match.ogg',4)
