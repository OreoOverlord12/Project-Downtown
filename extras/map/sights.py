"""Everything you can aim with. Each part is made in the place where it sits on its gun, so it only has to be added
to the gun. "sight" is the spot you look through or over, "far" how far it is from the eye while aiming (first number)."""
import sys
from things import *
import things
GLOW_G=M('plain','6dff7a',glow=1.0); GLOW_O=M('plain','ff7a4a',glow=.9); GLOW_R=M('plain','ff4030',glow=.9); GLASS_=M('plain','2a4a6a',gloss=1.0)
def ring(s,r0,r1,y,z,d,m=GUNM,seg=20):
    """a flat ring you look through"""
    s.lathe([(r0,0),(r1,0),(r1,d),(r0,d),(r0,0)],(0,y,z),m,seg,pitch=-90)
def foot(s,y,z,w=.022,d=.022,h=.007): s.box((w,h,d),(0,y+h/2-.001,z),GUNM,.002); s.cyl(.0035,.0025,(w/2,y+h/2-.001,z),STEELD,8,roll=-90)
def post(s,y,z,h,w=.0030,m=GUNM): s.box((w,h,.004),(0,y+h/2,z),m,0)
def ears(s,y,z,h,x=.0125): [s.tube([(q*.007,y+.002,z),(q*x,y+h*.45,z),(q*x*.92,y+h+.004,z)],.0019,GUNM,6) for q in (-1,1)]
def peep(s,y,zr,zf,h,far=.150):
    """a big thin ring at the back, a post with two ears at the front"""
    foot(s,y,zr); s.box((.007,h-.012,.007),(0,y+(h-.010)/2,zr),GUNM,.001); ring(s,.0098,.0128,y+h,zr+.003,.006); foot(s,y,zf); post(s,y,zf,h); ears(s,y,zf,h)
    return dict(sight=(0,y+h,zr),far=(far,0,0))
def notch(s,y,zr,zf,h,far=.165,gap=.0052,w=.0040):
    """a block with a notch at the back, a blade at the front"""
    foot(s,y,zr,.022); s.box((.0225,h-.0105,.006),(0,y+(h-.0105)/2,zr),GUNM,.001); [s.box((.0118-gap,.0112,.006),(q*(.0118+gap)/2,y+h-.0055,zr),GUNM,.001) for q in (-1,1)]
    foot(s,y,zf,.018,.026); side(s,[(zf+.002,y+.003),(zf-.014,y+.003),(zf-.005,y+h),(zf+.005,y+h)],w,GUNM)
    return dict(sight=(0,y+h,zr),far=(far,0,0))
def glow(s,y,zr,zf,h,far=.165,gap=.0060,r=.0016,rf=.0021,m=GLOW_G):
    """the same with glowing points: two at the back, one in a hood at the front"""
    foot(s,y,zr,.022); s.box((.0260,h-.0115,.006),(0,y+(h-.0115)/2,zr),GUNM,.001); [s.box((.0142-gap,.0108,.006),(q*(.0142+gap)/2,y+h-.0068,zr),GUNM,.001) for q in (-1,1)]; [s.ball(r,(q*(.0142+gap)/2,y+h-.0055,zr+.0032),m,9,6) for q in (-1,1)]
    foot(s,y,zf); post(s,y,zf,h-.001,.0038); s.ball(rf,(0,y+h-rf,zf+.0022),GLOW_O,10,7); ring(s,.0135,.0152,y+h,zf+.005,.010)
    return dict(sight=(0,y+h,zr),far=(far,0,0))
def reflex(s,y,z,w=.01375,up=.0145,line=.026,far=.185,deep=.040):
    """a window with a red dot. w and up: half the opening. line: how high its middle is above the rail"""
    t=.0055; top=y+line+up; s.box((w*2+t*2-.004,.011,deep+.020),(0,y+.0045,z+.002),GUNM,.003); s.box((w*2+t*2+.003,.0065,deep),(0,top+.003,z),GUNM,.003)
    [s.box((t,line+up-.004,deep),(q*(w+t/2),y+(line+up+.008)/2,z),GUNM,.002) for q in (-1,1)]; s.box((w*2,.007,.016),(0,y+.0115,z+deep/2+.004),GUNM,.002); s.cyl(.006,.004,(w+t-.0015,y+line*.45,z+.010),STEELD,10,roll=-90); s.box((w*2+t*2-.010,.0020,deep*.5),(0,top+.0068,z),T_,.0005)
    return dict(sight=(0,y+line,z+deep/2),far=(far,0,0),glass=(w,min(up,line-.0155),0),deep=(deep+.003,0,0))
