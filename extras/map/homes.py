"""The houses of the suburb. A house is a plan: rooms, doors, stairs, porches, balconies, furniture. The walls, windows, floors,
ceilings and roofs follow from the rooms, so changing a plan is enough to change a house.
The front of every house faces +z; x runs to the right for somebody who looks at the front.

room = (x0,z0,x1,z1,kind)          door = (x,z,'h' or 'v',what,width)   h = in a wall along x, v = in a wall along z
what: F front door, B back door with glass, M metal door, S glass double door, G open garage, D door inside, O opening inside"""
from props import *
import kit, war
from shapely.geometry import box, LineString, Polygon, Point
from shapely.geometry.polygon import orient
from shapely.ops import unary_union
F=.18; H=2.75; F2=F+H+.3; RY=F+H+.1; RY2=F2+H+.1; DK=F2-.06; TW=.24; TI=.13; CLIP=4; BARS=.24   # BARS: from bar to bar in a railing
TRIM=M('paint','f3efe6'); CEIL=M('paint','f4f1ea'); PLANK=M('wood','b9a184')
# ================================================================= plans
def P_(rooms,doors,up=None,updoors=(),stair=None,hole=None,holerail=(),porch=(),decks=(),ext=(),roofs=(),furn=(),upfurn=(),lamps=(),spots=(),win={},kind='house',nowin=(),spiral=None):
    return dict(**({} if spiral is None else dict(spiral=spiral)),rooms=rooms,doors=doors,up=up,updoors=list(updoors),stair=stair,hole=hole,holerail=list(holerail),porch=list(porch),decks=list(decks),ext=list(ext),roofs=list(roofs),furn=list(furn),upfurn=list(upfurn),spots=list(spots),kind=kind,win=win,nowin=list(nowin))
def kitchen(z,yaw,*xs):
    """a row of kitchen things along a wall: c cabinet, s sink, o stove, f fridge"""
    return [((dict(c='cab',s='cabsink',o='stove',f='fridge')[k]),x,z,yaw) for k,x in xs]
