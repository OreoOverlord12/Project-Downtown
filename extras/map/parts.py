"""Walls with openings, windows, shopfronts, stairs, roofs. Used by every building."""
from kit import *
CLIP=4; BUSH=128   # 128 is a soft spot: the inside of a bush
def around(x0,x1,H,holes):
    """cuts a wall with holes (left, bottom, right, top) into as few solid boxes as possible; holes may sit above each other"""
    xs=sorted({x0,x1,*[min(max(q,x0),x1) for r in holes for q in (r[0],r[2])]}); out=[]; live={}
    for a,b in zip(xs[:-1],xs[1:]):
        if b-a<1e-4: continue
        m=(a+b)/2; y=0; seg=[]
        for lo,hi in sorted((r[1],r[3]) for r in holes if r[0]<m<r[2]):
            if lo-y>.01: seg.append((y,lo))
            y=max(y,hi)
        if H-y>.01: seg.append((y,H))
        now={}
        for q in seg:
            if q in live: live[q][1]=b; now[q]=live[q]
            else: now[q]=[a,b,*q]; out.append(now[q])
        live=now
    return out
def wall(s,a,b,y0,y1,t,out,inn,ops=(),surf='concrete',ext=None,inx=None,trim=None,trim_in=None,density=None,capm=None,base=None,base_in=None,inner=None,sx=None):
    """a->b with the outside on the left (walk around a building clockwise seen from above).
    ops: dicts with at (middle, distance from a), w, y (bottom above y0), h, kind.
    out/inn: a material, None, or a list of (from,to,material) along the wall. sx: how far its hit box goes past both ends, if not as far as the outside."""
    ax,az=a; bx,bz=b; L=math.hypot(bx-ax,bz-az); e=np.array([(bx-ax)/L,0,(bz-az)/L]); n=np.cross([0,1,0],e); up=np.array([0,1.,0]); H=y1-y0; ext=(t/2,t/2) if ext is None else ext; inx=(-t/2,-t/2) if inx is None else inx
    O=np.array([ax,0,az]); R=[(o['at']-o['w']/2,o.get('y',0),o['at']+o['w']/2,o.get('y',0)+o['h']) for o in ops]
    seg=lambda m,x0,x1:[(x0,x1,m)] if not isinstance(m,list) else m
    chart=None
    if out is not None:
        for x0,x1,m in seg(out,-ext[0],L+ext[1]):
            if m is None: continue
            c=s.face(O+e*x1+n*t/2+up*y0,-e,up,x1-x0,H,m,[(x1-r[2],r[1],x1-r[0],r[3]) for r in R],density,(-x1,y0)); chart=chart or c
    if inn is not None:
        for x0,x1,m in seg(inn,-inx[0],L+inx[1]):
            if m is None: continue
            with s.into(inner or s.chunk): s.face(O+e*x0-n*t/2+up*y0,e,up,x1-x0,H,m,[(r[0]-x0,r[1],r[2]-x0,r[3]) for r in R],density,(x0,y0))
    yaw=math.degrees(math.atan2(-e[2],e[0])); mid=lambda x,y: tuple(O+e*x+up*(y0+y))
    # solid parts
    for x0,x1,h0,h1 in around(-(sx or ext)[0],L+(sx or ext)[1],H,R): s.solid(mid((x0+x1)/2,(h0+h1)/2),(x1-x0,h1-h0,t),yaw,surf=surf)
    if capm is not None: s.face(O-e*ext[0]+n*(-t/2)+up*y1,e,n,L+ext[0]+ext[1],t,capm)
    tr=trim or M('paint','f3efe6'); ti=trim_in or tr
    for o,r in zip(ops,R):
        with s.at(*mid(o['at'],r[1]),yaw=yaw+180): opening(s,o,t,tr,ti,inner)   # local +z points outside
    for bm,sg,on in ((base_in,-1,inn),(base,1,out)):  # skirting
        if bm is None or on is None: continue
        h,d,m=bm; x=0; cuts=sorted([(r[0]-.08,r[2]+.08) for r in R if r[1]<.05])+[(L,L)]
        for c0,c1 in cuts:
            with s.into((inner if sg<0 else None) or s.chunk):
              if c0-x>.05: s.box((c0-x,h,d),tuple(O+e*(x+c0)/2+up*(y0+h/2)+n*sg*(t/2+d/2)),m,.006,yaw)
            x=max(x,c1)
    return chart