def prism(s,y,z,line=.030,far=.128):
    """a short tube that also makes things bigger"""
    c=y+line; s.box((.030,.016,.046),(0,y+.007,z-.036),GUNM,.003); s.cyl(.007,.005,(.015,y+.006,z-.036),STEELD,10,roll=-90)
    s.lathe([(.0170,0),(.0208,0),(.0208,.016),(.0186,.020),(.0186,.052),(.0236,.060),(.0236,.078),(.0214,.078),(.0170,0)],(0,c,z),GUNM,26,pitch=-90)
    s.lathe([(.0187,.024),(.0198,.025),(.0198,.029),(.0187,.030)],(0,c,z),T_,24,pitch=-90); s.cyl(.0078,.008,(0,c+.0175,z-.040),GUNM,14); s.cyl(.0078,.008,(.0175,c,z-.040),GUNM,14,roll=-90); s.box((.012,.005,.030),(0,c-.0195,z-.036),GUNM,.001)
    return dict(sight=(0,c,z),far=(far,0,0),glass=(.0195,.0195,.0195))
RI,SM=.0953,.0913
def rifle_dot(s): return reflex(s,RI,-.058,line=.0307,far=.163)
def rifle_zoom(s): return prism(s,RI,.012)
def rifle_peep(s): return peep(s,RI,.040,-.350,.030)
def rifle_notch(s): return notch(s,RI,.040,-.350,.024)
def rifle_glow(s): return glow(s,RI,.040,-.350,.028)
def smg_dot(s): return reflex(s,SM,-.043,line=.0287,far=.203)
def smg_peep(s): return peep(s,SM,.014,-.184,.028,.160)
def smg_notch(s): return notch(s,SM,.014,-.184,.023,.175)
def smg_glow(s): return glow(s,SM,.014,-.184,.026,.175)
def shotgun_bead(s): s.ball(.0040,(0,.086,-.548),GLOW_O,10,7); return dict(sight=(0,.0965,-.05),far=(.235,0,0))
def shotgun_ring(s):
    y=.0893; h=.026; foot(s,y,.010); s.box((.007,h-.014,.007),(0,y+(h-.012)/2,.010),GUNM,.001); ring(s,.0118,.0142,y+h,.013,.006); s.box((.010,.008,.030),(0,.086,-.538),GUNM,.001); side(s,[(-.535,.086),(-.550,.086),(-.541,y+h),(-.531,y+h)],.0050,GUNM); s.ball(.0028,(0,y+h-.0030,-.5310),GLOW_O,10,7); return dict(sight=(0,y+h,.010),far=(.165,0,0))
def shotgun_glow(s):
    y=.0893; h=.016; foot(s,y,-.030,.022); s.box((.028,.008,.006),(0,y+.004,-.030),GUNM,.001); [s.box((.0098,.0100,.006),(q*.0112,y+h-.0052,-.030),GUNM,.001) for q in (-1,1)]; [s.ball(.0019,(q*.0112,y+h-.0050,-.0268),GLOW_G,9,6) for q in (-1,1)]; s.box((.012,.008,.030),(0,.086,-.538),GUNM,.001); s.box((.0060,y+h-.088,.012),(0,(y+h+.086)/2-.001,-.538),GUNM,.001); s.cyl(.0032,.022,(0,y+h-.0032,-.528),GLOW_O,10,pitch=-90); return dict(sight=(0,y+h,-.030),far=(.200,0,0))
def pistol_front(s,h,w,m=GUNM): s.box((w,h,.008),(0,.063+h/2,-.118),m,0)
def pistol_bead(s): s.box((.010,.008,.007),(0,.067,.038),GUNM,.001); [s.box((.0035,.007,.007),(q*.0045,.0705,.038),GUNM,0) for q in (-1,1)]; s.box((.0035,.0103,.007),(0,.0681,-.118),GUNM,0); s.ball(.0017,(0,.0725,-.1142),GLOW_O,8,6); return dict(sight=(0,.0775,.038),far=(.382,0,0))
def pistol_glow(s): s.box((.022,.0050,.008),(0,.0655,.038),GUNM,.001); [s.box((.0066,.0085,.008),(q*.0077,.0713,.038),GUNM,.0005) for q in (-1,1)]; [s.ball(.0017,(q*.0077,.0722,.0420),GLOW_G,8,6) for q in (-1,1)]; pistol_front(s,.0125,.0040); s.ball(.0016,(0,.0737,-.1138),GLOW_G,8,6); return dict(sight=(0,.0755,.038),far=(.325,0,0))
def pistol_tall(s): s.box((.0215,.0080,.009),(0,.0670,.038),GUNM,.001); [s.box((.0064,.0120,.009),(q*.0075,.0750,.038),GUNM,.0005) for q in (-1,1)]; side(s,[(-.115,.064),(-.128,.064),(-.121,.0810),(-.112,.0810)],.0044,GUNM); s.ball(.0019,(0,.0785,-.1124),GLOW_R,10,7); return dict(sight=(0,.0810,.038),far=(.315,0,0))
def pistol_dot(s): return reflex(s,.0635,.014,w=.0135,up=.0105,line=.0215,far=.290,deep=.016)
def sniper_scope(s):
    y=.118; s.lathe([(0,0),(.0215,0),(.0215,.050),(.0150,.075),(.0150,.180),(.0245,.215),(.0245,.275),(0,.275)],(0,y,.060),GUNM,20,pitch=-90); s.lathe([(0,0),(.0215,0)][::-1],(0,y,-.2155),GLASS_,16,pitch=-90); [s.box((.026,.024,.016),(0,.097,z),GUNM,.004) for z in (-.020,-.110)]; [s.lathe([(.0165,0),(.0195,.003),(.0195,.013),(.0165,.016)],(0,y,z+.008),GUNM,16,pitch=-90) for z in (-.020,-.110)]; s.cyl(.0100,.018,(0,y+.012,-.065),GUNM,12); s.cyl(.0100,.018,(.012,y,-.065),GUNM,12,roll=-90); return dict(sight=(0,y,.060),far=(.09,0,0))
