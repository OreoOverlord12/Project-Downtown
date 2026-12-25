"""The menu tune: an easygoing soul-jazz blues in F with a small horn section, organ and guitar."""
from band import *
s=Song(108,72,swing=.16,seed=4); r=s.r
INTRO,H1,H2,BR1,SOLO,BR2,H3,TAG=0,4,16,28,36,48,56,68
bass=s.part('bass',0,33,late=.002); gtr=s.part('guitar',8,28,late=.004); org=s.part('organ',0,17,late=.004); pad=s.part('pads',0,16)
tpt=s.part('trumpet',0,56,late=.008,loose=.006); ten=s.part('tenor',0,66,late=.013,loose=.007); tbn=s.part('bone',0,57,late=.010,loose=.006); bar_=s.part('bari',0,67,late=.010)
kit=s.part('drums',128,8,True,loose=.0025); perc=s.part('perc',128,0,True,late=.002,loose=.005); mute=s.part('mute',0,59,late=.014,loose=.008); vib=s.part('vibes',0,11,late=.004)
BLUES=['F7','F7','F7','F7','B9','B9','F7','F7','G7','C9','F7','C9']; BRIDGE=['D7','D7','G9','G9','G7','G7','C9','C9']
CH={'F7':(57,63,67,72),'B9':(56,62,65,72),'C9':(58,64,67,74),'G7':(58,62,65,67),'D7':(60,65,69,74),'G9':(59,65,69,74)}; ROOT={'F7':29,'B9':34,'C9':36,'G7':31,'D7':38,'G9':31}
form=['F7']*4+BLUES+BLUES+BRIDGE+BLUES+BRIDGE+BLUES+['F7']*4
# ---- bass: a two bar figure that climbs up to the octave and strolls back down
R0={'F7':([(0,3,0,104),(3,1,0,52),(6,2,7,92),(8,3,9,98),(12,2,10,94),(14,2,11,88)],[(0,3,12,106),(4,1,12,60),(6,2,10,92),(8,2,9,90),(10,2,7,86),(12,2,4,96),(14,1,2,84),(15,1,1,70)])}
def bassbar(b,c,odd,nxt):
    k=ROOT[c]; n=R0['F7'][odd]
    if c in ('G7','D7'): n=[(a,l,{4:3,9:10,11:12}.get(p,p),v) for a,l,p,v in n] if not odd else [(a,l,{4:3,9:10}.get(p,p),v) for a,l,p,v in n]
    n=[(a,l,p-(12 if k+p>50 else 0),v) for a,l,p,v in n]; bass.seq(b,n,k)
for b,c in enumerate(form):
    if b in (70,71): continue
    if c=='G7' and form[(b+1)%72]=='C9' and not BR1<=b<SOLO and not BR2<=b<H3: bass.seq(b,[(0,3,0,104),(4,2,3,84),(6,2,5,88),(8,2,7,98),(10,1,7,60),(12,2,10,92),(14,2,11,84)],31); continue # walks into the C
    if c=='C9' and b-1>=0 and form[b-1]=='G7' and not BR1<=b<SOLO and not BR2<=b<H3: bass.seq(b,[(0,3,0,104),(4,2,-2,84),(6,2,-5,90),(8,2,-3,96),(10,2,-2,84),(12,2,0,92),(14,2,-6,88)],36); continue
    bassbar(b,c,b%2,form[(b+1)%72])
def chord(b,six,c):
    """the guitar leaves out the seventh while the tune sits right next to it"""
    now={int(p)%12 for n in ('tenor','trumpet','mute','organ') for (bb,q,l,p,v) in s.parts[n]['n'] if bb*16+q<b*16+six+1.2 and bb*16+q+l>b*16+six+.05}
    return tuple(p for p in CH[c][1:] if not any((p-x)%12 in (1,11) for x in now)) or (CH[c][3],)
def guitars():
  # ---- guitar: short chops around the backbeat, with a little scratching
  for b,c in enumerate(form):
      if b<2 or b>=70: continue
      hi=0
      pat=[(4,1.1,hi,86),(7,.7,hi,58),(11,.7,hi,54),(12,1.1,hi,88),(15,.6,hi,50)] if b%2==0 else [(3,.7,hi,56),(4,1.1,hi,86),(10,2.0,hi,72),(12,1.0,hi,84)]
      if BR1<=b<SOLO or BR2<=b<H3: pat=[(2,1.6,hi,72),(4,.8,hi,80),(7,1.4,hi,66),(10,1.6,hi,72),(12,.8,hi,82),(15,.8,hi,60)]
      gtr.seq(b,[(q[0],q[1],chord(b,q[0],c),q[3]) for q in pat])