def opening(s,o,t,tr,ti,inner=None):
    w,h=o['w'],o['h']; k=o.get('kind','door'); z=t/2; q=o.get('trim',True)
    if s.solid_on: s.openings.append([*map(float,s.tp((0,h/2,0))),s.yaw(),w,h,['window','shop','door','open','hatch'].index(k),o.get('team',-1) if o.get('team') is not None else -1])
    # lite (and plain): no sides that nobody ever sees, soft edges only where they catch the eye, and what's inside goes with the rooms. A third of the triangles
    jm=o.get('jamb',tr); lite=bool(o.get('lite')) or s.plain; e=lambda b,keep=False: b if keep or not lite else 0; seen=lambda q,full=False: 'xXyYzZ' if full or not lite else q; room=(inner if lite and inner else None) or s.chunk
    # the inside of the hole
    s.quad([(-w/2,0,-z),(-w/2,0,z),(-w/2,h,z),(-w/2,h,-z)][::-1],jm); s.quad([(w/2,0,z),(w/2,0,-z),(w/2,h,-z),(w/2,h,z)][::-1],jm); s.quad([(-w/2,h,z),(-w/2,h,-z),(w/2,h,-z),(w/2,h,z)],jm)
    if o.get('y',0)>0: s.quad([(-w/2,0,-z),(-w/2,0,z),(w/2,0,z),(w/2,0,-z)],jm)
    if q:
        f=o.get('fw',.09)
        for sg,m in ((1,tr),(-1,ti)):
            if m is None: continue
            zz=sg*(z+.018); F='Z' if sg>0 else 'z'; best=sg>0 and not s.plain and not lite
            with s.into(room if sg<0 else s.chunk):
                for x in (-w/2-f/2,w/2+f/2): s.box((f,h+f*(1 if k!='window' else 1),.04),(x,(h+f)/2 if k!='window' else h/2+f/2,zz),m,e(.008),faces=seen('xX'+F))
                s.box((w+f*2+.04,f+.02,.055),(0,h+f/2,zz),m,e(.008,best),faces=seen('xXyY'+F,best))
                if k=='window' : s.box((w+f*2+.08,.05,.14 if sg>0 else .12),(0,-.025,sg*(z+.05)),m,e(.01,best),faces=seen('xXyY'+F,best))
    if k=='window':
        fm=o.get('frame',tr); b=.055; nx=o.get('nx',2); ny=o.get('ny',2); d=.05
        s.box((w,b,d),(0,b/2,0),fm,e(.006),faces=seen('YzZ')); s.box((w,b,d),(0,h-b/2,0),fm,e(.006),faces=seen('yzZ')); [s.box((b,h-2*b,d),(x,h/2,0),fm,e(.006),faces=seen(('X' if x<0 else 'x')+'zZ')) for x in (-w/2+b/2,w/2-b/2)]
        if o.get('what')=='gone': __import__('war').shards(s,w,h,int(abs(s.tp((0,0,0))[0]*7+w*31))%999)
        else: s.pane((0,h/2,0),w,h,nx,ny,0,fm)   # the glass and the thin bars break away together
        cu=o.get('curtain')
        if cu:
          with s.into(room):
            for sg in (-1,1): curtain(s,sg*(w/2-.02),h+.10,-z-.09,w*o.get('cw',.26),h+.12+o.get('drop',0),M('fabric',cu),sg)
            s.tube([(-w/2-.2,h+.11,-z-.09),(w/2+.2,h+.11,-z-.09)],.012,M('metal','6b5a45'),6)
        if o.get('blinds'):
          with s.into(room):
            n=int((h-.1)*o['blinds']/.055); [s.box((w-.1,.004,.045),(0,h-.07-i*.055,-.055),M('plain','e9e4d8'),0,pitch=28) for i in range(n)]
    elif k=='shop':  # big shop window with a low panel under it
        fm=o.get('frame',M('metal','3a3f45')); b=.06; n=o.get('nx',3); lo=o.get('low',.45); top=o.get('top',.55)
        if lo>0: s.box((w,lo,.12),(0,lo/2,0),o.get('panel',fm),.01); s.solid((0,lo/2,0),(w,lo,.12),surf='wood')
        for y in ([lo+b/2] if lo>0 else [b/2])+[h-b/2]+([h-top] if top>0 else []): s.box((w,b,.09),(0,y,0),fm,.008)
        for i in range(n+1): s.box((b,h-lo,.09),(-w/2+b/2+(w-b)*i/n,(h+lo)/2,0),fm,.008)
        for i in range(1,n): s.solid((-w/2+b/2+(w-b)*i/n,(h+lo)/2,0),(b,h-lo,.09),surf='metal')
        if top>0: s.solid((0,h-top,0),(w,b,.09),surf='metal')
        for i in range(n):  # one pane between every two bars, and a low one above
            pw=(w-b)/n; px=-w/2+b/2+pw*(i+.5); s.pane((px,(lo+h-top)/2,0),pw,h-top-lo,1,1,1); top>0 and s.pane((px,h-top/2,0),pw,top,1,1,2)
    elif k=='door':
        dh=o.get('dh',h); s.door(0,0,w-.02,dh-.01,style=o.get('style','wood'),double=o.get('double',False),color=o.get('color','8a5a3a'),out=o['team'] if o.get('team') is not None else -1,right=o.get('right',False))
        if h-dh>.05: s.box((w,.06,.07),(0,dh+.03,0),o.get('frame',tr),.006); s.solid((0,dh+.03,0),(w,.06,.07),surf='metal'); s.pane((0,(h+dh)/2+.03,0),w,h-dh-.06,1,1,2)
        s.box((w,.012,t+.04),(0,.004,0),M('metal','9a958a'),.003)
    elif k=='hatch':  # serving window
        s.box((w+.1,.05,t+.45),(0,.0,.05),o.get('shelf',M('metal','c9cdd0')),.01,solid='metal')
    if o.get('team') is not None: s.solid((0,h/2,0),(w,h,.3),layer=[8,16][o['team']])
