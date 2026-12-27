"""Draws the coin of the game (textures/token.png and token_small.png). Needs cairocffi. Run it from the project's folder:
    python3 extras/map/coin.py"""
import math, cairocffi as c
S=1024
def lin(x0,y0,x1,y1,stops):
    g=c.LinearGradient(x0,y0,x1,y1)
    for at,(r,gr,b,a) in stops: g.add_color_stop_rgba(at,r,gr,b,a)
    return g
def rgb(h,a=1.0): return (int(h[0:2],16)/255,int(h[2:4],16)/255,int(h[4:6],16)/255,a)
def disc(x,r,fill): x.arc(0,0,r,0,2*math.pi); x.set_source(fill); x.fill()
def letters(x,w,h,t,gap,slant=0.0):
    """T and Z under one long bar: w and h are the whole size, t how thick the strokes are."""
    L,R,T,B=-w/2,w/2,-h/2,h/2; mid=-w*.045
    # the bar, with a notch where one letter ends and the other begins
    def poly(p):
        x.move_to(*p[0]); [x.line_to(*q) for q in p[1:]]; x.close_path()
    tl,tr=L,mid-gap/2; zl,zr=mid+gap/2,R
    poly([(tl,T),(tr,T),(tr,T+t),((tl+tr)/2+t*.56,T+t),((tl+tr)/2+t*.56,B),((tl+tr)/2-t*.56,B),((tl+tr)/2-t*.56,T+t),(tl,T+t)])
    d=t*1.22
    poly([(zl,T),(zr,T),(zr,T+t*.92),(zl+d*1.12,B-t),(zr,B-t),(zr,B),(zl,B),(zl,B-t*.92),(zr-d*1.12,T+t),(zl,T+t)])
def coin(small):
    s=c.ImageSurface(c.FORMAT_ARGB32,S,S); x=c.Context(s); x.translate(S/2,S/2); x.scale(S/2,S/2); x.set_antialias(c.ANTIALIAS_BEST)
    disc(x,.985,c.SolidPattern(*rgb('3b2408')))                                  # a dark edge, so it stands out on any background
    disc(x,.945,lin(-.7,-.8,.7,.8,[(0,rgb('ffe9a8')),(.35,rgb('e7b24a')),(.7,rgb('b67a22')),(1,rgb('7d4c10'))]))
    n=28 if small else 48                                                         # milled rim
    for i in range(n):
        a=2*math.pi*(i+.5)/n; w=math.pi/n*(.50 if small else .46); lit=.5+.5*math.cos(a+math.radians(130))
        x.new_path(); x.arc(0,0,.945,a-w,a+w); x.arc_negative(0,0,.80 if small else .845,a+w,a-w); x.close_path(); x.set_source_rgba(.30,.16,.02,.55-.25*lit); x.fill()
    r=.80 if small else .835
    disc(x,r,lin(-.6,-.7,.6,.7,[(0,rgb('8a5514')),(.5,rgb('d9a03c')),(1,rgb('fff0b8'))]))   # the step down into the middle
    r-=.05 if small else .035
    disc(x,r,lin(-.6,-.7,.6,.7,[(0,rgb('9a6418')),(.45,rgb('b98029')),(1,rgb('a26c1e'))] if small else [(0,rgb('c08429')),(.45,rgb('dfab44')),(1,rgb('c58d31'))]))
    if not small:                                                                # beads all around
        for i in range(40):
            a=2*math.pi*i/40; px,py=.715*math.cos(a),.715*math.sin(a)
            x.arc(px+.006,py+.008,.021,0,2*math.pi); x.set_source_rgba(*rgb('6b3f0b',.65)); x.fill()
            x.arc(px,py,.019,0,2*math.pi); x.set_source_rgba(*rgb('f8dc92')); x.fill()
    w,h,t,g=(1.16,.92,.25,.10) if small else (.98,.74,.185,.075)
    for dx,dy,col in ((.040,.048,rgb('5a3206',.60)),(.024,.030,rgb('5a3206',.95)),(-.016,-.018,rgb('fffbe0',1.0))):
        x.save(); x.translate(dx*(1.25 if small else 1),dy*(1.25 if small else 1)); letters(x,w,h,t,g); x.set_source_rgba(*col); x.fill(); x.restore()
    letters(x,w,h,t,g); x.set_source(lin(0,-h/2,0,h/2,[(0,rgb('fff1b5')),(.5,rgb('f6cf6c')),(1,rgb('dfa53f'))])); x.fill()
    # light from the upper left, across the whole coin
    x.save(); x.arc(0,0,.945,0,2*math.pi); x.clip(); g_=c.RadialGradient(-.55,-.65,.05,-.35,-.45,1.15)
    for at,a in ((0,.38),(.45,.10),(1,0)): g_.add_color_stop_rgba(at,1,1,.92,a)
    x.set_source(g_); x.paint(); x.restore()
    return s
def save(s,size,path):
    o=c.ImageSurface(c.FORMAT_ARGB32,size,size); x=c.Context(o); k=size/S; x.scale(k,k); x.set_source_surface(s); x.get_source().set_filter(c.FILTER_BEST); x.paint(); o.write_to_png(path)
if __name__=='__main__':
    save(coin(False),256,'textures/token.png'); save(coin(True),96,'textures/token_small.png')
