from people import *
SK=(1.0,1.0,1.0)  # skin parts are painted white and tinted in the game
SPECS=dict(jim=(1.84,.15,.05),bob=(1.93,.75,.80),tucker=(1.79,-.05,-.45),james=(1.88,-.25,-.30))
def hairline(eye,hx,front=.062,side=.034,back=-.078):
    def f(c): a=np.abs(np.arctan2(c[:,0]-hx[0],-(c[:,2]-hx[2]-.01)))/np.pi; return eye+np.interp(a,[0,.25,.46,.60,1.0],[front,front-.012,side,-.01,back])
    return f
def hair(per,v,J,eye,col,off=.011,ratio=.35,rough=.004,**k):
    f=F_BODY; dk=dom(FULLW,f); c=v[f].mean(1); f=f[(dk==4)&(c[:,1]>hairline(eye,J[4],**k)(c))]; p,f,w=sub(v,f); n=normals(p,f); r=np.random.default_rng(1); p=p+n*off; p=smooth(p,f,6); P,t=decimate(p,f,ratio); w=np.zeros((len(P),21)); w[:,4]=1; P=P+normals(P,t)*r.normal(0,rough,(len(P),1)); P2,t2,w2,_=rim(P,t,w,.014) if False else (P,t,w,None); per.add(P2,t2,w2,col,0,'white')
def shoes(per,v,J,col,sole,high=.0):
    for s in 'lr':
        p,f,w,bd=cloth(v,lambda c,k:np.isin(k,B('foot_'+s,'toe_'+s))|((k==B('shin_'+s)[0])&(c[:,1]<.135+high)),lambda p,w:.013,8,.014); a=J[B('foot_'+s)[0]]
        p[:,1]=np.maximum(p[:,1]-.012,0); z=a[2]-p[:,2]; low=p[:,1]<.030; p[low,1]=np.where(p[low,1]<.016,0,p[low,1]); n=normals(p,f); p[low]+=np.stack([n[low,0],n[low,1]*0,n[low,2]],1)*.007; C=np.where((p[:,1]<.031)[:,None],sole,col); per.add(p,f,w,C,0,'white')
def pants(per,v,J,col,off=.014,cuff=.05,it=4,loose=.010):
    hy=J[0][1]; p,f,w,bd=cloth(v,lambda c,k:np.isin(k,B('hips','thigh_l','thigh_r','shin_l','shin_r'))&(c[:,1]<hy+.05)&(c[:,1]>cuff+.03),lambda p,w:off+loose*ss(.55,.12,p[:,1]),it,.012); per.add(p,f,w,col,0)
def top(per,v,J,col,kind=1.0,low=.07,sleeve=1.0,off=.018,it=4,pads=0.0,flare=0.0,cuffs=None,neck=.015,puff=.008):
    hy=J[0][1]; ny=J[3][1]
    def keep(c,k):
        s=np.isin(k,B('spine','chest','clav_l','clav_r'))&(c[:,1]<ny+neck+.03)|((k==0)&(c[:,1]>hy-low))|(np.isin(k,B('thigh_l','thigh_r'))&(c[:,1]>hy-low))
        for q in 'lr':
            a,e=J[B('arm_'+q)[0]],J[B('fore_'+q)[0]]; h=J[B('hand_'+q)[0]]; t=((c-a)@(e-a))/((e-a)@(e-a)); s|=(k==B('arm_'+q)[0])&(t<sleeve*2); 
            if sleeve>.5: s|=(k==B('fore_'+q)[0])
        return s
    def of(p,w):
        o=np.full(len(p),off)+puff*(w[:,B('fore_l','fore_r')].sum(1))+flare*ss(hy+.05,hy-low,p[:,1])
        if pads:
            for q in 'lr': a=J[B('arm_'+q)[0]]+np.array([0,.035,0]); o+=pads*np.exp(-((p-a)**2).sum(1)/.0125)
        return o
    p,f,w,bd=cloth(v,keep,of,it,.018); C=np.tile(np.array(col,float),(len(p),1))
    if cuffs is not None:
        m=np.zeros(len(p),bool)
        for q in 'lr': h=J[B('hand_'+q)[0]]; m|=np.linalg.norm(p-h,axis=1)<.085
        m|=p[:,1]<hy-low+.055; C[m]*=cuffs
    per.add(p,f,w,C,kind); return p,f,w