def curtain(s,x,y,z,w,h,mat,sg):
    n=14; P=[];N=[];UV=[];TR=[]
    for i in range(n+1):
        u=i/n; xx=x-sg*u*w; zz=z+math.sin(u*math.pi*7)*.035; dx=-sg*w; dz=math.cos(u*math.pi*7)*math.pi*7*.035; nn=np.array([-dz,0,dx]); nn/=np.linalg.norm(nn); nn*=1 if nn[2]<0 else -1
        for v in (0,1): P.append((xx,y-h*v,zz+v*.01)); N.append(nn); UV.append((u*w/mat.m*1.6,v*h/mat.m))
    for i in range(n): b=i*2; TR+=[(b,b+1,b+3),(b,b+3,b+2)]
    P=np.array(P); N=np.array(N); t=np.array(TR); g=np.cross(P[t[:,1]]-P[t[:,0]],P[t[:,2]]-P[t[:,0]]); f=(g*N[t[:,0]]).sum(1)<0; t[f]=t[f][:,::-1]
    s.tris(P,N,UV,t,mat); s.tris(P,-N,UV,t[:,::-1],mat)
def stairs(s,x,y,z,w,rise,run,yaw,mat,riser=None,n=None,rail=None,solid='wood',open_side=(),wall_side=(),soft=True):
    """goes up along local -z starting at (x,y,z). wall_side: sides (-1, 1) right next to a wall, where nobody can fall off"""
    n=n or max(2,round(rise/.182)); h=rise/n; d=run/(n-1) if n>1 else run; riser=riser or mat
    with s.at(x,y,z,yaw):
        for i in range(n-1):
            s.box((w,.045,d+.03),(0,h*(i+1)-.0225,-d*(i+.5)+.0),mat,.008 if soft else 0); s.quad([(-w/2,h*i,-d*i),(w/2,h*i,-d*i),(w/2,h*(i+1)-.04,-d*i),(-w/2,h*(i+1)-.04,-d*i)],riser); s.quad([(w/2,h*i,-d*i-.012),(-w/2,h*i,-d*i-.012),(-w/2,h*(i+1)-.04,-d*i-.012),(w/2,h*(i+1)-.04,-d*i-.012)],riser)
        s.quad([(-w/2,h*(n-1),-run),(w/2,h*(n-1),-run),(w/2,rise-.04,-run),(-w/2,rise-.04,-run)],riser); s.quad([(w/2,h*(n-1),-run-.012),(-w/2,h*(n-1),-run-.012),(-w/2,rise-.04,-run-.012),(w/2,rise-.04,-run-.012)],riser)
        for sg in (-1,1):
            q=[(0,0)]+[p for i in range(n-1) for p in ((-d*i,h*(i+1)-.04),(-d*(i+1),h*(i+1)-.04))]+[(-run,rise-.3),(-.3,0)]
            pts=[(-a,b) for a,b in q]; s.poly(pts[::-1],.03,riser,(sg*(w/2+.0),0,0),yaw=90)
        # one smooth slope to walk on
        L=math.hypot(rise,run+d*.0); an=math.atan2(rise,run); th=.3; c=np.array([0,rise/2,-run/2])-np.array([0,math.cos(an),math.sin(an)])*th/2+np.array([0,.02,0]); s.solid(tuple(c),(w,th,L+.12),pitch=math.degrees(an),surf=solid)
        if rail is not None:
            for sg in rail[1]:
                xx=sg*(w/2-.04); s.tube([(xx,.92,.05),(xx,rise+.92,-run)],.024,rail[0],8)
                for i in range(0,n,2): s.box((.022,.92,.022),(xx,h*(i+.5)+.44,-d*i),rail[0],.004 if soft else 0,faces='xXyYzZ' if soft else 'xXzZ')
                # people can't walk off the side; bullets go through between the bars
                if sg in wall_side: continue
                for i in range(0,n-1,2): j=min(i+2,n-1); s.solid((sg*(w/2+.03),(h*i-.15+h*j+.92)/2,-d*(i+j)/2),(.06,h*(j-i)+1.07,d*(j-i)),layer=CLIP)
                if s.solid_on: s.rails.append(['stairs',*map(float,s.tp((0,0,0))),*map(float,s.tp((0,rise,-run))),float(w),float(sg)])