# ---- drums
K,S,H,O,PH,RD,BL,CR,T1,T2,T3,SD=36,38,42,46,44,51,53,49,48,45,41,37
def beat(b,kind,fill=False,crash=False):
    kick=[(0,112),(6,82),(10,100)] if b%2==0 else [(0,108),(3,74),(10,102),(13,64)]
    if kind=='bridge': kick=[(0,110),(7,84),(8,96)] if b%2==0 else [(0,108),(7,86),(10,96)]
    kit.seq(b,[(a,1,K,v) for a,v in kick])
    if not fill: kit.seq(b,[(4,1,S,104),(12,1,S,108)]+[(a,1,S,int(v)) for a,v in ((7,30),(9,36),(15,26)) if r.random()<.8])
    if kind=='bridge' or kind=='ride': kit.seq(b,[(a,1,RD,(82 if a%4==0 else 58)) for a in range(0,16,2)]+[(4,1,PH,60),(12,1,PH,60)]+[(a,1,RD,38) for a in (3,11)])
    else:
        op=b%4==3; kit.seq(b,[(a,1,H,[84,0,60,0][a%4]+int(r.integers(-6,6))) for a in range(0,14 if op or fill else 16,2)]+[(a,.8,H,34) for a in (3,11) if r.random()<.7]); 
        if op and not fill: kit.seq(b,[(14,1.6,O,72)])
    if crash: kit.note(b,0,4,CR,96)
    if fill==1: kit.seq(b,[(4,1,S,104),(10,1,S,70),(11,1,S,84),(12,1,S,104),(13,1,T1,88),(14,1,T2,96),(15,1,T3,104)])
    if fill==2: kit.seq(b,[(4,1,S,104),(8,1,S,88),(9,1,S,52),(10,1,S,92),(12,1,T1,100),(13,1,T1,70),(14,1,T3,104)])
    if fill==3: kit.seq(b,[(4,1,S,104),(12,1,S,96),(13,1,S,60),(14,1,S,108),(15,1,S,84)])
starts={H1,H2,BR1,SOLO,BR2,H3,TAG}
for b in range(70):
    kd='bridge' if BR1<=b<SOLO or BR2<=b<H3 else ('ride' if SOLO<=b<BR2 else 'hat'); beat(b,kd,fill=(1 if b+1 in (H1,H3,TAG) else 2 if b+1 in (BR1,BR2) else 3 if b+1 in (H2,SOLO) else 0),crash=b in starts)
kit.seq(70,[(0,1,K,114),(0,1,CR,80),(4,1,S,108),(6,1,K,86),(7,1,S,40),(9,1,S,60),(10,1,K,100),(12,1,S,108),(14,1,S,74)]+[(a,1,H,70) for a in (2,4,6,8,10,12,14)]); kit.seq(71,[(0,1,K,112),(3,1,S,96),(4,1,S,60),(6,1,S,104),(7,1,K,80),(8,1,T1,100),(9,1,T1,72),(10,1,T2,102),(11,1,T2,76),(12,1,T3,108),(14,1,S,112),(15,1,S,88)]); kit.note(0,0,4,CR,92)
# ---- shaker, tambourine and congas
for b in range(72):
    if H2<=b<BR1 or H3<=b<70: perc.seq(b,[(4,1,54,72),(12,1,54,78)]+[(a,1,54,34) for a in (2,6,10,14)])
    if b<H1 or SOLO<=b<BR2 or b>=TAG: perc.seq(b,[(0,1,63,70),(3,1,62,54),(4,1,62,66),(6,1,63,58),(8,1,64,74),(10,1,63,56),(11,1,62,48),(12,1,62,66),(14,1,64,70),(15,1,64,56)])
    if BR1<=b<SOLO or BR2<=b<H3: perc.seq(b,[(a,1,70,(56 if a%4==0 else 34 if a%2 else 44)) for a in range(16)])