def sniper_dot(s): return reflex(s,.0918,-.035,w=.0205,up=.0165,line=.0300,far=.180,deep=.034)
def double_bead(s): s.box((.0050,.0200,.0060),(0,.0755,-.520),GUNM,.001); s.ball(.0040,(0,.0875,-.519),GLOW_O,10,7); return dict(sight=(0,.0965,-.05),far=(.235,0,0))
def double_ring(s):
    y=.0680; h=.034; foot(s,y,-.112); s.box((.007,h-.014,.007),(0,y+(h-.012)/2,-.112),GUNM,.001); ring(s,.0118,.0142,y+h,-.109,.006); s.box((.010,.008,.030),(0,.070,-.512),GUNM,.001); side(s,[(-.509,.070),(-.524,.070),(-.515,y+h),(-.505,y+h)],.0050,GUNM); s.ball(.0028,(0,y+h-.0030,-.5050),GLOW_O,10,7); return dict(sight=(0,y+h,-.112),far=(.205,0,0))
def double_glow(s):
    y=.0680; h=.030; foot(s,y,-.112,.022); s.box((.028,h-.0125,.006),(0,y+(h-.0125)/2,-.112),GUNM,.001); [s.box((.0098,.0100,.006),(q*.0112,y+h-.0052,-.112),GUNM,.001) for q in (-1,1)]; [s.ball(.0019,(q*.0112,y+h-.0050,-.1088),GLOW_G,9,6) for q in (-1,1)]; s.box((.012,.008,.030),(0,.070,-.512),GUNM,.001); s.box((.0060,h-.006,.012),(0,y+(h-.006)/2,-.512),GUNM,.001); s.cyl(.0032,.022,(0,y+h-.0032,-.502),GLOW_O,10,pitch=-90); return dict(sight=(0,y+h,-.112),far=(.205,0,0))
def revolver_bead(s): s.box((.0165,.0085,.008),(0,.0700,.004),GUNM,.001); [s.box((.0052,.0080,.008),(q*.0056,.0780,.004),GUNM,.0005) for q in (-1,1)]; side(s,[(-.178,.064),(-.206,.064),(-.200,.0815),(-.194,.0815)],.0036,GUNM); s.ball(.0018,(0,.0800,-.1925),GLOW_O,9,6); return dict(sight=(0,.0822,.004),far=(.345,0,0))
def revolver_glow(s): s.box((.0205,.0085,.008),(0,.0700,.004),GUNM,.001); [s.box((.0064,.0088,.008),(q*.0070,.0784,.004),GUNM,.0005) for q in (-1,1)]; [s.ball(.0017,(q*.0070,.0795,.0080),GLOW_G,8,6) for q in (-1,1)]; side(s,[(-.178,.064),(-.206,.064),(-.200,.0820),(-.194,.0820)],.0042,GUNM); s.ball(.0019,(0,.0798,-.1920),GLOW_G,9,6); return dict(sight=(0,.0826,.004),far=(.320,0,0))
def revolver_tall(s): s.box((.0205,.0120,.009),(0,.0715,.004),GUNM,.001); [s.box((.0060,.0125,.009),(q*.0071,.0835,.004),GUNM,.0005) for q in (-1,1)]; side(s,[(-.180,.064),(-.204,.064),(-.199,.0895),(-.191,.0895)],.0044,GUNM); s.ball(.0020,(0,.0868,-.1892),GLOW_R,10,7); return dict(sight=(0,.0895,.004),far=(.310,0,0))
LIST='double_bead double_ring double_glow revolver_bead revolver_glow revolver_tall rifle_dot rifle_zoom rifle_peep rifle_notch rifle_glow smg_dot smg_peep smg_notch smg_glow shotgun_bead shotgun_ring shotgun_glow pistol_dot pistol_bead pistol_glow pistol_tall sniper_scope sniper_dot'.split()
if __name__=='__main__':
    for n in ['rifle','smg','shotgun','sniper','pistol_slide']: export(n,getattr(things,n))
    for n in LIST: export('sight_'+n,globals()[n])
    json.dump(things.ALL,open(OUT+'sights.json','w'),default=float); print()