def rail(s,pts,y,mat,h=1.0,gap=.13,solid=True,post=.03,soft=True):
    """railing along points (x,z)"""
    for (ax,az),(bx,bz) in zip(pts[:-1],pts[1:]):
        L=math.hypot(bx-ax,bz-az); yaw=math.degrees(math.atan2(-(bz-az),bx-ax))
        with s.at((ax+bx)/2,y,(az+bz)/2,yaw):
            s.box((L,.05,.05),(0,h-.025,0),mat,.01); s.box((L,.035,.035),(0,.10,0),mat,.006 if soft else 0); n=max(1,int(L/gap)); [s.box((.016,h-.15,.016),(-L/2+L*(i+.5)/n,h/2+.02,0),mat,0,faces='xXzZ') for i in range(n)]
            [s.box((post*1.6,h,post*1.6),(q,h/2,0),mat,.006 if soft else 0) for q in (-L/2,L/2)]
            if solid:
                s.solid((0,h/2,0),(L,h,.06),layer=CLIP)
                if s.solid_on: s.rails.append(['rail',*map(float,s.tp((-L/2,0,0))),*map(float,s.tp((L/2,0,0))),float(h),0.0])
def awning(s,x,y,z,w,d,h,c1,c2,yaw=0,n=None):
    """striped cloth roof over a window, sticking out along +z"""
    n=n or max(2,int(w/.45)); 
    with s.at(x,y,z,yaw):
        for i in range(n):
            x0=-w/2+w*i/n; x1=x0+w/n; m=M('fabric',c1 if i%2==0 else c2); s.quad([(x0,-h,d),(x1,-h,d),(x1,0,0),(x0,0,0)],m); s.quad([(x1,-h,d),(x0,-h,d),(x0,0,0),(x1,0,0)],M('fabric',c1 if i%2==0 else c2,glow=.16)); s.quad([(x0,-h-.22,d+.01),(x1,-h-.22,d+.01),(x1,-h,d+.01),(x0,-h,d+.01)],m,two=True)
        for sg in (-1,1): m=M('fabric',c1); s.tris([(sg*w/2,0,0),(sg*w/2,-h,0),(sg*w/2,-h,d)],[(sg,0,0)]*3,[(0,0),(0,1),(1,1)],[(0,2,1) if sg>0 else (0,1,2)],m); s.tris([(sg*w/2,0,0),(sg*w/2,-h,0),(sg*w/2,-h,d)],[(-sg,0,0)]*3,[(0,0),(0,1),(1,1)],[(0,1,2) if sg>0 else (0,2,1)],m); s.tube([(sg*(w/2-.03),-h,.02),(sg*(w/2-.03),-h,d)],.012,M('metal','55585c'),6)
        s.tube([(-w/2,-h,d),(w/2,-h,d)],.014,M('metal','55585c'),6)