# ---- the tune (starting at the first bar of the twelve)
F,G,Af,A,Bf,C,D,Ef,E_=65,67,68,69,70,72,74,75,76
TUNE=[(0,[(0,1.6,A,92),(2,1.4,C,86),(4,3.6,D,104,'scoop'),(8,1.4,C,84),(12,1.6,A,82),(14,5.6,C,100)]),(1,[(6,1.4,Af,78),(7.5,.6,A,70),(8,1.6,G,86),(10,4.6,F,98)]),
      (2,[(8,1.4,C,78),(10,1.4,D,84),(12,1.6,F+12,98),(14,1.6,D,86)]),(3,[(0,2.6,Ef,102,'scoop'),(4,1.4,D,84),(6,1.6,C,86),(8,1.6,A,84),(10,3.6,C,92)]),
      (4,[(0,1.6,Bf,92),(2,1.4,D,86),(4,3.6,F+12,106,'scoop'),(8,1.4,D,84),(12,1.6,Bf,82),(14,5.6,C,100)]),(5,[(6,1.4,Bf,80),(8,1.6,Af,88),(10,4.6,F,96)]),
      (6,[(0,1.6,A,92),(2,1.4,C,86),(4,3.6,D,104,'scoop'),(8,1.4,C,84),(12,1.6,A,82),(14,3.6,C,98)]),(7,[(4,1.6,Af,86),(6,1.4,G,80),(8,5.0,F,98)]),
      (8,[(0,1.6,Bf,92),(2,1.4,D,88),(4,3.4,F+12,104),(8,1.6,D,86),(10,1.4,Bf,80),(12,1.6,D,88),(14,1.6,Bf,82)]),(9,[(0,3.4,G,96),(4,1.6,Bf,84),(6,1.6,D,90),(8,3.6,E_,106,'scoop'),(12,1.6,D,86),(14,1.6,Bf,82)]),
      (10,[(0,1.2,A,96),(2,1.2,C,90),(4,1.6,F+12,110),(8,1.2,F+12,104),(10,3.0,D,92)]),(11,[(2,1.2,C,84),(4,1.2,D,86),(6,1.2,C,82),(8,1.6,G,90),(12,1.4,G,80),(14,1.4,Af,84)])]
TONES={'F7':(5,9,0,3,7),'B9':(10,2,5,8,0),'C9':(0,4,7,10,2),'G7':(7,10,2,5)}
def under(p,c):
    """a third to a sixth below the tune, always from the chord, never a half step from what the organ holds"""
    held=(57,60,67) if c=='F7' else CH[c][:3]; best=[q for q in range(p-10,p-2) if q%12 in TONES[c] and not any(abs(q-h)==1 for h in held)]
    return min(best,key=lambda q:abs(p-5-q))
def head(b0,harmony,both):
    for b,n in TUNE:
        ten.seq(b0+b,n,-12)
        if both: tpt.seq(b0+b,[q[:4]+((q[4],) if len(q)>4 and False else ()) for q in n],0,.84)
        if harmony: tbn.seq(b0+b,[(a,l,under(p,BLUES[b]),v*.72) for a,l,p,v,*_ in n])
def stab(b,six,c,v=96,ln=1.0,fall=False):
    n={'F7':(63,69,72),'B9':(62,68,72),'C9':(64,70,74),'G7':(62,65,70),'D7':(60,65,69),'G9':(65,71,74)}[c]; k=('fall',) if fall else ()
    tpt.seq(b,[(six,ln,n[2],v)+k]); ten.seq(b,[(six,ln,n[1]-0,v*.92)+k]); tbn.seq(b,[(six,ln,n[0]-0,v*.9)+k]); bar_.seq(b,[(six,ln,ROOT[c]+(12 if ROOT[c]<34 else 0),v*.86)+k])
head(H1,False,False); head(H2,False,True); head(H3,True,True)
# answers between the lines
for b0,v in ((H1,.8),(H2,.95)):
    org.seq(b0+1,[(14,.9,[60,63,69],74)],0,v); org.seq(b0+3,[(14,.9,[60,63,69],78)],0,v); org.seq(b0+5,[(14,2.6,[60,62,68],74)],0,v); org.seq(b0+7,[(13,.8,[60,63,69],78),(14,1.6,[60,63,69],82)],0,v); org.seq(b0+11,[(10,1,[58,64,67],84),(12,.8,[58,64,67],70)],0,v)
for b,six in ((H2+1,15),(H2+7,14),(H3+1,15),(H3+5,15),(H3+7,14)): stab(b,six,form[b],84,.8)
stab(H2+11,10,'C9',96,1.0); stab(H2+11,14,'C9',104,1.6); stab(H3+11,10,'C9',100,1.0); stab(H3+11,14,'C9',108,1.6)
# organ pads under it all
for b,c in enumerate(form):
    if H2<=b<BR1 or H3<=b<TAG: pad.note(b,0,15.4,(57,60,67) if c=='F7' else CH[c][:3],56)
    if BR1<=b<SOLO or BR2<=b<H3: pad.note(b,0,15.6,CH[c],60)