def skin_arm(per,v,J,s,ratio=.35,frm=0.0):
    f=F_BODY; k=dom(FULLW,f); c=v[f].mean(1); a,e=J[B('arm_'+s)[0]],J[B('fore_'+s)[0]]; t=((c-a)@(e-a))/((e-a)@(e-a)); f=f[((k==B('arm_'+s)[0])&(t>frm))|((k==B('fore_'+s)[0])&(FULLW[f].mean(1)[:,B('hand_'+s)[0]]<=.02))]; p,f,w=sub(v,f); P,t=decimate(p,f,ratio); per.add(P,t,reweight(P,p,w),SK,.5,'white')
def make(name):
    H,mu,we=SPECS[name]; ex={'jim':[],'bob':[('head/head-fat-incr',.5)],'tucker':[('head/head-oval',.6)],'james':[('head/head-rectangular',.6)]}[name]; v=body(mu,we,ex); v=pose_hand(v,'R',FIST,TH); v=pose_hand(v,'L',[(56,66,36)]+FIST[1:],TH); v,J=frame(v,H); per=Person(name); per.hands={q:hand_frame(v,J,q) for q in 'LR'}; at=Atlas({'jim':1,'bob':2,'tucker':3,'james':4}[name]); hx=J[4]; hy=J[0][1]; ny=J[3][1]
    P,t,w=head_part(v,.17); per.add(P,t,w,SK,.5,'face'); eyes=eye_parts(per,v,J,None); ey=eyes[0][1]; HC={'jim':(.23,.15,.09),'bob':(.30,.17,.08),'tucker':(.10,.08,.07),'james':(.42,.30,.16)}[name]
    at.face(J,eyes,(HC,.0085 if name=='bob' else .0068),beard={'bob':.0,'james':.28}.get(name,0),hairc=HC); eye_paint(at,{'jim':(.28,.42,.55),'bob':(.36,.24,.13),'tucker':(.30,.20,.12),'james':(.30,.46,.34)}[name])
    for s in 'lr':
        P,t,w=hand_part(v,s,.22); per.add(P,t,w,(.16,.17,.19) if name=='james' else SK,0 if name=='james' else .5,'white')
    import kit; from kit import M; tm=lambda **k:M('plain','ffffff',glow=1.0,**k); rr=np.array
    def ring(b,y,r,h,c,team,z=0.0,sq=1.12,tilt=0): per.rigid(lambda q:q.lathe([(r-.012,-h/2),(r+.006,-h/2),(r+.010,0),(r+.006,h/2),(r-.012,h/2)],(J[3][0],y,J[3][2]+z),tm() if team else M('plain',c),18,squash=(1,sq),pitch=tilt),b)
    if name=='jim':
        top(per,v,J,(1,1,1),1.0,.075,1.0,.019,4,cuffs=.62,puff=.012); pants(per,v,J,(.27,.35,.50),.013); shoes(per,v,J,(.90,.89,.86),(.97,.97,.95)); hair(per,v,J,ey,HC,.009)
        ring('chest',ny+.018,.074,.050,None,True,-.012,1.10,14)
        at.line([(0,hy-.06),(0,ny+.02)],c=.35,w=2); at.line([(.012,hy-.06),(.012,ny+.02)],c=.75); at.line([(-.012,hy-.06),(-.012,ny+.02)],c=.75)
        for x in (-1,1): at.line([(x*.12,hy+.17),(x*.17,hy+.05)],c=.4,w=2); at.line([(x*.075,hy-.075),(x*.14,hy-.115)],c=.55); at.line([(x*.22,ny-.02),(x*.155,ny-.26)],back=True,c=.7)
        at.fill([(-.17,ny-.095),(-.06,ny-.095),(-.06,ny-.155),(-.17,ny-.155)],(1.35,1.32,1.2),0.0); at.text('72',-.115,ny-.127,.05,'anton',(.2,.2,.22))
        def cap(q):
            c=(hx[0],ey+.052,hx[2]-.004); R=.107; q.lathe([(R*.99,-.006),(R*1.0,.018),(R*.95,.050),(R*.78,.079),(R*.48,.097),(R*.12,.104),(0,.105)],c,tm(),20,squash=(.93,1.10)); q.lathe([(0,.1),(.010,.103),(.010,.112),(0,.114)],c,tm(),8); q.box((.20,.012,.012),(c[0],c[1]+.002,c[2]),M('plain','202226'),0) if False else None
            pts=[];m=11
            for i in range(m):
                a=np.linspace(-1.12,1.12,m)[i]
                for r0,dy in ((.98,.004),(1.0+.62*math.cos(a*.86),-.012-.016*abs(math.sin(a)))): pts.append((c[0]+math.sin(a)*R*(.93 if r0<1 else .93+.10)*max(r0,1.0)*(1 if r0<1 else .80),c[1]+dy,c[2]-math.cos(a)*R*1.10*r0))
            n=[(0,1,-.1)]*len(pts); tr=[]
            for i in range(m-1): a=i*2; tr+=[(a,a+1,a+3),(a,a+3,a+2)]
            pp=np.array(pts); tr=np.array(tr); g=np.cross(pp[tr[:,1]]-pp[tr[:,0]],pp[tr[:,2]]-pp[tr[:,0]]); tr=np.where((g[:,1]<0)[:,None],tr[:,::-1],tr); dk=tm(); q.tris(pts,n,[(0,0)]*len(pts),tr,dk); q.tris(pp-np.array([0,.006,0]),[(0,-1,0)]*len(pts),[(0,0)]*len(pts),tr[:,::-1],M('plain','2a2c30'))
        per.rigid(cap,'head')
    if name=='bob':
        top(per,v,J,(1,1,1),1.0,.13,.40,.022,4,pads=.058,flare=.012); pants(per,v,J,(.20,.21,.24),.016,loose=.014); shoes(per,v,J,(.13,.14,.16),(.88,.87,.84)); hair(per,v,J,ey,HC,.007,front=.066); [skin_arm(per,v,J,s,.30,.25) for s in 'lr']
        f=F_BODY; k=dom(FULLW,f); c=v[f].mean(1); a=np.abs(np.arctan2(c[:,0]-hx[0],-(c[:,2]-hx[2]-.01)))/np.pi; keep=(k==4)&(a<.50)&(c[:,1]<ey-.052-.012*np.cos(a*6.28)+.050*ss(.17,.44,a))&(c[:,1]>ey-.150); keep&=~((np.abs(c[:,0]-hx[0])<.031)&(np.abs(c[:,1]-(ey-.068))<.012)); keep&=c[:,2]<hx[2]+.02; keep&=~((np.hypot(c[:,0]-hx[0],0)<.018)&(c[:,1]>ey-.050)); p,f2,w=sub(v,f[keep]); n=normals(p,f2); p=smooth(p+n*.010,f2,3); P,t=decimate(p,f2,.30); w=np.zeros((len(P),21)); w[:,4]=1; per.add(P,t,w,HC,0,'white')
        per.rigid(lambda q:q.lathe([(.100,-.016),(.1035,-.014),(.1045,0),(.1035,.014),(.100,.016)],(hx[0],ey+.062,hx[2]-.006),tm(),22,squash=(.93,1.12),pitch=6),'head')
        for s in 'lr': h,e=J[B('hand_'+s)[0]],J[B('fore_'+s)[0]]; d=e-h; d/=np.linalg.norm(d); per.rigid(lambda q:q.tube([h+d*.045,h+d*.115],.044,M('plain','ececea'),14,False),'fore_'+s)
        for b in (False,True): at.text('52',0,ny-.27 if not b else ny-.24,.27,'anton',(.96,.95,.92),0.0,b)
        for b in (False,True):
            for x in (-1,1): 
                for o in (0,.032): q=J[B('arm_l')[0]]; at.fill([(x*(.285+o*.8),ny-.02-o),(x*(.30+o*.8),ny-.045-o),(x*(.40+o*.8),ny+.10-o),(x*(.385+o*.8),ny+.12-o)],(1.3,1.3,1.27),0.0,b)
        at.line([(x,ny-.055-.05*(1-(x/.10)**2)) for x in np.linspace(-.10,.10,9)],c=.5,w=3)
    if name=='tucker':
        top(per,v,J,(1,1,1),1.0,.095,1.0,.024,5,cuffs=.72,puff=.014,flare=.006); pants(per,v,J,(.19,.20,.23),.015,loose=.006); shoes(per,v,J,(.86,.86,.88),(.95,.35,.20)); hair(per,v,J,ey,HC,.008)
        at.fill([(-.15,hy+.155),(.15,hy+.155),(.19,hy+.005),(-.19,hy+.005)],(.86,.86,.86),1.0); at.line([(-.15,hy+.155),(.15,hy+.155)],c=.45,w=2); [at.line([(x*.15,hy+.155),(x*.19,hy+.005)],c=.45,w=2) for x in (-1,1)]
        # hood: rings from the face opening round to the back of the head, down to the collar
        nu,nv=15,11; Pp=[]; cx,cy,cz=hx[0],ey+.012,hx[2]-.004
        for j in range(nv):
            t=j/(nv-1); 
            for i in range(nu):
                a=(i/(nu-1)-.5)*2; th=a*2.45; op=np.array([math.sin(th)*.108,math.cos(th)*(.152 if math.cos(th)>0 else .128),-.082+.020*abs(a)**2]); bk=np.array([math.sin(th)*.118*(1-t*.35),math.cos(th)*(.150-.030*t) if math.cos(th)>0 else math.cos(th)*(.145),-.082+.215*math.sin(t*math.pi*.5)]); r=math.cos(t*math.pi*.5)**.55 if t<1 else 0; q=np.array([bk[0]*max(r,.0),bk[1]*max(r,.0)+.0+.030*t*(1-t)*4*.3,bk[2]]); q=op*(1-min(1,t*6))+q*min(1,t*6); Pp.append((cx+q[0],cy+q[1],cz+q[2]))
        fq=[(j*nu+i,j*nu+i+1,(j+1)*nu+i+1,(j+1)*nu+i) for j in range(nv-1) for i in range(nu-1)]; Pp=np.array(Pp); fq=np.array(fq); n=normals(Pp,fq); out=((n*(Pp-np.array([cx,cy,cz]))).sum(1)).mean(); fq=fq if out>0 else fq[:,::-1]; n=normals(Pp,fq); w=np.zeros((len(Pp),21)); lowp=ss(cy-.06,cy-.14,Pp[:,1]); w[:,4]=1-lowp*.65; w[:,3]=lowp*.35; w[:,2]=lowp*.30; per.add(Pp,fq,w,(1,1,1),1.0,'white'); per.add(Pp-n*.009,fq[:,::-1],w,(.45,.45,.45),1.0,'white')
        per.rigid(lambda q:[q.tube([(cx+.114*math.sin(a),cy+(.158 if math.cos(a)>0 else .132)*math.cos(a),cz-.084+.020*(a/2.45)**2) for a in np.linspace(-2.45,2.45,25)],.0095,tm(),7),[q.tube([(cx+x*.05,cy-.135,cz-.115),(cx+x*.056,cy-.20,cz-.150),(cx+x*.054,cy-.27,cz-.158)],.0035,M('plain','e9e6de'),5) for x in (-1,1)]],'head') if False else per.rigid(lambda q:q.tube([(cx+.114*math.sin(a),cy+(.158 if math.cos(a)>0 else .132)*math.cos(a),cz-.084+.020*(a/2.45)**2) for a in np.linspace(-2.45,2.45,25)],.0095,tm(),7),'head')
        ring('chest',ny+.012,.086,.060,None,True,-.006,1.12,12)
        def shades(q):
            [q.box((.052,.032,.006),(hx[0]+x*.031,ey+.002,eyes[0][2]-.021),M('plain','0c0d10',gloss=1),.004,yaw=-x*10) for x in (-1,1)]; q.box((.014,.006,.006),(hx[0],ey+.010,eyes[0][2]-.024),M('plain','15161a'),.002); [q.tube([(hx[0]+x*.056,ey+.012,eyes[0][2]-.016),(hx[0]+x*.079,ey+.012,hx[2]-.005)],.003,M('plain','15161a'),5) for x in (-1,1)]
        per.rigid(shades,'head')
    if name=='james':
        top(per,v,J,(1,1,1),1.0,.20,1.0,.023,5,cuffs=None,puff=.010,flare=.022); pants(per,v,J,(.55,.48,.36),.014,loose=.010); shoes(per,v,J,(.36,.25,.17),(.16,.13,.11),.05); hair(per,v,J,ey,HC,.010,back=-.095)
        at.line([(.018,hy-.19),(.018,ny+.02)],c=.4,w=2); [at.line([(x*.06,hy+.04),(x*.19,hy+.04),(x*.19,hy-.10),(x*.06,hy-.10),(x*.06,hy+.04)],c=.5,w=2) for x in (-1,1)]; [at.line([(x*.07,ny-.10),(x*.16,ny-.10),(x*.16,ny-.21),(x*.07,ny-.21),(x*.07,ny-.10)],c=.55,w=2) for x in (-1,1)]; at.line([(-.2,hy+.075),(.2,hy+.075)],c=.5,w=3); at.line([(-.2,hy+.075),(.2,hy+.075)],True,.5,3)
        for i in range(5): at.fill([(.009-.011,hy-.10+i*.13),(.009+.011,hy-.10+i*.13),(.009+.011,hy-.078+i*.13),(.009-.011,hy-.078+i*.13)],(.25,.22,.2),0.0)
        def hat(q): c=(hx[0],ey+.050,hx[2]-.002); cl=M('plain','6f6a52'); q.lathe([(.150,-.034),(.106,-.004),(.104,.006),(.100,.052),(.088,.076),(.045,.084),(0,.085)],c,cl,22,squash=(.95,1.10)); q.lathe([(0,.0),(.104,-.006),(.149,-.037)],c,M('plain','4d4938'),22,squash=(.95,1.10)); q.lathe([(.1060,.002),(.1055,.018)],c,tm(),22,squash=(.95,1.10))
        per.rigid(hat,'head')
        def scarf(q):
            for i,(r,y,rr_) in enumerate(((.080,.018,.024),(.086,-.014,.026))): q.tube([(hx[0]+r*math.cos(a)*1.0,ny+.030+y+.008*math.sin(a*2+i),J[3][2]-.012+r*1.12*math.sin(a)) for a in np.linspace(0,6.283,23)],rr_,M('plain',['39424a','414b54'][i]),8,False)
            q.box((.075,.20,.022),(hx[0]+.045,ny-.085,J[2][2]-.150 if False else J[3][2]-.150),M('plain','39424a'),.010,roll=6,pitch=6)
        per.rigid(scarf,'chest')
        def pack(q):
            z=J[2][2]+.205; m=M('plain','5a5040'); q.box((.29,.38,.15),(hx[0],ny-.23,z),m,.045); q.box((.24,.17,.07),(hx[0],ny-.30,z+.095),M('plain','4d4536'),.028); q.box((.30,.10,.165),(hx[0],ny-.055,z),M('plain','4d4536'),.035); [q.box((.022,.05,.008),(hx[0]+x*.07,ny-.115,z+.083),M('plain','26221c'),.002) for x in (-1,1)]; q.tube([(hx[0]-.16,ny-.43,z),(hx[0]+.16,ny-.43,z)],.050,M('plain','6d7560'),12)
            [q.tube([(hx[0]+x*.10,ny-.02,z-.06),(hx[0]+x*.115,ny+.045,J[2][2]+.02),(hx[0]+x*.118,ny+.005,J[2][2]-.115),(hx[0]+x*.125,ny-.16,J[2][2]-.150),(hx[0]+x*.150,ny-.30,J[2][2]-.06),(hx[0]+x*.13,ny-.38,z-.05)],.013,M('plain','3a3428'),6) for x in (-1,1)]
        per.rigid(pack,'chest')
    return per.finish(J,at.img())
