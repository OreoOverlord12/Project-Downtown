"""The same numbers as LogStats and HeatMap, worked out separately from the raw files."""
import json,glob,math,gzip,base64,struct,numpy as np
P=[json.load(open(f)) for f in sorted(glob.glob('/root/.local/share/Project Downtown/logbook/*.json'))]
G=json.load(open('/tmp/stats_gd.json')); mean=lambda a: sum(a)/len(a) if a else None
codes=sorted({p[0] for q in P for p in q['players'] if p[0]})
L=[(q['players'][w][0],c,t,wh) for q in P for w,c,s,t,e,wh,*g in q['lives']]; S=[(q['players'][w][0],c,n) for q in P for w,c,n in q['specials']]
D=[(None if k<0 else q['players'][k][0],kc,q['players'][v][0],vc,cause,how,math.dist(r[:3],r[3:])/10) for q in P for t,k,kc,v,vc,cause,how,*r in q['deaths']]
R=[] # finished matches: who, class played most, won
for q in P:
    if not q['over']: continue
    for i,(code,team,gone) in enumerate(q['players']):
        t={}
        for w,c,s,k,e,wh,*g in q['lives']:
            if w==i: t[c]=t.get(c,0)+k
        if t and not gone: R.append((code,max(t,key=lambda c:t[c]),q['winner']==team))
late=lambda h:h&16; special=lambda c,h: not late(h) and (c in (3,4,7,10) or h&12); gun=lambda c,h: not h&24 and c in (0,1,2,7,9)
def what(c,h): return 5 if late(h) else 3 if special(c,h) else 4 if c in (8,11) else 1 if h&1 else 2 if h&2 else 0 if c in (0,2) else 5
bad=0; n=0
def same(key,want):
    global bad,n
    got=G[key]
    for i,(a,b) in enumerate(zip(got,want)):
        n+=1
        if (a is None)!=(b is None) or (a is not None and abs(a-b)>1e-4*max(1,abs(b))): bad+=1; print('differs',key,i,'game',a,'here',b) if bad<15 else None
for who in (0,1):
    for code in ([''] + codes if who==0 else ['']):
        people=[''] if who else ([code] if code else codes)
        for ag in range(3):
            on=lambda other: ag==0 or (other!='')==(ag==1)
            for c in range(-1,5):
                me=lambda p,cl: p==person and c in (-1,cl); acc={k:[] for k in ('kp','kb','pm','life','pick','head','win','dist','r0','r1','r2','ev','pu')}; w5=[[] for _ in range(6)]; num=0; sp=0
                for person in people:
                    allsp=sum(w for p,cl,t,w in L if p==person); t=sum(t for p,cl,t,w in L if me(p,cl)); s=sum(w for p,cl,t,w in L if me(p,cl))
                    if allsp: acc['pick'].append(s/allsp)
                    if not t and not s: continue
                    num+=1; sp+=s; K=[d for d in D if d[0]==person and c in (-1,d[1])]; X=[d for d in D if d[2]==person and c in (-1,d[3])]
                    for key,f in (('kp',lambda o:o!=''),('kb',lambda o:o=='')):
                        a=sum(f(d[2]) for d in K); b=sum(d[0] is not None and f(d[0]) for d in X)
                        if a+b: acc[key].append(a/max(b,1))
                    KA=[d for d in K if on(d[2])]; al=t/60
                    if al>1: acc['pm'].append(len(KA)*60/al)
                    acc['life'].append(al/max(len(X),1)); g=[d for d in KA if gun(d[4],d[5])]
                    if g: acc['head'].append(sum(d[5]&1 for d in g)/len(g)); acc['dist'].append(sum(d[6] for d in g)/len(g)); [acc['r%d'%i].append(sum(((d[6]>=8)+(d[6]>20))==i for d in g)/len(g)) for i in range(3)]
                    if KA: [w5[i].append(sum(what(d[4],d[5])==i for d in KA)/len(KA)) for i in range(6)]
                    r=[q[2] for q in R if q[0]==person and c in (-1,q[1])]
                    if r: acc['win'].append(sum(r)/len(r))
                    u=sum(k for p,cl,k in S if me(p,cl))
                    if u: acc['ev'].append(al/u); acc['pu'].append(sum(bool(special(d[4],d[5])) for d in KA)/u)
                same('%d|%s|%d|%d'%(who,code,ag,c),[num]+[mean(acc[k]) for k in ('kp','kb','pm','life')]+[sp]+[mean(acc[k]) for k in ('pick','head','win','dist','r0','r1','r2','ev','pu')]+[mean(w) for w in w5])
            for a in range(5):
                for b in range(5): same('d|%d|%s|%d|%d|%d'%(who,code,ag,a,b),[sum(d[0] in people and on(d[2]) and d[1]==a and d[3]==b for d in D),sum(d[2] in people and d[0] is not None and on(d[0]) and d[3]==a and d[1]==b for d in D)])