def dining(x,z,w=1.5,d=.9,n=2,yaw=0): return [('dtable',x,z,yaw,w,d)]+[('chair',x+(i-(n-1)/2)*w/n,z+s*(d/2+.22),180 if s>0 else 0) for i in range(n) for s in (-1,1)]
PLAN={
 'cottage': P_([(-5,0,1,4.5,'living'),(1,0,5,4.5,'kitchen'),(-5,-4.5,-.5,0,'bed'),(-.5,-4.5,1.6,0,'bath'),(1.6,-4.5,5,0,'bed')],
   [(-2,4.5,'h','F',1.25),(1,3.0,'v','O',1.5),(-3,0,'h','D',1.15),(.3,0,'h','D',1.0),(3.2,0,'h','D',1.15),(5,1.2,'v','F',1.2),(-3.4,-4.5,'h','B',1.3)],
   porch=[(-3.6,4.5,-.4,6.0)],roofs=[(-5,-4.5,5,4.5,'x',0,2.1)],
   furn=[('sofa',-4.42,2.4,90),('coffee',-3.1,2.4,90),('wtv',.90,1.25,-90),('shelf',-1.2,.24,0)]+kitchen(4.06,180,('c',1.7),('s',2.5),('c',3.3),('o',4.05))+[('fridge',4.56,2.75,-90)]+dining(2.7,1.7,.9,.9,1)+
        [('bed',-1.64,-2.7,-90),('dresser',-4.7,-1.9,90),('tub',.55,-4.05,0),('toilet',1.25,-2.6,-90),('vanity',-.2,-2.0,90),('bed',4.05,-3.36,0),('dresser',1.92,-2.6,90)]),
 'ranch': P_([(-8.5,0,-1,4.5,'living'),(-1,0,3.5,4.5,'kitchen'),(-8.5,-4.5,-4,0,'bed'),(-4,-4.5,-1.6,0,'bath'),(-1.6,-4.5,3.5,0,'bed'),(3.5,-3.5,9,4.5,'garage')],
   [(-3,4.5,'h','F',1.25),(-1,2.6,'v','O',1.6),(3.5,1.2,'v','D',1.15),(-6,0,'h','D',1.15),(-2.8,0,'h','D',1.0),(1.4,0,'h','D',1.15),(1,-4.5,'h','B',1.4),(8.0,-3.5,'h','M',1.2),(6.25,4.5,'h','G',3.7)],
   porch=[(-4.6,4.5,-1.4,6.0),(-1.6,-7,3.5,-4.5)],roofs=[(-8.5,-4.5,3.5,4.5,'x',0,2.1),(3.5,-3.5,9,4.5,'x',0,1.6)],
   furn=[('sofa',-7.92,2.3,90),('coffee',-6.6,2.3,90),('tv',-4.35,.36,0),('armchair',-6.4,3.9,170)]+kitchen(4.06,180,('c',-.35),('s',.45),('c',1.25),('o',2.0))+[('fridge',3.06,3.2,-90)]+dining(.9,1.5,1.2,.8,1)+
        [('bed',-7.36,-2.9,90),('dresser',-4.38,-2.6,-90),('tub',-2.8,-4.05,0),('toilet',-3.6,-2.5,90),('vanity',-1.94,-2.3,-90),('bed',2.36,-2.6,-90),('dresser',-1.26,-2.4,90),('desk',2.7,-.45,180),('car',6.25,1.35,0),('bench',5.6,-3.05,0),('wire',8.6,-1.4,-90)]),
 'lranch': P_([(-7,0,-1.5,6.5,'living'),(-7,-5.5,-1.5,0,'bed'),(-1.5,-5.5,3,-.5,'kitchen'),(3,-5.5,7.5,-.5,'bed'),(-1.5,-.5,2,2,'hall'),(2,-.5,7.5,2,'bath')],
   [(-4.5,6.5,'h','F',1.25),(-1.5,1.0,'v','O',1.4),(-4.5,0,'h','D',1.15),(.2,-.5,'h','O',1.4),(3,-3,'v','D',1.15),(2,.9,'v','D',1.0),(.4,2,'h','F',1.2),(.9,-5.5,'h','B',1.4)],
   porch=[(-1.38,2,4,4.6)],roofs=[(-7,-5.5,-1.5,6.5,'z',0,1.75),(-3.6,-5.5,7.5,2,'x',0,1.55)],
   furn=[('sofa',-6.42,3.4,90),('coffee',-5.1,3.4,90),('tv',-1.94,3.6,-90),('shelf',-6.2,.26,0),('armchair',-5.6,5.6,160)]+kitchen(-5.06,0,('c',-1.0),('c',-.2))+kitchen(-1.06,90)+[('cabsink',-1.06,-3.9,90),('stove',-1.06,-3.15,90),('cab',-1.06,-2.4,90),('fridge',2.55,-5.02,0)]+dining(1.2,-2.6,1.1,.8,1)+
        [('bed',-5.6,-4.36,0),('dresser',-1.88,-3.0,-90),('wardrobe',-6.68,-1.2,90),('bed',6.36,-3.6,-90),('desk',4.3,-5.05,0),('dresser',5.8,-.88,180),('tub',6.7,.0,0),('toilet',4.8,-.05,0),('vanity',3.6,1.64,180)]),
 'four': P_([(-5.5,-.5,-.3,5.5,'living'),(-.3,-.5,2.7,5.5,'hall'),(2.7,-.5,5.5,5.5,'study'),(-5.5,-5.5,1,-.5,'kitchen'),(1,-5.5,5.5,-.5,'dining')],
   [(.5,5.5,'h','F',1.25),(-.3,3.2,'v','O',1.6),(2.7,4.85,'v','D',1.1),(-3.4,-.5,'h','O',1.8),(1.9,-.5,'h','O',1.3),(1,-3,'v','O',1.5),(-3,-5.5,'h','B',1.4),(5.5,-3,'v','F',1.2)],
   up=[(-5.5,-.5,-.3,5.5,'bed'),(-.3,-2.5,2.7,5.5,'hall'),(2.7,-.5,5.5,5.5,'study'),(-5.5,-5.5,-.3,-.5,'bed'),(-.3,-5.5,2.7,-2.5,'bath'),(2.7,-5.5,5.5,-.5,'bed')],
   updoors=[(-.3,2.6,'v','D',1.15),(2.7,4.85,'v','D',1.1),(-.3,-1.5,'v','D',1.15),(2.7,-1.4,'v','D',1.15),(.7,-2.5,'h','D',1.0),(.5,5.5,'h','B',1.3)],
   stair=(1.98,4.15,1.32,3.70,0),hole=(1.29,.45,2.635,4.20),holerail=[[(1.32,.47),(1.32,4.17),(2.63,4.17)]],
   decks=[dict(r=(-5.5,5.5,5.5,7.8),posts=True)],porch=[(-5.5,5.5,5.5,7.8)],roofs=[(-5.5,-5.5,5.5,5.5,'x',1,2.5)],
   furn=[('sofa',-4.92,2.5,90),('coffee',-3.6,2.5,90),('tv',-.73,1.15,-90),('armchair',-1.5,4.6,200),('shelf',-5.0,-.24,0),('desk',5.05,2.6,-90),('shelf',4.4,-.24,0)]+kitchen(-5.06,0,('c',-5.0),('c',-4.2),('c',-1.8),('s',-1.0),('c',-.2),('o',.55))+[('fridge',-5.04,-1.3,90),('island',-1.9,-2.7,0)]+dining(3.2,-3.0,1.9,.95,3),
   upfurn=[('bed',-4.36,2.6,90),('dresser',-3.0,-.12,0),('wardrobe',-.66,.6,-90),('desk',5.05,2.4,-90),('shelf',4.2,-.24,0),('bed',-4.36,-3.4,90),('dresser',-2.4,-5.12,0),('bed',4.55,-4.36,0),('dresser',3.05,-3.9,90),('tub',1.75,-5.05,0),('toilet',2.3,-3.8,-90),('vanity',.1,-4.0,90)],
   spots=[(-1.4,1.5),(-1.7,3.6),(-2.6,.6),(-3.0,3.9),(.5,1.5),(.5,3.8),(-3.4,-1.6),(-3.9,-3.8),(-.4,-1.4),(.2,-3.8),(2.0,-1.3),(4.7,-1.3),(4.1,1.2),(3.6,3.2)]),
 'garage2': P_([(-6,-.2,0,5,'living'),(0,-1.5,3.5,5,'hall'),(-6,-5,0,-.2,'kitchen'),(0,-5,3.5,-1.5,'dining'),(3.5,-2,9.5,5,'garage')],
   [(1.05,5,'h','F',1.25),(0,3.2,'v','O',1.6),(3.5,4.25,'v','D',1.15),(-3.5,-.2,'h','O',1.8),(1.0,-1.5,'h','O',1.4),(0,-3.4,'v','O',1.5),(2.6,-5,'h','B',1.2),(8.5,-2,'h','M',1.2),(6.5,5,'h','G',3.8)],
   up=[(-6,-.2,0,5,'bed'),(0,-1.5,3.5,5,'hall'),(-6,-5,0,-.2,'bed'),(0,-5,3.5,-1.5,'bath')],
   updoors=[(0,2.8,'v','D',1.15),(0,-.85,'v','D',1.0),(1.0,-1.5,'h','D',1.0),(3.5,4.25,'v','B',1.15)],
   stair=(2.77,3.50,1.32,3.70,0),hole=(2.08,-.20,3.435,3.55),holerail=[[(2.11,-.18),(2.11,3.52),(3.43,3.52)]],
   porch=[(-.4,5,2.5,6.4)],decks=[dict(r=(3.5,-2,9.5,5),roof=True)],roofs=[(-6,-5,3.5,5,'x',1,2.3)],
   furn=[('sofa',-5.42,2.2,90),('coffee',-4.1,2.2,90),('tv',-.43,1.1,-90),('shelf',-1.6,.06,0),('armchair',-2.0,4.2,200)]+kitchen(-4.56,0,('c',-5.5),('s',-4.7),('c',-3.9),('o',-3.15),('c',-2.4))+[('fridge',-5.54,-1.2,90),('island',-2.6,-2.5,0)]+dining(1.75,-3.2,1.4,.9,2)+[('car',6.6,1.75,0),('bench',5.6,-1.55,0),('wire',9.12,.2,-90)],
   upfurn=[('bed',-4.86,2.3,90),('dresser',-3.0,.18,0),('wardrobe',-.36,.8,-90),('bed',-4.4,-3.86,0),('desk',-1.4,-4.55,0),('dresser',-5.62,-1.3,90),('tub',2.6,-4.55,0),('toilet',.55,-4.5,0),('vanity',3.12,-2.7,-90)],
   spots=[(-1.6,2.4),(-2.6,3.4),(-2.6,1.2),(-1.2,.9),(.9,.6),(.9,2.6),(-3.6,-1.4),(-1.1,-1.4),(-4.2,-2.6),(-1.1,-3.4),(.5,-2.3),(4.3,-1.0),(4.3,2.0),(8.7,3.4)]),
 'duplex': P_([(-8,-.7,-3,5.5,'living'),(-3,-.7,0,5.5,'hall'),(-8,-5.5,0,-.7,'kitchen'),(3,-.7,8,5.5,'living'),(0,-.7,3,5.5,'hall'),(0,-5.5,8,-.7,'kitchen')],
   [(-2.15,5.5,'h','F',1.2),(2.15,5.5,'h','F',1.2),(-3,3.2,'v','O',1.5),(3,3.2,'v','O',1.5),(-5.6,-.7,'h','O',1.8),(5.6,-.7,'h','O',1.8),(-2.2,-.7,'h','O',1.3),(2.2,-.7,'h','O',1.3),(0,-3.2,'v','D',1.15),(-5.5,-5.5,'h','B',1.4),(5.5,-5.5,'h','B',1.4)],
   up=[(-8,-.7,-3,5.5,'bed'),(-3,-.7,0,5.5,'hall'),(-8,-5.5,-1.7,-.7,'bed'),(-1.7,-5.5,0,-.7,'bath'),(3,-.7,8,5.5,'bed'),(0,-.7,3,5.5,'hall'),(1.7,-5.5,8,-.7,'bed'),(0,-5.5,1.7,-.7,'bath')],
   updoors=[(-3,2.8,'v','D',1.15),(3,2.8,'v','D',1.15),(-2.36,-.7,'h','D',1.0),(2.36,-.7,'h','D',1.0),(-.9,-.7,'h','D',.95),(.9,-.7,'h','D',.95),(0,4.92,'v','O',1.0),(-5,-5.5,'h','B',1.4),(5,-5.5,'h','B',1.4)],
   stair=[(-.74,4.30,1.32,3.70,0),(.74,4.30,1.32,3.70,0)],hole=[(-1.43,.60,-.065,4.35),(.065,.60,1.43,4.35)],holerail=[[(-1.40,.62),(-1.40,4.32),(-.07,4.32)],[(1.40,.62),(1.40,4.32),(.07,4.32)]],
   porch=[(-3.2,5.5,3.2,7)],decks=[dict(r=(-8,-7.5,8,-5.5),posts=True)],ext=[(12.4,-6.8,1.2,4.4,90)],roofs=[(-8,-5.5,8,5.5,'x',1,2.5)],
   furn=[q for m in (-1,1) for q in [('sofa',m*7.42,2.6,-m*90),('coffee',m*6.1,2.6,90),('tv',m*3.43,1.1,m*90),('shelf',m*7.3,-.44,0),('armchair',m*4.4,4.6,180+m*20),('cab',m*7.5,-5.06,0),('cab',m*6.7,-5.06,0),('cab',m*4.3,-5.06,0),('cabsink',m*3.5,-5.06,0),('cab',m*2.7,-5.06,0),('stove',m*1.95,-5.06,0),('fridge',m*7.54,-1.4,-m*90)]+dining(m*3.3,-2.7,1.5,.9,2)],
   upfurn=[q for m in (-1,1) for q in [('bed',m*6.86,2.4,-m*90),('dresser',m*5.0,-.32,0),('wardrobe',m*3.36,4.4,m*90),('bed',m*6.86,-3.2,-m*90),('desk',m*2.7,-5.05,0),('dresser',m*4.0,-1.08,180),('tub',m*.85,-5.05,0),('toilet',m*.42,-3.5,m*90),('vanity',m*1.36,-2.7,-m*90)]]),
 'narrow': P_([(-3.5,1,3.5,6.5,'living'),(-3.5,-2,3.5,1,'hall'),(-3.5,-6.5,3.5,-2,'kitchen')],
   [(-1.5,6.5,'h','F',1.25),(-2.3,1,'h','O',1.4),(-2.45,-2,'h','O',1.3),(1.8,-6.5,'h','B',1.3),(-3.5,.2,'v','F',1.1)],
   up=[(-3.5,1,3.5,6.5,'bed'),(-3.5,-2,3.5,1,'hall'),(-3.5,-6.5,.8,-2,'bed'),(.8,-6.5,3.5,-2,'bath')],
   updoors=[(-.6,1,'h','D',1.15),(-2.45,-2,'h','D',1.15),(.8,-3.9,'v','D',1.0),(-.15,-6.5,'h','B',1.4)],
   stair=(2.35,-1.28,1.32,3.70,90),hole=(-1.35,-1.935,2.40,-.59),holerail=[[(-1.33,-.62),(2.37,-.62),(2.37,-1.93)]],
   porch=[(-2.9,6.5,-.1,7.9)],decks=[dict(r=(-3.5,-8.5,3.5,-6.5),posts=True)],ext=[(7.9,-7.7,1.2,4.4,90)],roofs=[(-3.5,-6.5,3.5,6.5,'z',1,2.2)],
   furn=[('sofa',2.92,3.8,-90),('coffee',1.6,3.8,90),('tv',-3.07,4.0,90),('shelf',1.7,1.26,0),('cab',-3.06,-6.0,90),('cabsink',-3.06,-5.2,90),('cab',-3.06,-4.4,90),('stove',-3.06,-3.65,90),('fridge',-1.9,-6.04,0)]+dining(1.5,-3.9,1.2,.9,1),
   upfurn=[('bed',2.36,3.9,-90),('dresser',-3.16,3.8,90),('wardrobe',2.7,1.38,0),('bed',-2.36,-5.0,90),('dresser',-.2,-2.38,180),('tub',2.6,-6.05,0),('toilet',3.08,-4.6,-90),('vanity',2.5,-2.36,180)]),
 'manor': P_([(-3,-1,3,6.5,'foyer'),(-10,-1,-3,6.5,'living'),(3,-1,10,6.5,'dining'),(3,-6.5,10,-1,'kitchen'),(-4,-6.5,3,-1,'living'),(-10,-6.5,-4,-1,'study')],
   [(0,6.5,'h','F2',1.9),(-3,2.6,'v','O',1.9),(3,2.6,'v','O',1.9),(-1.95,-1,'h','O',1.6),(6,-1,'h','O',1.5),(3,-4,'v','O',1.5),(-4,-4,'v','D',1.15),(-7,-1,'h','D',1.15),(-2.9,-6.5,'h','S',1.8),(10,-4,'v','F',1.2),(-10,2,'v','F',1.2)],
   up=[(-3,-1,3,6.5,'hall'),(-10,-1,-3,6.5,'bed'),(3,-1,10,6.5,'bed'),(-10,-6.5,-1,-1,'bed'),(-1,-6.5,3,-1,'bath'),(3,-6.5,10,-1,'study')],
   updoors=[(-3,4.9,'v','D',1.15),(3,4.9,'v','D',1.15),(-2,-1,'h','D',1.15),(1.9,-1,'h','D',1.0),(6.5,-1,'h','D',1.15),(0,6.5,'h','S',1.7),(-6,-6.5,'h','B',1.4)],
   stair=(0,4.0,1.72,3.70,0),hole=(-.89,.30,.89,4.05),holerail=[[(-.86,.32),(-.86,4.02),(.86,4.02),(.86,.32)]],
   porch=[(-4,6.5,4,8.8)],decks=[dict(r=(-4,6.5,4,8.8),posts=True),dict(r=(-10,-9,-2,-6.5),posts=True)],spiral=(-.25,-8.0),roofs=[(-10,-6.5,10,6.5,'x',1,2.9)],
   furn=[('sofa',-6.4,5.3,180),('coffee',-6.4,4.0,0),('tv',-5.0,-.62,0),('armchair',-8.7,4.6,120),('shelf',-9.72,.0,90),('sofa',1.5,-1.62,180),('coffee',1.5,-3.0,0),('shelf',-3.72,-2.25,90),('desk',-7.4,-4.6,0),('shelf',-9.74,-3.0,90),('shelf',-9.74,-4.4,90),('armchair',-5.0,-5.8,30),('dresser',9.64,2.8,-90)]+dining(6.5,2.9,2.6,1.1,4)+
        kitchen(-6.06,0,('c',4.0),('c',4.8),('s',5.6),('c',6.4),('o',7.15),('c',7.9),('c',8.7))+[('fridge',9.54,-1.7,-90),('island',6.3,-3.7,0),('island',7.9,-3.7,0)],
   upfurn=[('bed',-8.86,3.2,90),('dresser',-6.4,-.62,0),('wardrobe',-3.36,1.8,-90),('sofa',-6.2,5.8,180),('bed',8.86,3.2,-90),('dresser',8.6,-.62,0),('wardrobe',3.36,1.8,90),('desk',6.3,6.05,180),('bed',-8.86,-3.7,90),('dresser',-3.6,-6.12,0),('wardrobe',-1.32,-4.0,-90),('tub',1.9,-6.05,0),('toilet',-.55,-5.4,90),('vanity',2.62,-3.4,-90),('desk',6.4,-5.9,0),('shelf',9.74,-3.6,-90),('shelf',9.74,-5.0,-90),('armchair',4.0,-5.6,40)]),
 'store': P_([(-10,-2,10,7.5,'shop'),(-10,-7.5,3,-2,'stock'),(3,-7.5,10,-2,'hall')],
   [(-5,7.5,'h','S',1.9),(5,7.5,'h','S',1.9),(-4,-2,'h','O',1.8),(4.6,-2,'h','O',1.6),(-10,3,'v','M',1.25),(10,3,'v','M',1.25),(-7,-7.5,'h','M',1.25),(3,-4.4,'v','D',1.2),(9.3,-7.5,'h','M',1.15)],
   up=[(-10,-7.5,-1,-1,'living'),(-1,-7.5,3,-1,'kitchen'),(3,-7.5,10,-1,'hall'),(-10,-1,0,3,'bed'),(0,-1,10,3,'bed')],
   updoors=[(-1,-4,'v','O',1.5),(3,-4,'v','D',1.15),(-6,-1,'h','D',1.15),(6,-1,'h','D',1.15),(-5,3,'h','B',1.4),(5,3,'h','B',1.4),(10,-4.0,'v','F',1.2)],
   stair=(8.75,-6.76,1.32,3.70,90),hole=(5.05,-7.38,8.80,-6.07),holerail=[[(5.07,-6.10),(8.77,-6.10),(8.77,-7.36)]],
   decks=[dict(r=(-10,3,10,7.5),roof=True)],ext=[(14.4,-4.0,1.2,4.4,90)],kind='store',
   win={'front':[(-8.1,3.0),(-1.9,3.4),(1.9,3.4),(8.1,3.0)]},
   furn=[('gondola',x,z,90) for x in (-7.2,-4.6,-2.0) for z in (1.0,3.9)]+[('checkout',2.6,4.4,0),('checkout',7.8,4.9,0),('cooler',-9.56,.2,90),('gondola',2.6,.6,0),('gondola',6.0,.6,0),('wire',-9.4,-6.9,0),('wire',-9.62,-5.4,90),('crates',-4.6,-6.8,0),('crates',-1.2,-6.6,20),('crates',1.6,-6.7,0),('wire',.4,-2.42,180),('wire',1.8,-2.42,180)],
   upfurn=[('sofa',-9.42,-4.4,90),('coffee',-8.1,-4.4,90),('tv',-4.0,-7.1,0),('cab',-.4,-7.06,0),('cabsink',.4,-7.06,0),('stove',1.15,-7.06,0),('fridge',2.5,-7.02,0),('bed',-8.86,1.0,90),('dresser',-3.4,-.64,0),('bed',8.86,1.0,-90),('dresser',2.0,-.64,0),('wardrobe',.36,1.2,90)],
   spots=[(x,z) for x in (-8.6,-5.9,-3.3,-.5) for z in (2.0,5.6)]+[(4.3,2.4),(6.9,2.4),(4.3,5.9),(-6.6,-3.6),(-3.0,-4.6),(-.6,-4.6),(4.4,-3.6),(7.4,-3.8)]),
}
# The same houses with a way up to the roof, for the few where people can get onto it: "climb" = nothing keeps them off, "roofway" = planks
# from the terrace over the garage: (x, z, width, run, yaw) like for "ext", and how high they get
PLAN['cottage_up']=dict(PLAN['cottage'],climb=True)
PLAN['garage2_up']=dict(PLAN['garage2'],climb=True,roofway=((8.40,4.28,1.2,4.50,90),RY2+.56))
def _holed(m):
    """a shell went through the roof into the front bedroom: "roofhole" = where, "roofplanks" = (x, z, width, run) of the boards that lead out of it"""
    p=dict(PLAN['duplex'],climb=True); a,b=sorted((m*7.35,m*4.95)); p['roofhole']=(a,.90,b,4.60); p['roofplanks']=(m*6.55,.35,1.4,4.25); p['upfurn']=[(f[0],m*3.95,*f[2:]) if f[0]=='dresser' and f[1]*m>4.5 else f for f in p['upfurn'] if not(f[0]=='bed' and f[1]*m>0 and f[2]>0)]; return p