# ---- bridge: muted trumpet the first time, all horns the second
BT=[(0,[(0,5.6,F+12,92),(6,1.6,E_,80),(8,1.6,F+12,86),(10,5.6,D,94)]),(1,[(4,1.6,C,80),(6,1.6,D,84),(8,3.4,F+12,92),(12,3.4,D,86)]),(2,[(0,5.6,B_:=71,94),(6,1.6,D,82),(8,1.6,F+12,86),(10,5.6,E_,94)]),(3,[(4,1.6,D,80),(6,1.6,B_,80),(8,6.6,A,92)]),
    (4,[(0,5.6,D,92),(6,1.6,C,80),(8,1.6,D,86),(10,5.6,Bf,92)]),(5,[(4,1.6,A,80),(6,1.6,Bf,84),(8,3.4,D,92),(12,3.4,F+12,92)]),(6,[(0,5.4,E_,98),(6,1.6,D,82),(8,1.6,C,82),(10,5.6,D,94)]),(7,[(0,3.0,Bf,88),(4,3.0,G,86),(8,1.4,C,92),(10,1.4,D,94),(12,1.4,E_,98),(14,1.4,G+12,104)])]
for b,n in BT: mute.seq(BR1+b,n); tpt.seq(BR2+b,n,0,.98); ten.seq(BR2+b,[(a,l,{77:69,76:70 if b>=6 else 69,74:70 if b>=6 else 65 if b not in(2,3) else 71,72:69 if b<4 else 65 if b<6 else 67,71:65,69:65 if b!=5 else 62,70:62 if b<6 else 64,67:64,79:70}[p],v*.9) for a,l,p,v in n])
for b0 in (BR1,BR2):
    for b in range(8):
        c=BRIDGE[b]; g=(ROOT[c]+(12 if ROOT[c]<34 else 0)); bar_.seq(b0+b,[(0,2.4,g,84),(7,.8,g,70),(10,2.0,g+7 if g+7<56 else g-5,76)] if b0==BR2 else [])
        vib.seq(b0+b,[(2,3,CH[c][3],60),(4,3,CH[c][2]+12,54),(12,4,CH[c][1]+12,58)] if b%2 else [(4,4,CH[c][2]+12,58),(10,4,CH[c][3]+0,50)])
# ---- organ solo
SO=[(0,[(2,1,72,92),(3,1,75,88),(4,2.6,77,104),(7,1,75,84),(8,1.4,72,90),(10,1.4,70,84),(11.5,.6,71,70),(12,3.4,72,96)]),(1,[(4,1,69,84),(5,1,72,86),(6,1.4,74,90),(8,1.4,72,86),(10,5.4,69,90)]),
    (2,[(2,1,72,90),(3,1,75,88),(4,2.6,77,104),(7,1,79,92),(8,1.4,80,98),(10,1.4,79,88),(12,1.4,77,92),(14,1.4,75,84)]),(3,[(0,3.4,77,98),(4,1,75,84),(5,1,72,82),(6,1.4,70,86),(8,1,68,84),(9,1,67,78),(10,4.6,65,94)]),
    (4,[(0,1,74,90),(1,1,72,80),(2,1.4,70,86),(4,1.4,74,92),(6,1.4,77,96),(8,2.4,80,104),(11,1,77,84),(12,1.4,74,88),(14,1.4,72,84)]),(5,[(0,2.4,70,92),(3,1,68,82),(4,1.4,65,88),(8,1,68,84),(9,1,70,84),(10,1,72,88),(11,1,74,90),(12,3,72,94)]),
    (6,[(0,.9,[69,72],100),(2,.9,[69,72],84),(3,.9,[69,72],92),(6,.9,[69,72],96),(8,.9,[69,72],84),(9,.9,[69,72],92),(12,2.4,[68,72],100),(15,1,[69,72],90)]),(7,[(0,.9,[69,72],100),(3,.9,[69,72],92),(4,1.4,[70,74],96),(6,1.4,[69,72],90),(8,4.6,[65,69],98)]),
    (8,[(0,1,70,88),(1,1,74,90),(2,1,77,94),(3,1,81,96),(4,2.4,79,102),(7,1,77,84),(8,1,74,86),(9,1,70,82),(10,1.4,72,88),(12,1.4,74,92),(14,1.4,70,84)]),(9,[(0,2.4,72,96),(3,1,74,86),(4,1,76,92),(5,1,79,94),(6,1.4,82,102),(8,1.4,81,96),(10,1.4,79,90),(12,1.4,76,88),(14,1.4,74,84)]),
    (10,[(0,3.4,77,106),(4,1,75,86),(5,1,77,90),(6,1,75,84),(7,1,72,82),(8,1.4,70,86),(10,1,71,76),(11,2.6,72,94)]),(11,[(0,1,72,90),(2,1,74,90),(4,1,75,92),(6,1,76,96),(8,.9,[70,76,79],108),(10,3.6,[70,76,79],112)])]