def arms(name):
    """the same sleeves and hands again, finer, for the first person view"""
    H,mu,we=SPECS[name]; v=body(mu,we,[]); v=pose_hand(v,'R',FIST,TH); v=pose_hand(v,'L',[(56,66,36)]+FIST[1:],TH); v,J=frame(v,H); per=Person('arms_'+name); per.hands={q:hand_frame(v,J,q) for q in 'LR'}; at=Atlas({'jim':1,'bob':2,'tucker':3,'james':4}[name])
    glove=(.16,.17,.19)
    for s in 'lr':
        P,t,w=hand_part(v,s,1.0); per.add(P,t,w,glove if name=='james' else SK,0 if name=='james' else .5,'white'); a,e,h=J[B('arm_'+s)[0]],J[B('fore_'+s)[0]],J[B('hand_'+s)[0]]
        if name=='bob':
            skin_arm(per,v,J,s,1.0,.25); d=(e-h)/np.linalg.norm(e-h); per.rigid(lambda q:q.lathe([(.040,0),(.0465,.004),(.0475,.012),(.0475,.058),(.0465,.066),(.040,.070)],(0,0,0),__import__('kit').M('plain','ececea'),24),'fore_'+s); q=per.parts[-1]; Y=d; X=np.cross(Y,[0,0,1.]); X/=np.linalg.norm(X); Z=np.cross(X,Y); R=np.stack([X,Y,Z],1); q['p']=q['p']@R.T+h+d*.040; q['n']=q['n']@R.T; continue
        off,puff,cuffs={'jim':(.019,.012,.62),'tucker':(.024,.014,.72),'james':(.023,.010,None)}[name]
        p,f,w,bd=cloth(v,lambda c,k:(k==B('fore_'+s)[0])|((k==B('arm_'+s)[0])),lambda p,w:off+puff*w[:,B('fore_l','fore_r')].sum(1),4,.018); C=np.ones((len(p),3))
        if cuffs: C[np.linalg.norm(p-h,axis=1)<.085]*=cuffs
        per.add(p,f,w,C,1.0)
    return per.finish(J,at.img())
if __name__=='__main__':
    for n in (sys.argv[1:] or ['jim','bob','tucker','james']): make(n); arms(n)