PLAN['duplex_up']=_holed(-1); PLAN['duplex_up2']=_holed(1)
def mirror(p):
    """the same house the other way around"""
    r=lambda a:(-a[2],a[1],-a[0],a[3],*a[4:]); q=dict(p); q['rooms']=[r(a) for a in p['rooms']]; q['up']=[r(a) for a in p['up']] if p['up'] else None
    q['doors']=[(-a[0],*a[1:]) for a in p['doors']]; q['updoors']=[(-a[0],*a[1:]) for a in p['updoors']]; st=lambda a:(-a[0],a[1],a[2],a[3],-a[4])
    if p['stair']: q['stair']=[st(a) for a in p['stair']] if isinstance(p['stair'],list) else st(p['stair']); q['hole']=[r(a) for a in p['hole']] if isinstance(p['hole'],list) else r(p['hole'])
    q['holerail']=[[(-x,z) for x,z in l] for l in p['holerail']]; q['porch']=[r(a) for a in p['porch']]; q['decks']=[dict(d,r=r(d['r'])) for d in p['decks']]; q['ext']=[st(a) for a in p['ext']]; q['roofs']=[(-a[2],a[1],-a[0],a[3],*a[4:]) for a in p['roofs']]
    q['furn']=[(a[0],-a[1],a[2],-a[3],*a[4:]) for a in p['furn']]; q['upfurn']=[(a[0],-a[1],a[2],-a[3],*a[4:]) for a in p['upfurn']]; q['spots']=[(-x,z) for x,z in p['spots']]; q['win']={k:[(-x,w) for x,w in v] for k,v in p['win'].items()}
    if 'roofway' in p: q['roofway']=(st(p['roofway'][0]),p['roofway'][1])
    if 'spiral' in p: q['spiral']=(-p['spiral'][0],p['spiral'][1])
    return q
