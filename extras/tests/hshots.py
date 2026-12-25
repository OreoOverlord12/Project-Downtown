# pictures of the outer houses: hshots.py <left|right> <out> [which,...]
import math,subprocess,sys
sg={'right':1,'left':-1}[sys.argv[1]]; out=sys.argv[2]; pick=sys.argv[3].split(',') if len(sys.argv)>3 else None
team=1 if len(sys.argv)>4 and sys.argv[4]=='blue' else 0
def w(x,y,z): # local (written for the right one) -> world
    X=sg*(20.4+x); Z=z-1; p=(-42+Z,.12+y,-X); return p if team==0 else (-p[0],p[1],-p[2])
C={'front':((1.0,1.7,9.5),(-1.0,1.6,0)),'door':((-3.4,1.6,4.6),(-2.2,1.5,0)),'livA':((-3.0,1.75,-.5),(.6,1.0,-5.2)),'livB':((.7,1.75,-5.0),(-5,1.0,-.8)),'kitA':((-.8,1.75,-5.8),(-5,.9,-9.6)),'kitB':((-5.0,1.75,-9.0),(-.8,1.2,-5.8)),'bedA':((1.5,1.75,-4.9),(5.0,.8,-.8)),'bedB':((4.9,1.75,-.5),(1.6,1.1,-5.0)),'bath':((1.45,1.7,-7.1),(5.0,.7,-5.8)),'smallA':((1.45,1.7,-7.7),(5.0,.7,-9.6)),'smallB':((5.1,1.75,-9.7),(1.3,1.1,-7.8)),'hall':((.35,1.7,-5.6),(.35,1.3,-10)),'back':((-1.0,1.7,-14.3),(.6,1.6,-9)),'side':((-8.6,1.7,-1.5),(-5.4,1.5,-7.2)),'air':((-9,9,9),(0,1,-5))}
q=[]
names=pick or list(C)
for k in names:
    a,b=w(*C[k][0]),w(*C[k][1]); dx,dy,dz=(b[i]-a[i] for i in range(3)); q.append('%.3f,%.3f,%.3f,%.2f,%.2f'%(*a,math.degrees(math.atan2(-dx,-dz)),math.degrees(math.atan2(dy,math.hypot(dx,dz)))))
cmd=['xvfb-run','-a','-s','-screen 0 960x540x24','godot','--path','/home/claude/class-shooter','--rendering-method','mobile','--audio-driver','Dummy','--script','/home/claude/tools/shot.gd','--','--map=res://maps/city.tscn','--out='+out,'--size=960x540','--fov=78','--doors=1','--cams='+';'.join(q)]
import os; os.environ['VK_ICD_FILENAMES']='/usr/share/vulkan/icd.d/lvp_icd.json'; os.environ.setdefault('XDG_RUNTIME_DIR','/tmp/xdg')
r=subprocess.run(cmd,capture_output=True,text=True,timeout=580); print([l for l in (r.stdout+r.stderr).split('\n') if 'ERROR' in l][:5])
from PIL import Image,ImageDraw
n=len(names); cols=3 if n>4 else 2; W,H=640,360; im=Image.new('RGB',(cols*W,((n+cols-1)//cols)*H))
for i,k in enumerate(names):
    a=Image.open('%s_%d.png'%(out,i)).convert('RGB').resize((W,H),Image.LANCZOS); ImageDraw.Draw(a).text((8,6),k,fill=(255,255,0)); im.paste(a,((i%cols)*W,(i//cols)*H))
im.save(out+'_all.png'); print(im.size)
