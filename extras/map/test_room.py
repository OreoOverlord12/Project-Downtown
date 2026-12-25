from parts import *; import build
s=Scene(); s.density=12
B=M('brick_red'); PW=M('paint','d9c7a4'); W=M('wood'); 
s.floor(-14,-14,14,10,0,M('asphalt')); c=s.floor(-14,-14,14,1.5,.12,M('sidewalk')); s.face((-14,0,1.5),(1,0,0),(0,1,0),28,.12,M('concrete')); s.solid((0,-.5,-2),(28,1,24)); s.solid((0,.06,-6.25),(28,.12,15.5))
with s.into('house_in'): s.floor(-5,-8,5,0,.125,M('wood_floor')); s.ceil(-5,-8,5,0,3.1,M('paint'))
f=[dict(at=2.2,w=2.4,h=1.5,y=.9,kind='window',curtain='b04a3a'),dict(at=6.5,w=1.1,h=2.2,kind='door')]
wall(s,(-5,-8),(5,-8),.12,3.4,.24,B,PW,[dict(at=5,w=1.6,h=1.2,y=1.1,kind='window')],base_in=(.12,.02,M('paint')))
wall(s,(5,-8),(5,0),.12,3.4,.24,B,PW,[dict(at=4,w=1.6,h=1.2,y=1.0,kind='window')])
wall(s,(5,0),(-5,0),.12,3.4,.24,B,PW,[dict(at=10-o['at'],**{k:v for k,v in o.items() if k!='at'}) for o in f],base_in=(.12,.02,M('paint')))
wall(s,(-5,0),(-5,-8),.12,3.4,.24,B,PW,[])
flat_roof(s,-5,-8,5,0,3.4,M('roof_gravel'),B,M('concrete'))
with s.into('house_in'):
    s.lamp((0,3.08,-4),(1.2,.6),power=9); s.box((1.6,.05,.9),(-1,.87,-4),W,.012,solid='wood'); [s.box((.07,.74,.07),(-1+x,.49,-4+z),W,.008) for x in (-.72,.72) for z in (-.38,.38)]
    s.cyl(.05,.12,(-1.2,.9,-4.1),M('plain','d8553f')); s.ball(.12,(-.6,1.02,-3.9),M('plain','e8b23a')); s.sign('art_sunset',.9,(0,1.8,-7.86)); s.sign('menu_board',2.4,(-3.2,2.3,-7.86))
    stairs(s,3.2,.12,-1.5,1.1,3.0,4.4,0,W,M('paint'),rail=(W,(-1,)))
letters(s,'CORNER GRILL','righteous',.7,.08,M('plain','f7e3b0'),M('metal','6a3a2a'),(0,2.95,.18),glow=.35)
awning(s,-2.8,2.75,.14,2.8,.9,.45,'c2453a','f3ead8')
for i in range(26):
    a=s.rng.random(6); q=np.array([(a[0]-.5)*2.2,(a[1]-.5)*1.7,(a[2]-.5)*2.2]); s.card(np.array([8.5,3.4,-1])+q,1.3,a[3]*6.3,a[4]*3,M('plain','f0ffd8'),1,(8.5,3.0,-1))
s.lathe([(.18,0),(.13,.6),(.10,2.6),(.03,3.4)],(8.5,.12,-1),M('bark'),10); s.solid((8.5,1.5,-1),(.3,3,.3),surf='wood')
s.spot('RedSpawns',-3,.14,-4,-90); s.spot('BlueSpawns',9,.14,4,90)
build.build(s,'testroom',1024,1024,spp=128)