# heat map of the bots
for who in (0,1):
    for c in range(5):
        for k in range(8):
            r=[0]*8
            for q in P:
                for w,cl,st,t,e,wh,*g in q['lives']:
                    g=g[0] if g else 0
                    if cl==c and (q['players'][w][0]=='')==(who==1) and k in (g&3,4+(g>>2&3)): r[0]+=t; r[1]+=wh
            for kk,kc,v,vc,cause,how,far in D:
                if kc==c and kk is not None and (kk=='')==(who==1) and (gun(cause,how) or cause==12 and not late(how)) and (how>>5&3)+(4 if how&2 else 0)==k:
                    i=v==''; r[2+i]+=1; r[4+i]+=how&1; r[6+i]+=far
            same('g|%d|%d|%d'%(who,c,k),r)
H=np.zeros((2,5,2,120,232))
for q in P:
    raw=np.frombuffer(gzip.decompress(base64.b64decode(q['places'])),np.int32); at=0
    while at<len(raw):
        w,c,m=raw[at:at+3]; at+=3; s=np.cumsum(raw[at:at+m]); t=raw[at+m:at+2*m]; v=raw[at+2*m:at+3*m]; at+=3*m
        if w!=-1: continue
        x=(s&4095)-2048+116; y=((s>>12)&4095)-2048+60; f=s>>24; k=(x>=0)&(x<232)&(y>=0)&(y<120); np.add.at(H[0,c],(f[k],y[k],x[k]),t[k]/60); np.add.at(H[1,c],(f[k],y[k],x[k]),v[k])
fl=lambda y:int(y>=1.75); inside=lambda x,z:-58<=x<58 and -30<=z<30
for c in range(-1,5):
    for f in (0,1):
        cs=range(5) if c<0 else [c]
        for w in (0,1): same('h|%d|%d|%d'%(w,c,f),[H[w,list(cs),f].sum()])
        kl=dt=0
        for q in P:
            for t,k,kc,v,vc,cause,how,x1,y1,z1,x2,y2,z2 in q['deaths']:
                if k>=0 and q['players'][k][0]=='' and kc in cs and (gun(cause,how) or cause==4) and fl(y1/10)==f and inside(x1/10,z1/10): kl+=1
                if q['players'][v][0]=='' and vc in cs and fl(y2/10)==f and inside(x2/10,z2/10): dt+=1
        same('h|2|%d|%d'%(c,f),[kl]); same('h|3|%d|%d'%(c,f),[dt])
yy,xx=np.mgrid[0:120,0:232]; A=H[0,:,0].sum(0)
for i,(x,z) in enumerate(((-20,0),(0,2),(10,-15),(40,1),(-45,0),(22,15))): same('spot|%d'%i,[A[np.hypot(xx/2+.25-58-x,yy/2+.25-30-z)<=2].sum()])
print('compared %d numbers from %d matches: %d differ'%(n,len(P),bad))