_glyph={}
def letters(s,text,font,size,depth,mat,side,c=(0,0,0),yaw=0,glow=0.0,track=0.0,mount=None):
    """real raised letters, centered on c, facing +z"""
    import bpy
    k=(text,font,size,depth,track)
    if k not in _glyph:
        cu=bpy.data.curves.new('t','FONT'); cu.body=text; cu.font=bpy.data.fonts.load('/home/claude/art/fonts/'+font+'.ttf',check_existing=True); cu.size=size; cu.extrude=depth/2; cu.bevel_depth=min(.008,size*.012); cu.bevel_resolution=0; cu.resolution_u=4; cu.align_x='CENTER'; cu.align_y='CENTER'; cu.space_character=1+track
        ob=bpy.data.objects.new('t',cu); bpy.context.scene.collection.objects.link(ob); me=bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); me.calc_loop_triangles()
        co=np.array([v.co[:] for v in me.vertices]); T=np.array([t.vertices[:] for t in me.loop_triangles]); nn=np.array([t.normal[:] for t in me.loop_triangles]); bpy.data.objects.remove(ob); _glyph[k]=(co,T,nn)
    co,T,nn=_glyph[k]; R=rot(math.radians(yaw)); C=np.asarray(c,float); front=nn[:,2]>.7; ok=nn[:,2]>-.7
    for sel,m in ((front&ok,mat),(~front&ok,side)):
        t=T[sel]; P=co[t.reshape(-1)]; N=np.repeat(nn[sel],3,0); s.tris(P@R.T+C,N@R.T,P[:,:2]/m.m,np.arange(len(P)).reshape(-1,3),m.but(glow=glow) if m is mat and glow else m)
    return co[:,0].max()-co[:,0].min()
def flat_roof(s,x0,z0,x1,z1,y,mat,wallm,capm,par=.9,t=.24,density=5):
    """roof with a low wall around it"""
    s.floor(x0+t/2,z0+t/2,x1-t/2,z1-t/2,y,mat,density=density); s.solid(((x0+x1)/2,y-.15,(z0+z1)/2),(x1-x0,.3,z1-z0))
    if par:
        for a,b in (((x0,z0),(x1,z0)),((x1,z0),(x1,z1)),((x1,z1),(x0,z1)),((x0,z1),(x0,z0))): wall(s,a,b,y-.0,y+par,t,None,wallm,ext=(t/2,t/2),density=density)
        o=.05; tt=t+o*2
        for (cx,cz,w,d) in (((x0+x1)/2,z0,x1-x0+tt,tt),((x0+x1)/2,z1,x1-x0+tt,tt),(x0,(z0+z1)/2,tt,z1-z0-tt),(x1,(z0+z1)/2,tt,z1-z0-tt)): s.box((w,.09,d),(cx,y+par+.045,cz),capm,.015)
def cornice(s,a,b,y,mat,prof=((.10,.10),(.18,.06),(.26,.08))):
    """stepped trim along the top of a front; a->b with the outside on the left"""
    ax,az=a; bx,bz=b; L=math.hypot(bx-ax,bz-az); yaw=math.degrees(math.atan2(-(bz-az),bx-ax)); yy=y
    with s.at((ax+bx)/2,0,(az+bz)/2,yaw+180):
        for d,h in prof: s.box((L+d*2,h,d),(0,yy+h/2,d/2+.12),mat,.012); yy+=h