def spiral_way(p):
    """the landing at the top of the spiral stairs: from the pole to the balcony, and up against the wall of the house"""
    x,z=p['spiral']; d=[d['r'] for d in p['decks'] if d['r'][1]<z<d['r'][3]][0]; e=d[2] if abs(d[2]-x)<abs(d[0]-x) else d[0]; return box(min(x,e),z,max(x,e),d[3]-TW/2)
def area(p,up=False): return unary_union([box(*a[:4]) for a in (p['up'] if up else p['rooms'])])
def outline(p,porch=True):
    """everything the house covers on the ground"""
    r=[area(p)]
    if porch: r+=[box(*a) for a in p['porch']]+[box(*d['r']) for d in p['decks']]+[LineString([(x,z),(x-math.sin(math.radians(yaw))*run,z-math.cos(math.radians(yaw))*run)]).buffer(w/2,cap_style=2) for x,z,w,run,yaw in p['ext']]+([Point(*p['spiral']).buffer(1.45),spiral_way(p)] if 'spiral' in p else [])
    return unary_union(r)
def as_list(a): return [] if a is None else (a if isinstance(a,list) else [a])
# ================================================================= from a plan to a house
WINDOW=dict(living=(1.7,1.35,.85,2,2),dining=(1.6,1.35,.85,2,2),bed=(1.5,1.35,.85,2,2),study=(1.4,1.35,.85,2,2),kitchen=(1.3,1.35,.85,2,2),hall=(.9,1.35,.85,1,2),foyer=(1.0,1.35,.85,1,2),bath=(.8,.7,1.5,1,1),garage=(1.1,.7,1.5,2,1),stock=(1.5,.7,1.9,2,1))
class House:
    def __init__(h,s,plan,name,look,team=None,seed=0,stands_on=0.0):
        h.s,h.p,h.n,h.look,h.team,h.g=s,plan,name,look,team,np.random.default_rng(seed); kit.LAMPK[name+'_in']=(15.5,15.5); h.y=stands_on; h.gaps=[]; h.nwin={}
        h.i=seed; h.fine=bool(look.get('fine')); h.holes=[]; h.outer=[]; h.hung=[]; h.stuff=[[],[]]     # for fine.py: windows and doors, outside walls, what stands where
        h.walls=dict(living=M('paint',look.get('w1','efe7da')),dining=M('paint',look.get('w1','efe7da')),hall=M('paint',look.get('w1','efe7da')),foyer=M('paint',look.get('w1','efe7da')),bed=M('wallpaper',look.get('w2','e6ebe4')),study=M('paint',look.get('w3','cfd8c6')),kitchen=M('paint',look.get('w4','e4e6de')),bath=M('subway_tile'),garage=M('paint','cfccc4'),shop=M('paint','ecdcb8'),stock=M('paint','c9c6bd'))
        h.floors=dict(living=M('wood_floor'),dining=M('wood_floor'),hall=M('wood_floor'),foyer=M('wood_floor_dark'),study=M('wood_floor_dark'),bed=M('carpet',look.get('c','a8a08c')),kitchen=M('tile_beige') if seed%2 else M('checker'),bath=M('tile_grey'),garage=M('concrete'),shop=M('checker'),stock=M('concrete'))
    def build(h):
        s,p=h.s,h.p; was=s.plain
        if h.fine: s.plain=False
        with s.into(h.n):
            h.storey(p['rooms'],p['doors'],0); p['up'] and h.storey(p['up'],p['updoors'],1); h.slabs(); h.stairs(); h.porches(); h.decks(); h.roofs(); h.roofway()
        with s.into(h.n+'_in'): h.furnish(p['rooms'],p['furn'],F); p['up'] and h.furnish(p['up'],p['upfurn'],F2)
        if h.fine:
            import fine
            with s.into(h.n+'_in_near'): fine.inside(h)      # small things, that nobody can see through a window from far away
            with s.into(h.n):
                fine.outside(h)
                if p['kind']=='store': fine.store_front(h)
        s.plain=was
    # --- walls
    def op(h,d,floor,outside,at):
        x,z,dr,k,w=d; base=(F if floor==0 else F2-RY) if outside else 0.0; T=dict(team=1-h.team) if h.team is not None and outside else {}; col=h.look['door']
        if k in('F','F2'): return dict(at=at,w=w,h=2.13,y=base,kind='door',style='front',color=col,double=k=='F2',**T)
        if k=='B': return dict(at=at,w=w,h=2.13,y=base,kind='door',style='glass',color='e8e4da',double=False,**T)
        if k=='S': return dict(at=at,w=w,h=2.2,y=base,kind='door',style='glass',color='c4c9cc',double=True,**T)
        if k=='M': return dict(at=at,w=w,h=2.13,y=base,kind='door',style='metal',color='7a8085',**T)
        if k=='G': return dict(at=at,w=w,h=2.35,y=base,kind='open',**T)
        if k=='O': return dict(at=at,w=w,h=2.3,y=base,kind='open',lite=h.fine)
        return dict(at=at,w=w,h=2.1,y=base,kind='door',style='wood',color='f1ece0',lite=h.fine)
    def storey(h,rooms,doors,floor):
        s,p=h.s,h.p; y0,y1=((0,RY),(RY,RY2))[floor]; f=(F,F2)[floor]; inn=h.n+'_in'; used=set()
        def room_at(x,z): return next((i for i,r in enumerate(rooms) if r[0]<x<r[2] and r[1]<z<r[3]),None)
        cuts=(sorted({r[i] for r in rooms for i in (0,2)}),sorted({r[i] for r in rooms for i in (1,3)}))
        # outside: around the whole house, counter-clockwise in x and z, so that the outside is on the right
        for ring in [q.exterior for q in ([area(p,floor)] if area(p,floor).geom_type=='Polygon' else area(p,floor).geoms)]:
            c=list(orient(Polygon(ring).simplify(1e-6),1.0).exterior.coords)[:-1]; n=len(c); turn=lambda i: (c[i][0]-c[i-1][0])*(c[(i+1)%n][1]-c[i][1])-(c[i][1]-c[i-1][1])*(c[(i+1)%n][0]-c[i][0])
            for i in range(n):
                a,b=c[i],c[(i+1)%n]; L=math.dist(a,b); e=((b[0]-a[0])/L,(b[1]-a[1])/L); axis=0 if abs(e[0])>.5 else 1; q0,q1=turn(i)>0,turn((i+1)%n)>0; ins=(-e[1],e[0])
                at=lambda x,z: (x-a[0])*e[0]+(z-a[1])*e[1]
                stops=sorted({0.0,L,*[t for v in cuts[axis] for t in [abs(v-a[axis])] if min(a[axis],b[axis])<v<max(a[axis],b[axis])]}); mats=[]; spans=[]
                for t0,t1 in zip(stops[:-1],stops[1:]):
                    t=(t0+t1)/2; r=room_at(a[0]+e[0]*t+ins[0]*.05,a[1]+e[1]*t+ins[1]*.05); k=rooms[r][4]
                    if mats and spans[-1][2]==r: mats[-1]=(mats[-1][0],t1,mats[-1][2]); spans[-1]=(spans[-1][0],t1,r)
                    else: mats.append((t0,t1,h.walls[k])); spans.append((t0,t1,r))
                tt=TW/2; mats[0]=(mats[0][0]+(tt if q0 else -tt),*mats[0][1:]); mats[-1]=(mats[-1][0],mats[-1][1]-(tt if q1 else -tt),mats[-1][2]); ops=[]; hard=[]
                for j,d in enumerate(doors):
                    if (d[2]=='h')==(axis==0) and abs((d[1]-a[1]) if axis==0 else (d[0]-a[0]))<.01 and -.01<at(d[0],d[1])<L+.01: o=h.op(d,floor,True,at(d[0],d[1])); ops.append(o); used.add(j); hard.append((o['at']-o['w']/2-.32,o['at']+o['w']/2+.32))
                side={(1,0):'back',(0,1):'right',(-1,0):'front',(0,-1):'left'}[(round(e[0]),round(e[1]))]; T=dict(team=1-h.team) if h.team is not None else {}
                if floor==0 and side in p['win']:
                    fr=M('metal','c4c9cc')
                    for x,w in p['win'][side]: ops.append(dict(at=at(x,a[1]),w=w,y=F,h=2.35,kind='shop',nx=max(2,round(w/1.6)),low=.55,top=0,frame=fr,panel=M('brick_red'),trim=False,jamb=fr,**T))
                else:
                    for t0,t1,r in spans:
                        k=rooms[r][4]
                        if k not in WINDOW or (side,floor,r) in p['nowin']: continue
                        w,wh,sill,nx,ny=WINDOW[k]; free=[(t0+.42,t1-.42)]
                        for u0,u1 in hard: free=[q for f0,f1 in free for q in ((f0,min(f1,u0)),(max(f0,u1),f1)) if q[1]-q[0]>.7]
                        for f0,f1 in free:
                            lf=f1-f0; ww=w; m=int((lf+1.7)/(w+2.0))
                            if m==0:
                                if k in('bath','garage','stock') or lf<.95: continue
                                ww=min(w,lf-.05); m=1
                            for q in range(min(m,3)): ops.append(dict(at=f0+lf*(q+.5)/m,w=ww,h=wh,y=(F+sill if floor==0 else F2+sill-RY),kind='window',nx=nx if ww>1.0 else 1,ny=ny,**T,**({} if not h.fine else dict(lite=True)),**({} if not h.fine else (dict(curtain=['b9a184','8a4b3a','4d6f86','d8cdb8','7f8f6a','a98a9a'][(h.i*2+r)%6],cw=.16) if k in('living','bed','dining','study') else (dict(blinds=.30) if k in('kitchen','bath') else {})))))
                hit=h.look.get('hits',{}); g_=np.random.default_rng(5000+h.i*40+floor*8+len(side)+int(L*3))      # what the battle did to the windows here
                for o in [o for o in ops if o['kind']=='window'] if h.look.get('war') else []:
                    n_=h.nwin.get((floor,side),0); h.nwin[(floor,side)]=n_+1; r_=g_.random(); o['nr']=(floor,side,n_); what=hit.get((floor,side,n_)) or (None if h.team is not None else ('boards' if r_<(.17,.07)[floor] and o['h']>1 else ('gone' if r_>.79 else None)))
                    if what=='breach':
                        [o.pop(q,None) for q in ('curtain','blinds')]; o.update(kind='open',what='breach',w=2.0 if o['w']>1.1 else 1.7,h=2.2,y=F if floor==0 else F2-RY,trim=False,jamb=M('concrete','8f7f6a'))
                    elif what: o['what']=what
                ops.sort(key=lambda o:o['at']); h.outer.append((a,b,e,ins,floor)); h.holes+=[dict(floor=floor,p=(a[0]+e[0]*o['at'],a[1]+e[1]*o['at']),e=e,n=ins,w=o['w'],h=o['h'],y=o['y']-F if floor==0 else o['y']+RY-F2,kind=o['kind'],style=o.get('style',''),what=o.get('what',''),nr=o.get('nr')) for o in ops]
                wall(s,a,b,y0,y1,TW,h.look['out'],mats,ops,surf=h.look.get('surf','wood'),ext=(tt if q0 else -tt,tt if q1 else -tt),inx=(0,0),sx=(tt,tt),trim=TRIM,inner=inn)
                for o in ops:
                    if o.get('what')=='breach':
                        r=room_at(a[0]+e[0]*o['at']+ins[0]*.3,a[1]+e[1]*o['at']+ins[1]*.3)
                        with s.at(a[0]+e[0]*o['at'],y0+o['y'],a[1]+e[1]*o['at'],math.degrees(math.atan2(-ins[0],-ins[1]))): war.breach(s,o['w'],o['h'],TW,h.look['out'],h.walls[rooms[r][4]],h.i*10+floor,F if floor==0 else F2)
                if q0 and h.look.get('corners',True): s.box((.14,y1-y0,.14),(a[0]-(ins[0]+e[0])*.065,(y0+y1)/2,a[1]-(ins[1]+e[1])*.065),TRIM,.01)   # a board on the corner
        # inside
        for axis in (0,1):
            for v in cuts[1-axis]:
                run=[]
                for t0,t1 in zip(cuts[axis][:-1],cuts[axis][1:]):
                    t=(t0+t1)/2; lo=room_at(*((t,v-.05) if axis==0 else (v-.05,t))); hi=room_at(*((t,v+.05) if axis==0 else (v+.05,t)))
                    if lo is None or hi is None or lo==hi: run and h.inside(run,axis,v,rooms,doors,floor,used); run=[]; continue
                    run.append((t0,t1,lo,hi))
                run and h.inside(run,axis,v,rooms,doors,floor,used)
        for j,d in enumerate(doors):
            if j not in used: print('  !! no wall for the door',d,'of',h.n)
        # floors and ceilings
        holes=as_list(p['hole'])
        for x0,z0,x1,z1,k in rooms:
            hl=[(max(a,x0),max(b,z0),min(c,x1),min(d,z1)) for a,b,c,d in holes]; hl=[q for q in hl if q[2]-q[0]>.05 and q[3]-q[1]>.05]
            with s.into(inn): s.floor(x0,z0,x1,z1,f+.005,h.floors[k],hl if floor==1 else ()); s.ceil(x0,z0,x1,z1,f+H,CEIL,hl if floor==0 else [q for q in [(lambda a,b,c,d:(max(a,x0),max(b,z0),min(c,x1),min(d,z1)))(*p['roofhole'])] if q[2]>q[0] and q[3]>q[1]] if 'roofhole' in p else ())
    def inside(h,run,axis,v,rooms,doors,floor,used):
        s=h.s; f=(F,F2)[floor]; t0,t1=run[0][0],run[-1][1]; join=lambda j:[(a-t0,b-t0,h.walls[rooms[q][4]]) for a,b,*w in run for q in [w[j]]]; ops=[]
        for j,d in enumerate(doors):
            if (d[2]=='h')==(axis==0) and abs((d[1] if axis==0 else d[0])-v)<.01 and t0-.01<(d[0] if axis==0 else d[1])<t1+.01: ops.append(h.op(d,floor,False,(d[0] if axis==0 else d[1])-t0)); used.add(j)
        ops.sort(key=lambda o:o['at']); a,b=((t0,v),(t1,v)) if axis==0 else ((v,t0),(v,t1)); lo,hi=join(0),join(1); e=(1,0) if axis==0 else (0,1); h.holes+=[dict(floor=floor,p=(a[0]+e[0]*o['at'],a[1]+e[1]*o['at']),e=e,n=(e[1],e[0]),w=o['w'],h=o['h'],y=0.0,kind=o['kind'],style=o.get('style',''),what='') for o in ops]
        with s.into(h.n+'_in'): wall(s,a,b,f,f+H,TI,lo if axis==0 else hi,hi if axis==0 else lo,ops,surf='wood',ext=(0,0),inx=(0,0),trim=TRIM)
    # --- floors, stairs, porches, balconies
    def slabs(h):
        s,p=h.s,h.p; holes=as_list(p['hole'])
        for x0,z0,x1,z1,k in p['rooms']: s.solid(((x0+x1)/2,F-.2,(z0+z1)/2),(x1-x0,.4,z1-z0),surf={'kitchen':'tile','bath':'tile','shop':'tile','garage':'concrete','stock':'concrete','bed':'carpet'}.get(k,'wood'))
        for x0,z0,x1,z1,k in p['up'] or ():
            free=box(x0,z0,x1,z1).difference(unary_union([box(*q) for q in holes])); sf={'bath':'tile','kitchen':'tile','bed':'carpet'}.get(k,'wood')
            for a,b,c,d in boxes_in(free): s.solid(((a+c)/2,F2-.15,(b+d)/2),(c-a,.3,d-b),surf=sf)
    def stairs(h):
        s,p=h.s,h.p
        for st,ho in zip(as_list(p['stair']),as_list(p['hole'])):
            x,z,w,run,yaw=st; a,b,c,d=ho
            with s.into(h.n+'_in'):
                stairs(s,x,F,z,w-.02,F2-F,run,yaw,WDD,M('paint','efe9dc'))
                for (px,pz),(qx,qz) in (((a,b),(c,b)),((c,b),(c,d)),((c,d),(a,d)),((a,d),(a,b))):   # the edge of the floor above, seen from the stairs
                    L=math.dist((px,pz),(qx,qz)); e=np.array([(qx-px)/L,0,(qz-pz)/L]); s.face(np.array([px,F+H,pz]),e,(0,1,0),L,.305,TRIM)
        with s.into(h.n+'_in'):
            for l in p['holerail']: rail(s,l,F2,WDD,.95,gap=BARS,soft=False)
        for x,z,w,run,yaw in p['ext']:
            with s.at(x,0,z,yaw): war.planks_up(s,w,DK,run,h.i)
        if 'spiral' in p:
            x0,z0,x1,z1=spiral_way(p).bounds; sg=1 if p['spiral'][0]<0 else -1
            with s.at(p['spiral'][0],0,p['spiral'][1]): war.spiral(s,DK,sweep=390,top=180 if sg>0 else 0,sg=sg,landing=(x1-x0,z1-z0))
    def porches(h):
        s,p=h.s,h.p
        for x0,z0,x1,z1 in p['porch']: s.box((x1-x0,F,z1-z0),((x0+x1)/2,F/2,(z0+z1)/2),PLANK,.012,solid='wood')
    def decks(h):
        s,p=h.s,h.p; up=area(p,True) if p['up'] else Polygon(); ar=area(p)
        for d in p['decks']:
            x0,z0,x1,z1=d['r']; cx,cz=(x0+x1)/2,(z0+z1)/2; W,D=x1-x0,z1-z0; roof=d.get('roof')
            if roof: s.floor(x0,z0,x1,z1,DK,M('roof_gravel')); s.solid((cx,DK-.12,cz),(W,.24,D))
            else:
                s.box((W,.13,D),(cx,DK-.075,cz),TRIM,0); s.floor(x0,z0,x1,z1,DK,PLANK); s.solid((cx,DK-.08,cz),(W,.16,D),surf='wood')
                if d.get('posts'):
                    for px,pz in [(x0+.15,z0+.15),(x1-.15,z0+.15),(x0+.15,z1-.15),(x1-.15,z1-.15)]+([(cx,z0+.15),(cx,z1-.15)] if W>7.5 else []):
                        if ar.buffer(.05).contains(Point(px,pz)) or ar.distance(Point(px,pz))<1.0: continue
                        s.box((.15,DK-.14,.15),(px,(DK-.14)/2,pz),TRIM,0,solid='wood')
            for (ax,az),(bx,bz),out in (((x0,z0),(x1,z0),(0,-1)),((x1,z0),(x1,z1),(1,0)),((x1,z1),(x0,z1),(0,1)),((x0,z1),(x0,z0),(-1,0))):
                L=math.dist((ax,az),(bx,bz)); e=((bx-ax)/L,(bz-az)/L)
                if up.buffer(-.02).intersects(LineString([(ax+e[0]*.3+out[0]*.1,az+e[1]*.3+out[1]*.1),(bx-e[0]*.3+out[0]*.1,bz-e[1]*.3+out[1]*.1)])): continue   # the house itself
                at=lambda x,z:(x-ax)*e[0]+(z-az)*e[1]; cut=[]
                for x,z,w,run,yaw in p['ext']:
                    t=math.radians(yaw); tx,tz=x-math.sin(t)*run,z-math.cos(t)*run
                    if abs((tx-ax)*out[0]+(tz-az)*out[1])<.15 and -.1<at(tx,tz)<L+.1: cut.append((at(tx,tz)-w/2,at(tx,tz)+w/2))
                if 'spiral' in p:
                    g_=spiral_way(p).bounds; l_=LineString([(ax,az),(bx,bz)]).intersection(box(*g_).buffer(.01))
                    if l_.length>.5: q=sorted(at(*c) for c in l_.coords); cut.append((q[0],q[1]+.2) if q[1]>L/2 else (q[0]-.2,q[1]))
                torn=[(u0-.12,u1+.12) for u0,u1 in cut] if not roof and 'spiral' not in p else []; cut=list(torn) or cut
                for g_ in h.gaps:      # planks that lead over to the next house: open exactly where they lie
                    l_=LineString([(ax,az),(bx,bz)]).intersection(g_)
                    if l_.length>.3:
                        q=sorted(at(*c) for c in l_.coords); cut.append((q[0],q[1]))
                        if not roof: torn.append((q[0],q[1]))
                for u0,u1 in torn:      # the railing has been broken out where the planks lie
                    for u,sd in ((u0,1),(u1,-1)):
                        if .25<u<L-.25: war.torn_rail(s,ax+e[0]*u-out[0]*.07,DK,az+e[1]*u-out[1]*.07,math.degrees(math.atan2(-e[1],e[0])),sd,TRIM,seed=h.i*7+int(u*9))
                free=[(.0,L)]
                for u0,u1 in cut: free=[q for f0,f1 in free for q in ((f0,min(f1,u0)),(max(f0,u1),f1)) if q[1]-q[0]>.12]
                inside=lambda q: up.distance(Point(q))<.02      # does the terrace end against the house here?
                if roof: wall(s,(ax,az),(bx,bz),RY,DK,TW,h.look['out'],None,surf=h.look.get('surf','wood'),ext=tuple(-TW/2 if inside(q) else TW/2 for q in ((ax,az),(bx,bz))))      # up to where the terrace is
                for f0,f1 in free:
                    i=.07; A=(ax+e[0]*f0-out[0]*i,az+e[1]*f0-out[1]*i); B=(ax+e[0]*f1-out[0]*i,az+e[1]*f1-out[1]*i)
                    if roof:      # the wall of the house goes on as a low wall around the terrace
                        end=[(None if inside(q) else True) if t else False for q,t in (((ax,az),f0<.01),((bx,bz),f1>L-.01))]; tt=TW/2; ex=tuple(0 if q is False else (tt if q else -tt) for q in end); O_=h.look['out']
                        P0,P1=(ax+e[0]*f0,az+e[1]*f0),(ax+e[0]*f1,az+e[1]*f1); wall(s,P0,P1,DK,DK+.72,TW,O_,O_,surf='concrete',ext=ex,inx=tuple(0 if q is False else -tt for q in end))
                        yaw=math.degrees(math.atan2(-e[1],e[0])); g0,g1=f0-ex[0],f1+ex[1]
                        for q,t,sd in ((end[0],f0,1),(end[1],f1,-1)):
                            if q is False: s.box((.02,.72,TW),(ax+e[0]*(t+sd*.011),DK+.36,az+e[1]*(t+sd*.011)),O_,0,yaw)
                        g0-=.04 if end[0] is not None else 0; g1+=.04 if end[1] is not None else 0; m=(g0+g1)/2; s.box((g1-g0,.07,TW+.08),(ax+e[0]*m,DK+.75,az+e[1]*m),TRIM,.01,yaw)
                    else: rail(s,[A,B],DK,TRIM,.95,gap=BARS,post=.05,soft=False)
                if roof and h.look.get('corners',True) and not inside((ax,az)): pv={(0,-1):(-1,0),(1,0):(0,-1),(0,1):(1,0),(-1,0):(0,1)}[out]; s.box((.14,DK+.72-RY,.14),(ax+(out[0]+pv[0])*.065,(RY+DK+.72)/2,az+(out[1]+pv[1])*.065),TRIM,.01)   # the board on the corner goes on too
            if not roof:   # an apron, so the edge doesn't look like paper
                for (ax,az),(bx,bz) in (((x0,z0),(x1,z0)),((x1,z0),(x1,z1)),((x1,z1),(x0,z1)),((x0,z1),(x0,z0))):
                    L=math.dist((ax,az),(bx,bz)); yaw=math.degrees(math.atan2(-(bz-az),bx-ax)); s.box((L+.04,.24,.04),((ax+bx)/2,DK-.13,(az+bz)/2),TRIM,0,yaw)
    # --- roofs
    def roofs(h):
        s,p=h.s,h.p
        for x0,z0,x1,z1,axis,floor,rise in p['roofs']: gable(s,x0,z0,x1,z1,axis,(RY,RY2)[floor],(F+H,F2+H)[floor],rise,M('shingles',h.look['roof']),h.look['gable'] if 'gable' in h.look else h.look['out'],open_=bool(p.get('climb')),hole=p.get('roofhole'))
        if p['kind']=='store':
            u=area(p,True).bounds; x0,z0,x1,z1=u
            with s.ghost(): [wall(s,a,b,RY2,RY2+.7,TW,h.look['out'],None,ext=(TW/2,TW/2)) for a,b in (((x0,z0),(x1,z0)),((x1,z0),(x1,z1)),((x1,z1),(x0,z1)),((x0,z1),(x0,z0)))]      # the outside of the low wall around the roof
            flat_roof(s,x0,z0,x1,z1,RY2,M('roof_gravel'),h.look['out'],M('concrete'),.7,TW,density=4); s.solid(((x0+x1)/2,RY2+4,(z0+z1)/2),(x1-x0+.5,6.6,z1-z0+.5),layer=CLIP)
    def roofway(h):
        """planks that lean on the edge of the roof"""
        s,p=h.s,h.p
        if 'roofway' in p:
            (x,z,w,run,yaw),y=p['roofway']
            with s.at(x,DK,z,yaw): war.planks_up(s,w,y-DK,run,h.i+50,.55)
        if 'roofhole' in p:
            x,z,w,run=p['roofplanks']; x0,z0,x1,z1,_,_,rise=p['roofs'][0]; war.roof_hole(s,p['roofhole'],(z1-z0)/2,RY2,rise,F2+H,F2,M('shingles',h.look['roof']),CEIL,h.i)
            with s.into(h.n+'_in'), s.at(x,F2,z,180): war.planks_up(s,w,RY2+.07+rise*(1-p['roofhole'][3]/((z1-z0)/2))-F2,run,h.i+50,.24)
    # --- furniture and lamps
    def furnish(h,rooms,furn,y):
        s=h.s; L=h.look; k=0
        for x0,z0,x1,z1,kd in rooms:
            W,D=x1-x0,z1-z0; n=(max(1,round(W/5.0)),max(1,round(D/5.0))); q=W*D/n[0]/n[1]; pw=min(15,6.5+.36*q); C={'garage':'f4f8ff','shop':'fff6e6','stock':'f4f8ff','bath':'f4f8ff'}.get(kd)
            for i in range(n[0]):
                for j in range(n[1]):
                    x,z=x0+W*(i+.5)/n[0],z0+D*(j+.5)/n[1]
                    if y==F and any(a-.3<x<c+.3 and b-.3<z<d+.3 for a,b,c,d in as_list(h.p['hole'])): a,b,c,d=as_list(h.p['hole'])[0]; x=(x0+a)/2 if a-x0>x1-c else (c+x1)/2
                    if y!=F and 'roofhole' in h.p and box(*h.p['roofhole']).buffer(.3).contains(Point(x,z)): a,_,c,_=h.p['roofhole']; x=(c+x1)/2 if x1-c>a-x0 else (a+x0)/2      # on what is left of the ceiling
                    if kd in('shop','stock','garage'): ceiling_panel(s,x,y+H,z,1.2,.3,pw*.8,C or 'fff3e2')
                    else: round_lamp(s,x,y+H,z,.19,pw)
        if h.fine: import fine; h.stuff[0 if y==F else 1]+=[fine.footprint(f) for f in furn]
        if h.fine and y!=F and 'roofhole' in h.p: a,b,c,d=h.p['roofhole']; h.stuff[1].append((box(a-.4,-.5,c+.7,d+.7),2.7))
        for f in furn:
            nm,x,z,yaw,*a=f; k+=1
            with s.into(h.n+'_in_near' if h.fine and nm in SMALL else s.chunk), s.at(x,y,z,yaw):
                if nm in BREAKS:
                    with s.thing(BREAKS[nm]): FURN[nm](s,L,k,*a)
                else: FURN[nm](s,L,k,*a)
