"""Floor pictures for the heat map: a toned down photo from straight above, with walls and windows drawn on top.
   Needs /tmp/plan/raw_1.5.png and raw_5.0.png from tools/plan_shot.gd (32 pixels per meter, x -60..60, z -32..32)."""
import numpy as np, cv2, json, math, sys
S=18; X0,Z0,W,H=-58.0,-30.0,116.0,60.0; UP=4            # pixels per meter; the part of the map; supersampling for lines
sol=np.fromfile('/home/claude/art/out/city.solids',np.float32).reshape(-1,10); meta=json.load(open('/home/claude/art/out/city.json')); panes=np.array(meta['panes'],float)
size=(int(W*S),int(H*S)); px=lambda x,z: (np.stack([(np.asarray(x)-X0)*S*UP,(np.asarray(z)-Z0)*S*UP],-1)).round().astype(np.int32)
def corners(cx,cz,hx,hz,yaw):
    c,s=math.cos(yaw),math.sin(yaw); return [(cx+a*hx*c+b*hz*s, cz-a*hx*s+b*hz*c) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))]
def mask(polys):
    m=np.zeros((size[1]*UP,size[0]*UP),np.uint8)
    for p in polys: q=np.array(p); cv2.fillPoly(m,[px(q[:,0],q[:,1])],255)
    return cv2.resize(m,size,interpolation=cv2.INTER_AREA).astype(np.float32)/255
def floor(cut,bottom,out,rooms=None):
    raw=cv2.imread('/tmp/plan/raw_%s.png'%cut).astype(np.float32)/255; k=32
    a=raw[round((Z0+32)*k):round((Z0+H+32)*k),round((X0+60)*k):round((X0+W+60)*k)]; a=cv2.resize(a,size,interpolation=cv2.INTER_AREA)
    c=float(cut); walls=[]; blocks=[]
    for cx,cy,cz,hx,hy,hz,yaw,pitch,layer,surf in sol:
        if int(layer)!=1 or abs(pitch)>.01 or not (cy-hy<c<cy+hy) or cy+hy<bottom+2.15: continue
        big=min(hx,hz)>1.5
        if not big and (min(hx,hz)>.19 or max(hx,hz)<.2 or cy+hy<bottom+2.45): continue               # fridges, shelves, posts
        (blocks if big else walls).append(corners(cx,cz,hx,hz,yaw))
    glass=[corners(p[0],p[2],p[4]/2,.05,p[3]) for p in panes if p[1]-p[5]/2<c+.9 and p[1]+p[5]/2>c-.3 and bottom<p[1]<bottom+3.2]
    gray=a.mean(2,keepdims=True); a=gray+(a-gray)*.42; a=np.clip(a,0,1)**1.12*.50                       # calmer and darker
    a=a*.92+np.array([.115,.085,.066],np.float32)*.30                                                  # a hint of the menu's dark blue (BGR)
    if rooms is not None:
        r=cv2.GaussianBlur(mask(rooms),(0,0),1.2)[...,None]; a=a*(.36+.64*r)+np.array([.092,.070,.055],np.float32)*(1-r)*.55; w=mask(walls)[...,None]*(.30+.70*r)
    else: w=mask(walls)[...,None]
    b=mask(blocks)[...,None]; a=a*(1-b)+np.array([.150,.118,.095],np.float32)*b
    g=mask(glass)[...,None]*(1-w); a=a*(1-g*.8)+np.array([.86,.72,.55],np.float32)*g*.8
    a=a*(1-w)+np.array([.86,.82,.78],np.float32)*w
    cv2.imwrite(out,np.clip(a*255+.5,0,255).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,90]); print(out,size,'walls',len(walls),'blocks',len(blocks),'windows',len(glass))
rect=lambda x0,z0,x1,z1: [(x0,z0),(x1,z0),(x1,z1),(x0,z1)]
floor('1.5',0.0,'/home/claude/class-shooter/maps/city/floor_0.webp')
floor('5.0',3.3,'/home/claude/class-shooter/maps/city/floor_1.webp',[rect(-28.1,-23.1,-15.9,-7.4),rect(15.9,7.4,28.1,23.1),rect(-27.4,-24.6,-21.0,-23),rect(21.0,23,27.4,24.6),
    rect(-55.1,-3.2,-41.9,8.1),rect(41.9,-8.1,55.1,3.2),rect(-41.9,-3.3,-39.3,3.7),rect(39.3,-3.7,41.9,3.3)])   # the two shops with their outside stairs, the two middle houses with their balconies
