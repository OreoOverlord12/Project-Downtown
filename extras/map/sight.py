"""How far can people see on a map? Works on the hit boxes at eye level, from above, so it takes a second instead of an import.
Used by creekside.py; t_sight.gd in extras/tests asks the finished map the same thing."""
import numpy as np, cv2, math, ctypes, subprocess, os
SRC=r'''
#include <math.h>
// for every place: the longest view and in which direction, how many directions go further than "far", and how much ground can be seen
void look(const unsigned char*m,int w,int h,const float*p,int n,int dirs,float far,float*out){ for(int i=0;i<n;i++){ float x0=p[i*2],y0=p[i*2+1],best=0,way=0,area=0; int over=0; if(m[(int)y0*w+(int)x0]){ out[i*4]=-1; continue; }
 for(int k=0;k<dirs;k++){ float a=6.2831853f*k/dirs,dx=cosf(a),dy=sinf(a),x=x0,y=y0,t=0; while(1){ x+=dx; y+=dy; t+=1; int ix=(int)x,iy=(int)y; if(ix<0||iy<0||ix>=w||iy>=h||m[iy*w+ix]) break; } area+=t*t; if(t>far) over++; if(t>best){best=t;way=a;} }
 out[i*4]=best; out[i*4+1]=way; out[i*4+2]=over; out[i*4+3]=area*3.14159f/dirs; } }
'''
def lib():
    so='/tmp/sight.so'
    if not os.path.exists(so): open('/tmp/sight.c','w').write(SRC); subprocess.run(['gcc','-O3','-march=native','-shared','-fPIC','/tmp/sight.c','-o',so,'-lm'],check=True)
    return ctypes.CDLL(so)
def blockers(s,W2,D2,eye=1.72,S=10):
    """everything that is in the way at that height: walls, fences, cars, closed doors"""
    im=np.zeros((int(2*D2*S),int(2*W2*S)),np.uint8); T=lambda P: np.array([((x+W2)*S*16,(z+D2)*S*16) for x,z in P],np.int32)
    for b in s.solids:
        if b[8]!=1 or b[1]-b[4]>eye or b[1]+b[4]<eye: continue
        cy,sy=math.cos(b[6]),math.sin(b[6]); cv2.fillPoly(im,[T([(b[0]+dx*b[3]*cy+dz*b[5]*math.cos(b[7])*sy,b[2]-dx*b[3]*sy+dz*b[5]*math.cos(b[7])*cy) for dx,dz in((-1,-1),(1,-1),(1,1),(-1,1))])],1,cv2.LINE_8,4)
    for d in s.doors:
        if d['p'][1]<2: e=(math.cos(d['yaw'])*d['w']/2,-math.sin(d['yaw'])*d['w']/2); x,_,z=d['p']; q=T([(x-e[0],z-e[1]),(x+e[0],z+e[1])]); cv2.line(im,tuple(map(int,q[0])),tuple(map(int,q[1])),1,2,cv2.LINE_8,4)
    return im
def report(s,W2,D2,back,out,step=2.0,S=10,dirs=240,far=75.0):
    m=blockers(s,W2,D2,S=S); xs=np.arange(-W2+1,W2,step); zs=np.arange(-D2+1,D2,step); P=np.array([((x+W2)*S,(z+D2)*S) for z in zs for x in xs],np.float32); o=np.zeros((len(P),4),np.float32)
    lib().look(m.ctypes.data_as(ctypes.c_void_p),m.shape[1],m.shape[0],P.ctypes.data_as(ctypes.c_void_p),len(P),dirs,ctypes.c_float(far*S),o.ctypes.data_as(ctypes.c_void_p)); ok=o[:,0]>0; b=o[ok,0]/S; v=o[ok,2]
    print('views: median %.0f m, 90%% %.0f, longest %.0f | places that see over 75 m: %.0f%%, over 100 m: %.0f%%, over 120 m: %.0f%% | directions over 75 m: %.1f of %d | ground in view %.0f m2'%(np.median(b),np.percentile(b,90),b.max(),100*(b>75).mean(),100*(b>100).mean(),100*(b>120).mean(),v.mean(),dirs,o[ok,3].mean()/S/S))
    im=(cv2.resize(back,(m.shape[1],m.shape[0]),interpolation=cv2.INTER_AREA)*.55).astype(np.uint8)
    for (x,y),(d,a,n,_) in zip(P[ok],o[ok]):
        d/=S; c=(80,200,80) if d<60 else ((60,200,230) if d<80 else ((40,130,255) if d<100 else (50,40,255))); cv2.circle(im,(int(x),int(y)),4,c,-1,cv2.LINE_AA)
        if d>105 and (int(x)+int(y))%60<20: cv2.line(im,(int(x),int(y)),(int(x+math.cos(a)*d*S),int(y+math.sin(a)*d*S)),(50,40,255),1,cv2.LINE_AA)
    cv2.putText(im,'longest view: green < 60 m, yellow < 80, orange < 100, red more (some lines: over 105)',(20,40),cv2.FONT_HERSHEY_SIMPLEX,1,(255,255,255),2,cv2.LINE_AA); cv2.imwrite(out,cv2.resize(im,None,fx=.62,fy=.62,interpolation=cv2.INTER_AREA))