def boxes_in(g):
    """cuts an area with only right angles into rectangles"""
    out=[]
    for q in ([g] if g.geom_type=='Polygon' else list(getattr(g,'geoms',[]))):
        c=[p for r in (q.exterior,*q.interiors) for p in r.coords]; xs=sorted({round(a[0],4) for a in c}); live=None
        for a,b in zip(xs[:-1],xs[1:]):
            st=q.intersection(box(a,-999,b,999)); sp=sorted((round(r.bounds[1],4),round(r.bounds[3],4)) for r in ([st] if st.geom_type=='Polygon' else st.geoms) if r.area>1e-6)
            for z0,z1 in sp:
                for o in out:
                    if o[2]==a and o[1]==z0 and o[3]==z1: o[2]=b; break
                else: out.append([a,z0,b,z1])
    return out
def gable(s,x0,z0,x1,z1,axis,y,yc,rise,RM,SD,ov=.5,open_=False,hole=None):
    """a roof with two slopes, its ridge along x or z. y = top of the walls, yc = the ceiling below. Solid all the way through. Nobody can
    get onto it, except when it is open_. hole = (x0, z0, x1, z1) where something went through the front slope (z > 0, only along x)"""
    W,D=(x1-x0,z1-z0) if axis=='x' else (z1-z0,x1-x0); an=math.atan2(rise,D/2); drop=ov*rise/(D/2); q=D/2+ov; sl=math.hypot(q,rise+drop); e=W/2+ov-.12; SO=M('paint','e8e2d4')
    with s.at((x0+x1)/2,0,(z0+z1)/2,0 if axis=='x' else 90):
        for sg in (1,-1):
            o=np.array([-sg*e,y-drop+.07,sg*q]); v=(0,math.sin(an),-sg*math.cos(an)); th=.20; cut=low=(); parts=[(-e,e,0,sl)]
            if hole and sg>0: a,b,c,d=hole; v0,v1=(q-d)/math.cos(an),(q-b)/math.cos(an); cut=[(a+e,v0,c+e,v1)]; low=[(e-c,v0,e-a,v1)]; parts=[(-e,a,0,sl),(c,e,0,sl),(a,c,0,v0),(a,c,v1,sl)]
            s.face(o,(sg,0,0),v,2*e,sl,RM,cut,density=6); s.face(o+np.array([sg*2*e,-.19,0]),(-sg,0,0),v,2*e,sl,SO,low,density=4)
            s.box((2*e,.21,.03),(0,y-drop-.03,sg*q),TRIM,0)
            for a,b,c,d in parts: m=(c+d)/2; s.solid(((a+b)/2,y-drop+.07+m*math.sin(an)-math.cos(an)*th/2,sg*(q-m*math.cos(an)-math.sin(an)*th/2)),(b-a,th,d-c),pitch=sg*math.degrees(an),surf='wood')
        for sg in (-1,1):
            x=sg*(W/2+TW/2); k=8; pts=[(x,y+rise*(1-abs(1-2*i/k))*j/2,D/2-D*i/k) for i in range(k+1) for j in range(3)]; tr=[]
            for i in range(k):
                for j in range(2): a=i*3+j; tr+=[(a,a+3,a+4),(a,a+4,a+1)] if sg>0 else [(a,a+4,a+3),(a,a+1,a+4)]
            s.tris(pts,[(sg,0,0)]*len(pts),[(-p[2]*sg/SD.m,-p[1]/SD.m) for p in pts],tr,SD)
            for a in (1,-1): s.box((.05,.26,sl),(sg*(e+.015),y+rise-(rise+drop)/2,a*q/2),TRIM,0,pitch=a*math.degrees(an))
        w=D/2+TW/2; X=W/2+TW/2; Q=((yc,-w),(yc,w),(y,w),(y+rise,0),(y,-w)); prism=lambda a,b,Q: s.hull([(x,py,pz) for x in (a,b) for py,pz in Q],surf='wood')
        if hole: a,b,c,d=hole; r=lambda z: y+rise*(1-z/w); prism(-X,a,Q); prism(c,X,Q); prism(a,c,((yc,-w),(yc,b),(r(b),b),(y+rise,0),(y,-w))); prism(a,c,((yc,d),(yc,w),(y,w),(r(d),d)))
        else: prism(-X,X,Q)
        if not open_: s.solid((0,y+.2+4.4,0),(2*e+.2,8.8,2*q+.1),layer=CLIP)