for b,n in SO: org.seq(SOLO+b,n)
for b in (SOLO+3,SOLO+7,SOLO+11): stab(b,(14 if b!=SOLO+11 else 12),form[b],82 if b!=SOLO+11 else 100,1.0)
guitars()
# ---- the ending, which leads back to the start: everybody hits together, then the drums alone
stab(TAG,0,'F7',106,1.4); stab(TAG,6,'F7',96,1.0); stab(TAG+1,14,'F7',90,1.0); stab(TAG+2,0,'F7',108,1.2); stab(TAG+2,3,'F7',100,1.0); stab(TAG+2,6,'B9',106,1.2); stab(TAG+3,0,'F7',112,7.0,True)
bass.seq(TAG+2,[(0,1.4,12,110),(3,1.2,12,102),(6,1.6,5+12-7,104),(10,1.4,7,90),(12,1.4,9,92),(14,1.4,10,92)],29); bass.seq(TAG+3,[(0,5.0,0,112)],29); org.seq(TAG+3,[(0,6.0,[57,63,69,72],92)]); gtr.seq(TAG+3,[(0,3.0,[63,67,72],92)])
if __name__=='__main__':
    X={n:render(s,n) for n in s.parts}; N=len(X['bass']); t=np.arange(N)/SR
    solo=np.interp((t%s.T)/s.T*72,[0,SOLO-.3,SOLO+.4,SOLO+5.6,SOLO+6.4,BR2-.1,BR2+.8,72],[.25,.25,.9,.6,1,1,.25,.25])
    M={}
    M['bass']=pan(warm(squash(eq(X['bass'],('hp',38),('bell',90,2.0,.9),('bell',300,-2.5,1.0),('bell',900,2.5,.9),('lp',5200)),-20,4,.01,.12),1.2),0,.0)
    M['drums']=squash(eq(X['drums'],('hp',30),('bell',62,2.5,1.0),('bell',380,-3.0,.9),('high',7500,2.0)),-14,3,.012,.09)
    M['perc']=eq(X['perc'],('hp',180),('high',8000,-1.0)); M['guitar']=pan(eq(X['guitar'],('hp',220),('bell',700,-2,1.0),('bell',2600,2.0,.9),('lp',8500)),-.48,.4)
    M['organ']=eq(leslie(warm(X['organ']*1.6,1.6),solo),('hp',130),('bell',1500,1.5,.8),('lp',7000)); M['pads']=eq(leslie(X['pads'],np.full(N,.12)),('hp',240),('lp',3200))
    M['trumpet']=pan(eq(X['trumpet'],('hp',220),('bell',1100,-1.0,1.0),('bell',3200,-1.5,1.0),('lp',9500)),.22,.6); M['tenor']=pan(eq(X['tenor'],('hp',120),('bell',450,-1.5,.9),('bell',2400,1.0,.9),('lp',9000)),-.14,.6); M['bone']=pan(eq(X['bone'],('hp',110),('lp',8000)),.36,.5); M['bari']=pan(eq(X['bari'],('hp',70),('bell',250,-2,1.0),('lp',7000)),-.34,.5)
    M['mute']=pan(eq(X['mute'],('hp',300),('bell',2600,-2.0,1.0),('lp',9000)),.10,.5); M['vibes']=pan(eq(X['vibes'],('hp',300),('lp',7000)),.42,.7)
    LV={'bass':-19.5,'drums':-18.0,'perc':-31.0,'guitar':-27.5,'organ':-24.0,'pads':-33.5,'trumpet':-24.0,'tenor':-22.0,'bone':-27.5,'bari':-28.5,'mute':-23.5,'vibes':-32.0}
    SEND={'bass':.03,'drums':.16,'perc':.22,'guitar':.22,'organ':.20,'pads':.25,'trumpet':.34,'tenor':.30,'bone':.34,'bari':.22,'mute':.42,'vibes':.40}
    mix=np.zeros((N,2),np.float32); wet=np.zeros((N,2),np.float32)
    for n,x in M.items(): # levels are measured while each one plays
        I,_,_=loud(x); g=10**((LV[n]-I)/20); mix+=x*g; wet+=x*g*SEND[n]; print('%-8s %.1f'%(n,I),end='  ')
    print(); mix+=room(wet)*1.0; np.save(TMP+'menu_mix.npy',mix); out=master(loop(mix,s),-17.0); save(out,'/home/claude/class-shooter/audio/music_menu.ogg',4)
    [np.save(TMP+'menu_%s.npy'%n,loop(M[n],s)[::8].astype(np.float16)) for n in M]
