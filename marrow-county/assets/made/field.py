"""Field tools and finds. blender -b -t 4 -P assets/made/field.py"""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wild
from wild import made, twist_wrap, loft

bark, heart, split = (.135,.086,.046), (.39,.245,.132), (.55,.39,.24)
flint, twine = (.145,.142,.135), (.33,.24,.133)

def stone():
    s = made.Shape(924)
    # A stream cobble split on a seam, with a pale fresh facet.
    rings = []
    for y,r,dx in [(0,.64,0),(.088,1,0),(.21,.91,.03),(.29,.52,.08),(.31,.18,.1)]:
        rings.append([(dx+r*x,y+s.rng.uniform(-.015,.015),r*z) for x,z in
            [(-.47,0),(-.34,.24),(-.13,.31),(.29,.24),(.43,.07),(.38,-.19),(.07,-.28),(-.26,-.21)]])
    loft(s,rings,(.245,.235,.21),.31)
    s.c[9] = (.39,.38,.335)
    s.c[17] = (.34,.33,.30)
    return s

def wood():
    s = made.Shape(331)
    # Split billet, bark on one face, exposed end grain and splinters.
    for i in range(2):
        y,z=.155+i*.018, -.178+i*.338
        s.tube([(-1.03+.08*i,y,z),(-.56,y+.01,z),(.42,y,z),(.94+.08*i,y-.017,z)],
               [.19,.197,.175,.17],8,bark,.26,rough=.11,capc=split)
        s.box((1.95,.075,.29),(-.045+.08*i,y+.126,z),heart,.18)
        for j in range(6):
            start = s.rng.uniform(-.91,.32)
            dz = z+s.rng.uniform(-.115,.115)
            s.tube([(start,y+.167,dz),(start+.25,y+.17,dz+.014),(start+.58,y+.168,dz+.018)],
                   [.003,.012,.002],4,split,.16)
    start = len(s.v)
    twist_wrap(s,(-.47,.17,0),(1,0,0),.374,.099,3,.023,twine)
    twist_wrap(s,(.43,.17,0),(1,0,0),.374,.099,3,.023,twine)
    # Fit each binding to the flattened section.
    for v in s.v[start:]:
        v[1]=.17+(v[1]-.17)*.55
    return s

def tool(pick):
    s = made.Shape(333 if pick else 42)
    h=2.46 if pick else 1.48
    s.tube([(0,0,.02),(.005,.07,.02),(0,.38,0),(-.011,h*.6,.024),(0,h-.21,0),(0,h,0)],
           [.061,.081,.068,.079,.095,.075],10,heart,.2,rough=.04,capc=split)
    for i in range(6):
        a=i*math.pi/3
        x,z=.072*math.sin(a),.072*math.cos(a)
        s.tube([(x,.26,z),(x,h*.59,z+.027),(x,h-.28,z)], [.001,.007,.002],4,bark,.22)
    y=h-.225
    shape=([(-.79,-.225,.009,.009),(-.61,-.086,.052,.045),(-.32,.002,.091,.093),
            (0,.02,.117,.116),(.29,0,.1,.084),(.48,-.066,.136,.056),(.58,-.14,.14,.016)]
           if pick else [(-.52,-.046,.013,.273),(-.46,-.025,.054,.269),(-.27,0,.105,.206),
                         (-.1,.02,.125,.146),(.08,.015,.113,.13),(.195,0,.088,.089)])
    rings=[]
    for z,dy,rx,ry in shape:
        rings.append([(rx*x,y+dy+ry*v,z+s.rng.uniform(-.011,.011)) for x,v in
            [(1,0),(.65,.76),(0,1),(-.7,.83),(-1,0),(-.74,-.73),(0,-1),(.75,-.71)]])
    loft(s,rings,flint,.29,capc=(.35,.34,.31))
    for side in (-1,1):
        for i in range(3):
            z=(i-1)*.033
            s.tube([(0,y-.21,z),(.131*side,y-.075,z+.067),(.138*side,y+.085,z-.064),(0,y+.2,z)],
                   .021,6,twine,.11,rough=.06)
    for dy in (-.164,.165):
        twist_wrap(s,(0,y+dy,0),(0,1,0),.098,.091,3,.019,twine,wobble=.004)
    twist_wrap(s,(0,.225,0),(0,1,0),.076,.26,8,.018,bark,wobble=.005)
    return s

if __name__ == "__main__":
    os.makedirs(wild.props.OUT,exist_ok=True)
    for name,fn in [('stone',stone),('wood',wood),('stoneaxe',lambda: tool(False)),('pickaxe',lambda: tool(True))]:
        wild.WILD[name]=(fn,dict(px=512,ao=.58,sat=.86,tris=1600,fine=6.,grime=.7))
        wild.one(name)