# ================================================================= furniture: name -> how to build it. L = the look of the house
# those that fall to pieces, and what they are in the game, see Breakable.KINDS there. Beds, bathtubs and kitchens stay
BREAKS=dict(wtv='tv_stand',sofa='sofa',armchair='armchair',coffee='coffee_table',tv='tv_stand',shelf='bookcase',dtable='table',chair='chair',dresser='dresser',wardrobe='wardrobe',desk='desk',bench='workbench',wire='wire_shelf',gondola='gondola')
# and what is only drawn from close up: see MapLook in the game
SMALL={'chair','tub','toilet','vanity','wire','crates'}
COLORS=['7f8f6a','8a4b3a','4d6f86','96523f','5c6470','b08a3e','6a7f8a','7d6aa8']
pick=lambda L,k: COLORS[(k*3+L.get('seed',0))%len(COLORS)]
def wall_tv(s): s.box((1.32,.77,.05),(0,1.38,0),BLACK,.012); s.sign('tv',1.26,(0,1.38,.026),glow=.75); s.box((.30,.20,.05),(0,1.38,-.04),IRON,.006); s.solid((0,1.38,0),(1.32,.8,.08),surf='glass')     # where a stand would be in the way
FURN=dict(sofa=lambda s,L,k:sofa(s,2.1,pick(L,k),'e3d6b8'),coffee=lambda s,L,k:coffee_table(s),tv=lambda s,L,k:tv_stand(s),wtv=lambda s,L,k:wall_tv(s),shelf=lambda s,L,k:bookcase(s,1.0,5,WDD,(k*.17)%1),armchair=lambda s,L,k:armchair(s,pick(L,k)),
    cab=lambda s,L,k:cabinet(s,.8,L.get('cab','f0ebe0'),'granite',.88,.62),cabsink=lambda s,L,k:(cabinet(s,.8,L.get('cab','f0ebe0'),'granite',.88,.62),sink(s,.90)),stove=lambda s,L,k:stove(s),fridge=lambda s,L,k:fridge(s),island=lambda s,L,k:cabinet(s,1.5,'8a5c3c','marble',.90,.8),
    dtable=lambda s,L,k,w,d:(table(s,w,d,.75,WDD),L.get('fine') and __import__('fine').set_table(s,w,d,k+L.get('seed',0))),chair=lambda s,L,k:chair(s,WDD),bed=lambda s,L,k:bed(s,1.5,pick(L,k)),dresser=lambda s,L,k:dresser(s,1.2,bool(L.get('fine'))),wardrobe=lambda s,L,k:wardrobe(s,1.3),desk=lambda s,L,k:desk(s,1.3),
    tub=lambda s,L,k:bathtub(s),toilet=lambda s,L,k:toilet(s),vanity=lambda s,L,k:vanity(s,.8),car=lambda s,L,k:parked(s,['hatch','sedan'][k%2],['7a3a34','2f5f86','c9c6bc','3c4a42'][(k//2+L.get('seed',0))%4],k),bench=lambda s,L,k:workbench(s,1.8),wire=lambda s,L,k:wire_shelf(s,1.2),
    gondola=lambda s,L,k:gondola(s,2.4),checkout=lambda s,L,k:checkout(s),cooler=lambda s,L,k:cooler(s,3),crates=lambda s,L,k:[put_(s,crate_,x,z,a,y,q) for x,z,a,y,q in ((0,0,5,0,.7),(.8,.05,-8,0,.6),(.1,-.02,20,.7,.55),(-.05,.75,14,0,.55))])
def crate_(s,q):
    with s.thing('crate'): crate(s,q)
def parked(s,kind,*a):
    """a real vehicle: it burns and blows up, see CarFires in the game"""
    import cars; f=dict(truck=cars.parcel_truck,bus=cars.bus,mover=cars.mover,school=cars.school_bus,camper=cars.camper).get(kind); old,s.plain=s.plain,False
    with s.thing('car:'+kind): f(s,*a) if f else cars.car(s,kind,*(a[:1] or ('2f5f86',)),seed=int(a[1]) if len(a)>1 else 0)
    s.plain=old
def put_(s,f,x,z,yaw,y,*a):
    with s.at(x,y,z,yaw): f(s,*a)
