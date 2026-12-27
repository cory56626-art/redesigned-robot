"""Rusted creek stone, scrap off a wheel arch and an iron-headed pick."""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field import made, wild, loft, twist_wrap, heart, bark, split, twine

rust,steel,edge=(.39,.093,.031),(.112,.103,.095),(.36,.346,.31)


def ore():
    s=made.Shape(882)
    for x,z,y,k in [(-.16,0,0,1),(.17,.09,0,.72),(.07,-.18,0,.52)]:
        rings=[]
        for h,r in [(0,.61),(.09,1),(.29,.82),(.36,.35)]:
            rings.append([(x+math.cos(i*.785)*r*.27*k,y+k*h+s.rng.uniform(0,.045),
                           z+math.sin(i*.785)*r*.24*k) for i in range(8)])
        loft(s,rings,steel,.45,capc=rust)
    for i in range(3,len(s.c),6):
        s.c[i]=rust
    return s


def metal():
    s=made.Shape(425)
    for i in range(3):
        y=.038+.048*i
        s.box((.98-i*.094,.05,.39),(.04*i,y,.04*i),steel if i!=1 else rust,.31)
        for x in [-.31,.31]:
            s.tube([(x,y,.18),(x,y+.045,.18)],.027,6,edge,.18)
    s.tube([(-.47,.15,-.13),(.16,.16,-.11),(.48,.29,-.13)],.049,5,rust,.28)
    s.tube([(-.44,.035,.27),(-.26,.07,.3),(.49,.11,.27)],.04,6,edge,.27)
    return s


def pick():
    s=made.Shape(707)
    s.tube([(0,0,.01),(0,.09,.01),(0,.8,0),(0,1.74,.016),(0,2.48,0)],
           [.09,.098,.072,.083,.098],11,heart,.18,capc=split)
    for i in range(5):
        a=i*math.pi*.4
        x,z=.08*math.sin(a),.08*math.cos(a)
        s.tube([(x,.18,z),(x,1.1,z),(x,2.22,z)], [.003,.008,.002],4,bark,.16)
    for y in [.26,2.05]:
        twist_wrap(s,(0,y,0),(0,1,0),.092,.2,6,.016,twine)
    rings=[]
    for z,y,w,d in [(-.88,1.98,.009,.006),(-.69,2.12,.04,.05),(-.34,2.24,.074,.08),
                    (-.13,2.29,.148,.13),(.15,2.29,.148,.13),(.38,2.26,.092,.065),
                    (.63,2.15,.136,.045),(.74,2.055,.174,.008)]:
        rings.append([(x*w,y+v*d,z) for x,v in [(1,.64),(.6,1),(-.6,1),(-1,.64),(-1,-.64),(-.6,-1),(.6,-1),(1,-.64)]])
    loft(s,rings,steel,.19,capc=edge)
    s.tube([(0,2.11,0),(0,2.21,0)],.115,10,rust,.24)
    return s


if __name__=="__main__":
    os.makedirs(wild.props.OUT,exist_ok=True)
    for name,fn in [('ore',ore),('metal',metal),('ironpick',pick)]:
        wild.WILD[name]=(fn,dict(px=512,ao=.6,sat=.9,tris=1500,fine=7.,grime=.72))
        wild.one(name)
