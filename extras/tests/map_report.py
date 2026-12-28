"""Pictures and numbers from t_mapbots.gd:  map_report.py /tmp/mb.json [picture of the map from above] [out.png] [half width, half depth, margin]
The picture for Creekside: python3 creekside.py plan  ->  /tmp/creekside.png"""
import sys,json,numpy as np,cv2,math,collections
D=json.load(open(sys.argv[1])); out=sys.argv[3] if len(sys.argv)>3 else '/tmp/report.png'; W,H,M=map(float,sys.argv[4:7]) if len(sys.argv)>6 else (120,75,3)
F=np.array(D['fights'],float).reshape(-1,12); S=np.array(D['spawns'],float).reshape(-1,5); K=np.array(D['walks'],float).reshape(-1,5); mins=D['secs']/60; n=D['size']
print(D['map'],f'{n}v{n}',f'{mins:.0f} min | deaths/min {len(F)/mins:.1f}, per person {len(F)/mins/2/n:.2f} | restarts {len(D["stuck"])} | matches (minutes, red, blue)',[[round(a,1),b,c] for a,b,c in D['matches']])
k=F[(F[:,10]>=0)&((np.abs(F[:,2]-F[:,5])+np.abs(F[:,4]-F[:,7]))>.01)]; d=np.hypot(k[:,2]-k[:,5],k[:,4]-k[:,7]); print('kill distance: median %.0f m, 90%% %.0f m, over 60 m %.0f%%'%(np.median(d),np.percentile(d,90),100*(d>60).mean()))
print('died within 3 s of spawning %.1f%%, 6 s %.1f%% | life: median %.0f s'%(100*(F[:,9]<180).mean(),100*(F[:,9]<360).mean(),np.median(F[:,9])/60))
s=S[S[:,4]>0]; print('first enemy in sight after: median %.0f s, 10%% %.0f s, 90%% %.0f s, never %.0f%%'%(np.median(s[:,4])/60,np.percentile(s[:,4],10)/60,np.percentile(s[:,4],90)/60,100*(S[:,4]==0).mean()))
for t,nm in ((0,'red'),(1,'blue')):
    q=S[S[:,1]==t]; c=collections.Counter((round(x/14)*14,round(z/14)*14) for x,z in q[:,2:4]); print(nm,'kills',int((F[:,1]==1-t).sum()),'spawn houses',{str(k_):v for k_,v in c.most_common(6)},'deaths upstairs %.0f%%'%(100*(F[F[:,1]==t][:,3]>2.5).mean()),'in the creek %.0f%%'%(100*(F[F[:,1]==t][:,3]<-.6).mean()))
print('time spent: upstairs %.0f%%, creek %.0f%%'%(100*(K[:,2]>2.5).mean(),100*(K[:,2]<-.6).mean()))
for q in D['stuck'][:20]: print('  stuck at',q[2:5],'team',q[1],'copy' if q[5] else '')
print('server: avg %d median %d p99 %d p99.9 %d max %d us'%(D['avg'],D['median'],D['p99'],D['p999'],D['max']))
bg=cv2.imread(sys.argv[2]) if len(sys.argv)>2 else np.full((int((2*H+2*M)*10),int((2*W+2*M)*10),3),90,np.uint8); h,w=bg.shape[:2]; sc=w/(2*W+2*M); P=lambda x,z:(int((x+W+M)*sc),int((z+H+M)*sc)); base=(bg*.55).astype(np.uint8)
def heat(xz,sig,color,gain):
    g=np.zeros((h,w),np.float32); np.add.at(g,(np.clip(((xz[:,1]+H+M)*sc).astype(int),0,h-1),np.clip(((xz[:,0]+W+M)*sc).astype(int),0,w-1)),1.0); g=cv2.GaussianBlur(g,(0,0),sig*sc); g=np.clip(g/max(np.percentile(g[g>0],99),1e-9)*gain,0,1)[...,None]; return g*np.array(color,np.float32)
a=np.clip(base+heat(K[K[:,0]==0][:,[1,3]],1.0,(60,60,255),.9)+heat(K[K[:,0]==1][:,[1,3]],1.0,(255,120,30),.9),0,255).astype(np.uint8); cv2.putText(a,'where they walk (red, blue)',(20,40),cv2.FONT_HERSHEY_SIMPLEX,1,(255,255,255),2,cv2.LINE_AA)
b=base.copy()
for r in k:
    dd=math.hypot(r[2]-r[5],r[4]-r[7]); c=(40,220,255) if dd<30 else ((40,140,255) if dd<60 else (60,40,255)); cv2.line(b,P(r[5],r[7]),P(r[2],r[4]),c,1,cv2.LINE_AA)
for r in F: cv2.circle(b,P(r[2],r[4]),4,(80,80,255) if r[1]==0 else (255,140,60),-1,cv2.LINE_AA)
cv2.putText(b,'kills: line from the shooter, dot = who died. Red lines are over 60 m',(20,40),cv2.FONT_HERSHEY_SIMPLEX,1,(255,255,255),2,cv2.LINE_AA)
c=np.concatenate([a,b],0); cv2.imwrite(out,cv2.resize(c,None,fx=1500/c.shape[1],fy=1500/c.shape[1],interpolation=cv2.INTER_AREA))
